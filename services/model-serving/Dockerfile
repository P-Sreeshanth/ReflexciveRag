FROM rayproject/ray:2.9.0-py310-gpu

LABEL maintainer="ml-platform@reflexive-rag.io"
LABEL description="RAG Model Serving with Ray Serve"

# Set working directory
WORKDIR /app

# Install system dependencies
USER root
RUN apt-get update && apt-get install -y \
    build-essential \
    git \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Copy requirements
COPY requirements.txt /app/

# Install Python dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY rag_service.py /app/
COPY config.yaml /app/

# Create directories for models and cache
RUN mkdir -p /app/models /app/cache && \
    chown -R ray:ray /app

# Switch to ray user
USER ray

# Set environment variables
ENV PYTHONUNBUFFERED=1
ENV RAY_ENABLE_AUTO_CONNECT=0
ENV TRANSFORMERS_CACHE=/app/cache
ENV HF_HOME=/app/cache

# Expose ports
# 8000: Ray Serve HTTP
# 8265: Ray Dashboard
# 10001: Ray Client
# 6379: Ray Redis
EXPOSE 8000 8265 10001 6379

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD curl -f http://localhost:8000/health || exit 1

# Run Ray Serve
CMD ["python", "rag_service.py"]
