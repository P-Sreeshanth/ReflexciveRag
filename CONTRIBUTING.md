# Contributing to Reflexive RAG Platform

Thank you for your interest in contributing! This document provides guidelines and instructions for contributing.

## Code of Conduct

By participating in this project, you agree to abide by our Code of Conduct:

- Be respectful and inclusive
- Welcome newcomers
- Focus on what is best for the community
- Show empathy towards other community members

## How to Contribute

### Reporting Bugs

1. Check if the bug has already been reported in [Issues](https://github.com/your-org/reflexive-rag-platform/issues)
2. If not, create a new issue with:
   - Clear title and description
   - Steps to reproduce
   - Expected vs actual behavior
   - Environment details (OS, K8s version, etc.)
   - Relevant logs or screenshots

### Suggesting Enhancements

1. Check existing issues and discussions
2. Create an issue with the "enhancement" label
3. Provide:
   - Clear use case
   - Proposed solution
   - Alternative approaches considered
   - Impact on existing functionality

### Pull Requests

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Update documentation
7. Commit with clear messages (`git commit -m 'Add amazing feature'`)
8. Push to your fork (`git push origin feature/amazing-feature`)
9. Open a Pull Request

## Development Setup

### Prerequisites

- Python 3.10+
- Docker
- kubectl
- Terraform
- Helm
- Pre-commit hooks

### Local Development

```bash
# Clone your fork
git clone https://github.com/YOUR_USERNAME/reflexive-rag-platform.git
cd reflexive-rag-platform

# Install pre-commit hooks
pip install pre-commit
pre-commit install

# Install Python dependencies
pip install -r requirements-dev.txt

# Run tests
pytest tests/ -v

# Run linters
flake8 services/
black services/
mypy services/
```

### Testing Changes

```bash
# Unit tests
pytest tests/unit/ -v --cov

# Integration tests (requires cluster)
pytest tests/integration/ -v

# End-to-end tests
pytest tests/e2e/ -v
```

## Coding Standards

### Python

- Follow PEP 8 style guide
- Use type hints
- Document all functions/classes
- Maximum line length: 127 characters
- Use f-strings for formatting

```python
def process_query(query: str, max_tokens: int = 100) -> Dict[str, Any]:
    """
    Process RAG query and return response.
    
    Args:
        query: User query string
        max_tokens: Maximum tokens in response
        
    Returns:
        Dictionary containing response and metadata
    """
    # Implementation
    pass
```

### Terraform

- Use consistent naming conventions
- Add descriptions to all variables
- Tag all resources appropriately
- Use modules for reusability

```hcl
variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
  
  validation {
    condition     = length(var.cluster_name) > 0
    error_message = "Cluster name cannot be empty"
  }
}
```

### Kubernetes Manifests

- Use YAML for manifests
- Include resource limits/requests
- Add labels and annotations
- Use namespaces appropriately

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: rag-service
  labels:
    app: rag-service
    version: v1
spec:
  replicas: 2
  template:
    spec:
      containers:
      - name: rag-service
        resources:
          requests:
            memory: "1Gi"
            cpu: "500m"
          limits:
            memory: "2Gi"
            cpu: "1000m"
```

## Documentation

### Code Documentation

- All public functions/classes must have docstrings
- Use Google-style docstrings
- Include examples for complex functionality

### User Documentation

- Update relevant docs in `docs/` directory
- Include step-by-step instructions
- Add screenshots/diagrams when helpful
- Keep examples up-to-date

### API Documentation

- Document all endpoints
- Include request/response examples
- Note any authentication requirements
- Document error codes

## Commit Messages

Follow conventional commits:

```
<type>(<scope>): <subject>

<body>

<footer>
```

**Types:**
- `feat`: New feature
- `fix`: Bug fix
- `docs`: Documentation changes
- `style`: Code style changes (formatting)
- `refactor`: Code refactoring
- `perf`: Performance improvements
- `test`: Adding tests
- `chore`: Maintenance tasks
- `ci`: CI/CD changes

**Example:**
```
feat(model-serving): add support for batch inference

Implement batch inference endpoint to improve throughput
for high-volume scenarios. Includes:
- New /batch-inference endpoint
- Queue management
- Response aggregation

Closes #123
```

## Review Process

1. **Automated Checks**: All PRs must pass CI/CD pipeline
   - Linting
   - Tests
   - Security scans
   - Build validation

2. **Code Review**: At least one maintainer approval required
   - Code quality
   - Test coverage
   - Documentation
   - Performance impact

3. **Integration Testing**: Test in staging environment

4. **Merge**: Squash and merge to main branch

## Release Process

1. Version bump in appropriate files
2. Update CHANGELOG.md
3. Create release branch
4. Tag release (`vX.Y.Z`)
5. Deploy to staging
6. Run smoke tests
7. Deploy to production
8. Create GitHub release with notes

## Getting Help

- 💬 [Slack Community](https://slack.reflexive-rag.io)
- 📧 [Mailing List](mailto:dev@reflexive-rag.io)
- 📖 [Documentation](https://docs.reflexive-rag.io)
- 🎥 [Development Videos](https://www.youtube.com/@reflexive-rag)

## Recognition

Contributors will be:
- Listed in CONTRIBUTORS.md
- Mentioned in release notes
- Invited to contributor meetings
- Given contributor badge on Slack

## License

By contributing, you agree that your contributions will be licensed under the MIT License.

Thank you for making Reflexive RAG Platform better! 🚀
