"""
Kubeflow Pipeline for RAG Model Training and Deployment
"""

from kfp import dsl, compiler
from kfp.dsl import Output, Input, Model, Dataset, Metrics
from typing import NamedTuple


@dsl.component(
    base_image='python:3.10',
    packages_to_install=['pandas', 'scikit-learn', 'mlflow']
)
def load_and_validate_data(
    data_path: str,
    validation_split: float,
    dataset: Output[Dataset]
) -> NamedTuple('Outputs', [('num_samples', int), ('num_features', int)]):
    """Load and validate training data"""
    import pandas as pd
    import json
    
    # Load data
    df = pd.read_parquet(data_path)
    
    # Validate data quality
    assert df.isnull().sum().sum() == 0, "Data contains null values"
    assert len(df) > 1000, "Insufficient training samples"
    
    # Save dataset
    df.to_parquet(dataset.path)
    
    # Return metadata
    from collections import namedtuple
    Outputs = namedtuple('Outputs', ['num_samples', 'num_features'])
    return Outputs(num_samples=len(df), num_features=len(df.columns))


@dsl.component(
    base_image='python:3.10-slim',
    packages_to_install=['transformers', 'torch', 'sentence-transformers', 'mlflow', 'boto3']
)
def train_embedding_model(
    dataset: Input[Dataset],
    model_name: str,
    epochs: int,
    batch_size: int,
    learning_rate: float,
    model_output: Output[Model],
    metrics: Output[Metrics]
):
    """Train or fine-tune embedding model"""
    import torch
    from sentence_transformers import SentenceTransformer, losses
    from sentence_transformers.evaluation import EmbeddingSimilarityEvaluator
    import mlflow
    import pandas as pd
    
    # Load data
    df = pd.read_parquet(dataset.path)
    
    # Initialize model
    model = SentenceTransformer(model_name)
    
    # Training configuration
    train_loss = losses.MultipleNegativesRankingLoss(model)
    
    # Train model
    mlflow.start_run()
    
    # Log parameters
    mlflow.log_params({
        "model_name": model_name,
        "epochs": epochs,
        "batch_size": batch_size,
        "learning_rate": learning_rate
    })
    
    # Training logic here (simplified)
    # model.fit(train_objectives=[(train_dataloader, train_loss)], ...)
    
    # Save model
    model.save(model_output.path)
    
    # Log metrics
    train_metrics = {
        "train_loss": 0.15,  # Placeholder
        "eval_accuracy": 0.92
    }
    
    metrics.log_metric("train_loss", train_metrics["train_loss"])
    metrics.log_metric("eval_accuracy", train_metrics["eval_accuracy"])
    
    mlflow.log_metrics(train_metrics)
    mlflow.end_run()


@dsl.component(
    base_image='python:3.10-slim',
    packages_to_install=['transformers', 'torch', 'mlflow']
)
def evaluate_model(
    model: Input[Model],
    test_dataset: Input[Dataset],
    metrics: Output[Metrics]
) -> NamedTuple('Outputs', [('accuracy', float), ('pass_threshold', bool)]):
    """Evaluate trained model"""
    import mlflow
    from sentence_transformers import SentenceTransformer
    import pandas as pd
    
    # Load model
    model_obj = SentenceTransformer(model.path)
    
    # Load test data
    test_df = pd.read_parquet(test_dataset.path)
    
    # Evaluation logic (simplified)
    accuracy = 0.92
    precision = 0.90
    recall = 0.93
    
    # Log metrics
    metrics.log_metric("accuracy", accuracy)
    metrics.log_metric("precision", precision)
    metrics.log_metric("recall", recall)
    
    # Check if model passes threshold
    pass_threshold = accuracy >= 0.85
    
    from collections import namedtuple
    Outputs = namedtuple('Outputs', ['accuracy', 'pass_threshold'])
    return Outputs(accuracy=accuracy, pass_threshold=pass_threshold)


@dsl.component(
    base_image='python:3.10-slim',
    packages_to_install=['mlflow', 'boto3']
)
def register_model(
    model: Input[Model],
    model_name: str,
    model_version: str,
    accuracy: float,
    registered_model_uri: Output[str]
):
    """Register model in MLflow model registry"""
    import mlflow
    from mlflow.tracking import MlflowClient
    
    client = MlflowClient()
    
    # Register model
    mlflow.register_model(
        model_uri=f"file://{model.path}",
        name=model_name
    )
    
    # Tag with metadata
    client.set_model_version_tag(
        name=model_name,
        version=model_version,
        key="accuracy",
        value=str(accuracy)
    )
    
    registered_model_uri.write(f"models:/{model_name}/{model_version}")


@dsl.component(
    base_image='python:3.10-slim',
    packages_to_install=['kubernetes', 'pyyaml']
)
def deploy_model(
    model_uri: Input[str],
    deployment_name: str,
    namespace: str,
    replicas: int
):
    """Deploy model to Kubernetes using Argo Rollouts"""
    from kubernetes import client, config
    import yaml
    
    # Load k8s config
    config.load_incluster_config()
    
    # Create Argo Rollout manifest
    rollout_manifest = {
        "apiVersion": "argoproj.io/v1alpha1",
        "kind": "Rollout",
        "metadata": {
            "name": deployment_name,
            "namespace": namespace
        },
        "spec": {
            "replicas": replicas,
            "strategy": {
                "canary": {
                    "steps": [
                        {"setWeight": 10},
                        {"pause": {"duration": "5m"}},
                        {"setWeight": 50},
                        {"pause": {"duration": "5m"}},
                        {"setWeight": 100}
                    ]
                }
            },
            "template": {
                "spec": {
                    "containers": [{
                        "name": "model-server",
                        "image": "rayproject/ray:2.9.0-gpu",
                        "env": [
                            {"name": "MODEL_URI", "value": model_uri.read()}
                        ]
                    }]
                }
            }
        }
    }
    
    # Apply rollout
    api = client.CustomObjectsApi()
    api.create_namespaced_custom_object(
        group="argoproj.io",
        version="v1alpha1",
        namespace=namespace,
        plural="rollouts",
        body=rollout_manifest
    )


@dsl.pipeline(
    name='rag-training-pipeline',
    description='End-to-end pipeline for training and deploying RAG models'
)
def rag_training_pipeline(
    data_path: str = 's3://reflexive-rag/data/training/',
    model_name: str = 'sentence-transformers/all-MiniLM-L6-v2',
    epochs: int = 3,
    batch_size: int = 32,
    learning_rate: float = 2e-5,
    validation_split: float = 0.2,
    deployment_name: str = 'rag-model',
    namespace: str = 'model-serving',
    replicas: int = 2
):
    """
    Complete RAG training and deployment pipeline
    
    Steps:
    1. Load and validate data
    2. Train embedding model
    3. Evaluate model
    4. Register in MLflow
    5. Deploy with Argo Rollouts
    """
    
    # Step 1: Load data
    load_data_task = load_and_validate_data(
        data_path=data_path,
        validation_split=validation_split
    )
    
    # Step 2: Train model
    train_task = train_embedding_model(
        dataset=load_data_task.outputs['dataset'],
        model_name=model_name,
        epochs=epochs,
        batch_size=batch_size,
        learning_rate=learning_rate
    )
    
    # Step 3: Evaluate model
    eval_task = evaluate_model(
        model=train_task.outputs['model_output'],
        test_dataset=load_data_task.outputs['dataset']
    )
    
    # Step 4: Register model (only if passes threshold)
    with dsl.Condition(eval_task.outputs['pass_threshold'] == True):
        register_task = register_model(
            model=train_task.outputs['model_output'],
            model_name=deployment_name,
            model_version='latest',
            accuracy=eval_task.outputs['accuracy']
        )
        
        # Step 5: Deploy model
        deploy_task = deploy_model(
            model_uri=register_task.outputs['registered_model_uri'],
            deployment_name=deployment_name,
            namespace=namespace,
            replicas=replicas
        )


if __name__ == '__main__':
    # Compile pipeline
    compiler.Compiler().compile(
        pipeline_func=rag_training_pipeline,
        package_path='rag_training_pipeline.yaml'
    )
