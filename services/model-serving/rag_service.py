"""
RAG Model Serving Service using Ray Serve
Handles embedding generation and RAG inference
"""

import ray
from ray import serve
from typing import List, Dict, Any, Optional
import numpy as np
from sentence_transformers import SentenceTransformer
import torch
from dataclasses import dataclass
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)


@dataclass
class ModelConfig:
    """Configuration for RAG models"""
    embedding_model: str = "sentence-transformers/all-MiniLM-L6-v2"
    llm_model: str = "meta-llama/Llama-2-7b-chat-hf"
    max_context_length: int = 4096
    temperature: float = 0.7
    top_k: int = 5


@serve.deployment(
    name="embedding-service",
    num_replicas=2,
    ray_actor_options={
        "num_cpus": 2,
        "num_gpus": 0.5  # Share GPU across replicas
    },
    autoscaling_config={
        "min_replicas": 1,
        "max_replicas": 10,
        "target_num_ongoing_requests_per_replica": 5,
    },
    health_check_period_s=10,
    health_check_timeout_s=30,
)
class EmbeddingService:
    """
    Embedding service for generating vector embeddings from text
    """
    
    def __init__(self, config: ModelConfig):
        self.config = config
        self.model = None
        self.device = "cuda" if torch.cuda.is_available() else "cpu"
        logger.info(f"Initializing embedding service on device: {self.device}")
    
    async def __call__(self, request: Dict[str, Any]) -> Dict[str, Any]:
        """
        Generate embeddings for input text
        
        Args:
            request: {"texts": List[str], "batch_size": int}
        
        Returns:
            {"embeddings": List[List[float]], "model": str}
        """
        if self.model is None:
            self._load_model()
        
        texts = request.get("texts", [])
        batch_size = request.get("batch_size", 32)
        
        if not texts:
            return {"error": "No texts provided"}
        
        try:
            embeddings = self.model.encode(
                texts,
                batch_size=batch_size,
                show_progress_bar=False,
                convert_to_numpy=True
            )
            
            return {
                "embeddings": embeddings.tolist(),
                "model": self.config.embedding_model,
                "dimension": embeddings.shape[1],
                "count": len(embeddings)
            }
        except Exception as e:
            logger.error(f"Error generating embeddings: {e}")
            return {"error": str(e)}
    
    def _load_model(self):
        """Load the embedding model"""
        logger.info(f"Loading embedding model: {self.config.embedding_model}")
        self.model = SentenceTransformer(
            self.config.embedding_model,
            device=self.device
        )
        logger.info("Embedding model loaded successfully")
    
    def health_check(self) -> bool:
        """Health check endpoint"""
        return self.model is not None


@serve.deployment(
    name="retrieval-service",
    num_replicas=2,
    ray_actor_options={
        "num_cpus": 2,
        "num_gpus": 0
    },
    autoscaling_config={
        "min_replicas": 1,
        "max_replicas": 8,
        "target_num_ongoing_requests_per_replica": 10,
    },
)
class RetrievalService:
    """
    Retrieval service for semantic search over vector store
    """
    
    def __init__(self, config: ModelConfig):
        self.config = config
        self.embedding_service = None
        logger.info("Initializing retrieval service")
    
    async def __call__(self, request: Dict[str, Any]) -> Dict[str, Any]:
        """
        Retrieve relevant context for a query
        
        Args:
            request: {
                "query": str,
                "top_k": int,
                "filter": Optional[Dict]
            }
        
        Returns:
            {
                "results": List[Dict],
                "query": str,
                "count": int
            }
        """
        if self.embedding_service is None:
            self.embedding_service = serve.get_deployment("embedding-service").get_handle()
        
        query = request.get("query", "")
        top_k = request.get("top_k", self.config.top_k)
        metadata_filter = request.get("filter", {})
        
        if not query:
            return {"error": "No query provided"}
        
        try:
            # Generate query embedding
            embedding_response = await self.embedding_service.remote(
                {"texts": [query]}
            )
            
            if "error" in embedding_response:
                return embedding_response
            
            query_embedding = embedding_response["embeddings"][0]
            
            # Search vector store (placeholder - integrate with Qdrant/Milvus)
            results = await self._search_vector_store(
                query_embedding,
                top_k,
                metadata_filter
            )
            
            return {
                "results": results,
                "query": query,
                "count": len(results)
            }
        except Exception as e:
            logger.error(f"Error in retrieval: {e}")
            return {"error": str(e)}
    
    async def _search_vector_store(
        self,
        query_embedding: List[float],
        top_k: int,
        metadata_filter: Dict
    ) -> List[Dict]:
        """
        Search vector store for similar embeddings
        TODO: Integrate with actual vector store (Qdrant/Milvus)
        """
        # Placeholder implementation
        return [
            {
                "text": f"Context document {i}",
                "score": 0.9 - (i * 0.1),
                "metadata": {"source": f"doc_{i}"}
            }
            for i in range(top_k)
        ]


@serve.deployment(
    name="rag-service",
    num_replicas=2,
    ray_actor_options={
        "num_cpus": 4,
        "num_gpus": 1  # Full GPU per replica
    },
    autoscaling_config={
        "min_replicas": 1,
        "max_replicas": 5,
        "target_num_ongoing_requests_per_replica": 2,
    },
    health_check_period_s=10,
)
class RAGService:
    """
    RAG service combining retrieval and generation
    """
    
    def __init__(self, config: ModelConfig):
        self.config = config
        self.retrieval_service = None
        self.llm = None
        logger.info("Initializing RAG service")
    
    async def __call__(self, request: Dict[str, Any]) -> Dict[str, Any]:
        """
        Process RAG request
        
        Args:
            request: {
                "query": str,
                "system_prompt": Optional[str],
                "max_tokens": Optional[int],
                "temperature": Optional[float]
            }
        
        Returns:
            {
                "response": str,
                "contexts": List[Dict],
                "metadata": Dict
            }
        """
        if self.retrieval_service is None:
            self.retrieval_service = serve.get_deployment("retrieval-service").get_handle()
        
        if self.llm is None:
            self._load_llm()
        
        query = request.get("query", "")
        system_prompt = request.get("system_prompt", "You are a helpful AI assistant.")
        max_tokens = request.get("max_tokens", 512)
        temperature = request.get("temperature", self.config.temperature)
        
        if not query:
            return {"error": "No query provided"}
        
        try:
            # Retrieve relevant context
            retrieval_result = await self.retrieval_service.remote({
                "query": query,
                "top_k": self.config.top_k
            })
            
            if "error" in retrieval_result:
                return retrieval_result
            
            contexts = retrieval_result["results"]
            context_text = "\n\n".join([ctx["text"] for ctx in contexts])
            
            # Construct prompt with retrieved context
            prompt = self._construct_prompt(
                query,
                context_text,
                system_prompt
            )
            
            # Generate response
            response = await self._generate(
                prompt,
                max_tokens,
                temperature
            )
            
            return {
                "response": response,
                "contexts": contexts,
                "metadata": {
                    "model": self.config.llm_model,
                    "num_contexts": len(contexts),
                    "temperature": temperature
                }
            }
        except Exception as e:
            logger.error(f"Error in RAG service: {e}")
            return {"error": str(e)}
    
    def _load_llm(self):
        """Load the LLM model"""
        logger.info(f"Loading LLM: {self.config.llm_model}")
        # Placeholder - integrate with actual LLM
        # from transformers import AutoModelForCausalLM, AutoTokenizer
        # self.llm = AutoModelForCausalLM.from_pretrained(self.config.llm_model)
        # self.tokenizer = AutoTokenizer.from_pretrained(self.config.llm_model)
        logger.info("LLM loaded successfully")
    
    def _construct_prompt(
        self,
        query: str,
        context: str,
        system_prompt: str
    ) -> str:
        """Construct RAG prompt with context"""
        return f"""<s>[INST] <<SYS>>
{system_prompt}

Use the following context to answer the question. If the answer cannot be found in the context, say so.

Context:
{context}
<</SYS>>

{query} [/INST]"""
    
    async def _generate(
        self,
        prompt: str,
        max_tokens: int,
        temperature: float
    ) -> str:
        """Generate response from LLM"""
        # Placeholder implementation
        return f"Generated response to: {prompt[:100]}..."


# Application entry point
async def deploy_services():
    """Deploy all RAG services"""
    config = ModelConfig()
    
    # Deploy services
    embedding_service = EmbeddingService.bind(config)
    retrieval_service = RetrievalService.bind(config)
    rag_service = RAGService.bind(config)
    
    logger.info("All RAG services deployed successfully")
    
    return {
        "embedding": embedding_service,
        "retrieval": retrieval_service,
        "rag": rag_service
    }


if __name__ == "__main__":
    # For local testing
    ray.init(address="auto", namespace="rag-serving")
    serve.start(detached=True)
    
    # Deploy services
    app = deploy_services()
    serve.run(app, name="rag-application", route_prefix="/")
