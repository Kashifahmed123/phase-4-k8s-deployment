# Docker Build Guide

**Purpose**: Build optimized Docker images for the Todo-AI application

**Target Audience**: Developers building container images for Phase IV deployment

**Prerequisites**: Docker Desktop installed and running

---

## Overview

This guide explains how to build production-ready Docker images for both the backend (FastAPI) and frontend (Next.js) services. The images use multi-stage builds to minimize size and optimize for production deployment.

## Image Specifications

### Backend Image
- **Base Image**: python:3.13-slim
- **Build Strategy**: Multi-stage (builder + runtime)
- **Package Manager**: uv (fast Python package installer)
- **Target Size**: < 300MB
- **Port**: 8006
- **Health Check**: /health endpoint

### Frontend Image
- **Base Image**: node:20-alpine
- **Build Strategy**: Multi-stage (deps + builder + runtime)
- **Build Tool**: Next.js standalone output
- **Target Size**: < 500MB
- **Port**: 3000
- **Health Check**: /api/health endpoint

---

## Quick Start

### Build Both Images

```bash
# From repository root
cd /path/to/Todo-App-Final

# Build backend image
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:latest ./backend

# Build frontend image
docker build -f k8s/dockerfiles/frontend.Dockerfile -t todo-frontend:latest ./frontend
```

### Verify Images

```bash
# List images
docker images | grep todo

# Expected output:
# todo-backend    latest    abc123def456   1 minute ago   280MB
# todo-frontend   latest    def456ghi789   2 minutes ago   450MB

# Check image details
docker inspect todo-backend:latest
docker inspect todo-frontend:latest
```

---

## Backend Dockerfile Explained

### Multi-Stage Build Structure

**Stage 1: Builder**
- Installs uv package manager
- Copies only dependency files first (for layer caching)
- Installs Python packages
- Creates optimized dependency layer

**Stage 2: Runtime**
- Uses minimal python:3.13-slim base
- Copies only necessary files from builder
- Sets up non-root user (uid 1000)
- Configures health check
- Exposes port 8006

### Build Command

```bash
docker build \
  -f k8s/dockerfiles/backend.Dockerfile \
  -t todo-backend:latest \
  ./backend
```

**Build Arguments** (optional):
```bash
docker build \
  -f k8s/dockerfiles/backend.Dockerfile \
  -t todo-backend:v1.0.0 \
  --build-arg PYTHON_VERSION=3.13 \
  ./backend
```

### Build Context

The build context is `./backend`, which includes:
- `src/` - Application source code
- `pyproject.toml` - Python dependencies
- `uv.lock` - Locked dependency versions
- `.dockerignore` - Files to exclude from image

**Important**: The `.dockerignore` file excludes:
- `__pycache__/`, `*.pyc` - Python bytecode
- `.venv/`, `venv/` - Virtual environments
- `.env*` - Environment files (secrets)
- `tests/` - Test files
- `*.db` - Database files

### Layer Optimization

The Dockerfile is optimized for layer caching:

1. **Base image** (cached unless version changes)
2. **System dependencies** (cached unless apt packages change)
3. **uv installation** (cached unless uv version changes)
4. **Dependency files** (cached unless pyproject.toml/uv.lock change)
5. **Python packages** (cached unless dependencies change)
6. **Application code** (rebuilt on every code change)

This means code changes only rebuild the final layer, making builds fast.

### Health Check

The backend image includes a health check:
```dockerfile
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
  CMD curl -f http://localhost:8006/health || exit 1
```

**Test health check**:
```bash
docker run -d --name backend-test -p 8006:8006 todo-backend:latest
docker inspect --format='{{.State.Health.Status}}' backend-test
# Expected: healthy (after 30s start period)
```

---

## Frontend Dockerfile Explained

### Multi-Stage Build Structure

**Stage 1: Dependencies**
- Installs Node.js dependencies
- Uses node:20-alpine for minimal size
- Caches node_modules layer

**Stage 2: Builder**
- Copies source code and dependencies
- Runs Next.js build with standalone output
- Generates optimized production build

**Stage 3: Runtime**
- Uses minimal node:20-alpine base
- Copies only standalone output (no source code)
- Sets up non-root user (uid 1000)
- Configures health check
- Exposes port 3000

### Build Command

```bash
docker build \
  -f k8s/dockerfiles/frontend.Dockerfile \
  -t todo-frontend:latest \
  ./frontend
```

**Build Arguments** (optional):
```bash
docker build \
  -f k8s/dockerfiles/frontend.Dockerfile \
  -t todo-frontend:v1.0.0 \
  --build-arg NODE_VERSION=20 \
  --build-arg NEXT_PUBLIC_API_URL=http://backend-service:8006 \
  ./frontend
```

### Build Context

The build context is `./frontend`, which includes:
- `src/` - Application source code
- `package.json` - Node.js dependencies
- `package-lock.json` - Locked dependency versions
- `next.config.js` - Next.js configuration
- `.dockerignore` - Files to exclude from image

**Important**: The `.dockerignore` file excludes:
- `node_modules/` - Dependencies (reinstalled in image)
- `.next/` - Build output (rebuilt in image)
- `.env*` - Environment files (secrets)
- `__tests__/` - Test files

### Next.js Standalone Output

The frontend uses Next.js standalone output mode for minimal image size:

**next.config.js**:
```javascript
module.exports = {
  output: 'standalone',
  // ... other config
}
```

This generates a self-contained output in `.next/standalone/` that includes:
- Only necessary dependencies
- Optimized server code
- Static assets

**Size comparison**:
- Full build: ~800MB
- Standalone: ~450MB (44% reduction)

### Health Check

The frontend image includes a health check:
```dockerfile
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:3000/api/health || exit 1
```

**Test health check**:
```bash
docker run -d --name frontend-test -p 3000:3000 \
  -e NEXT_PUBLIC_API_URL=http://localhost:8006 \
  todo-frontend:latest
docker inspect --format='{{.State.Health.Status}}' frontend-test
# Expected: healthy (after 20s start period)
```

---

## Build Optimization Tips

### 1. Use Build Cache

Docker caches layers to speed up builds. To maximize cache hits:

```bash
# First build (slow - no cache)
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:latest ./backend

# Subsequent builds (fast - uses cache)
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:latest ./backend
```

**Cache invalidation**: Layers are rebuilt when:
- Dockerfile changes
- Files copied in that layer change
- Parent layers are rebuilt

### 2. Order Dockerfile Commands

Place frequently changing commands last:
1. Base image (rarely changes)
2. System dependencies (rarely changes)
3. Package dependencies (changes occasionally)
4. Application code (changes frequently)

### 3. Minimize Layer Size

Each `RUN`, `COPY`, `ADD` creates a layer. Combine commands:

**Bad** (3 layers):
```dockerfile
RUN apt-get update
RUN apt-get install -y curl
RUN apt-get clean
```

**Good** (1 layer):
```dockerfile
RUN apt-get update && \
    apt-get install -y curl && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*
```

### 4. Use .dockerignore

Exclude unnecessary files from build context:
- Reduces context size
- Speeds up build
- Prevents secrets from being copied

**Check context size**:
```bash
# See what's being sent to Docker daemon
docker build -f k8s/dockerfiles/backend.Dockerfile --no-cache ./backend 2>&1 | grep "Sending build context"
```

### 5. Multi-Stage Builds

Use multi-stage builds to:
- Separate build dependencies from runtime
- Reduce final image size
- Keep production images minimal

**Size comparison**:
- Single-stage backend: ~500MB
- Multi-stage backend: ~280MB (44% reduction)

---

## Testing Images Locally

### Backend Testing

**1. Run backend container**:
```bash
docker run -d \
  --name backend-test \
  -p 8006:8006 \
  -e DATABASE_URL="sqlite+aiosqlite:///./test.db" \
  -e BETTER_AUTH_SECRET="dev-secret-key-32-characters-long" \
  -e JWT_ALGORITHM="HS256" \
  todo-backend:latest
```

**2. Test endpoints**:
```bash
# Health check
curl http://localhost:8006/health
# Expected: {"status":"healthy"}

# API root
curl http://localhost:8006/
# Expected: {"message":"Todo-AI Phase III API","version":"3.0.0","status":"operational"}

# Register user
curl -X POST http://localhost:8006/api/auth/register \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"Test123!","name":"Test User"}'

# Login
curl -X POST http://localhost:8006/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"Test123!"}'
```

**3. Check logs**:
```bash
docker logs backend-test
# Expected: Uvicorn running on http://0.0.0.0:8006
```

**4. Cleanup**:
```bash
docker stop backend-test
docker rm backend-test
```

### Frontend Testing

**1. Run frontend container**:
```bash
docker run -d \
  --name frontend-test \
  -p 3000:3000 \
  -e NEXT_PUBLIC_API_URL=http://localhost:8006 \
  todo-frontend:latest
```

**2. Test endpoints**:
```bash
# Health check
curl http://localhost:3000/api/health
# Expected: {"status":"ok"}

# Open in browser
# Navigate to: http://localhost:3000
```

**3. Check logs**:
```bash
docker logs frontend-test
# Expected: ready - started server on 0.0.0.0:3000
```

**4. Cleanup**:
```bash
docker stop frontend-test
docker rm frontend-test
```

### Full Stack Testing with Docker Compose

**Create docker-compose.yml** (for local testing):
```yaml
version: '3.8'

services:
  backend:
    image: todo-backend:latest
    ports:
      - "8006:8006"
    environment:
      - DATABASE_URL=sqlite+aiosqlite:///./test.db
      - BETTER_AUTH_SECRET=dev-secret-key-32-characters-long
      - JWT_ALGORITHM=HS256
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8006/health"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 30s

  frontend:
    image: todo-frontend:latest
    ports:
      - "3000:3000"
    environment:
      - NEXT_PUBLIC_API_URL=http://backend:8006
    depends_on:
      backend:
        condition: service_healthy
    healthcheck:
      test: ["CMD", "wget", "--no-verbose", "--tries=1", "--spider", "http://localhost:3000/api/health"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 20s
```

**Run full stack**:
```bash
docker-compose up -d
docker-compose ps
docker-compose logs -f
```

**Test full application**:
1. Open browser to http://localhost:3000
2. Register a new user
3. Login
4. Create tasks
5. Test AI chatbot

**Cleanup**:
```bash
docker-compose down
```

---

## Image Tagging Strategy

### Development Tags

```bash
# Latest (for local development)
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:latest ./backend

# With commit SHA (for traceability)
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:$(git rev-parse --short HEAD) ./backend

# With timestamp (for versioning)
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:$(date +%Y%m%d-%H%M%S) ./backend
```

### Production Tags

```bash
# Semantic versioning
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:v1.0.0 ./backend
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:v1.0 ./backend
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:v1 ./backend

# Tag with multiple versions
docker tag todo-backend:v1.0.0 todo-backend:v1.0
docker tag todo-backend:v1.0.0 todo-backend:v1
docker tag todo-backend:v1.0.0 todo-backend:latest
```

### Registry Tags (for cloud deployment)

```bash
# Docker Hub
docker tag todo-backend:latest username/todo-backend:latest
docker push username/todo-backend:latest

# Private registry
docker tag todo-backend:latest registry.example.com/todo-backend:latest
docker push registry.example.com/todo-backend:latest
```

---

## Troubleshooting

### Build Fails with "No Space Left on Device"

**Issue**: Docker runs out of disk space

**Solution**:
```bash
# Clean up unused images
docker image prune -a

# Clean up build cache
docker builder prune -a

# Check disk usage
docker system df
```

### Build is Very Slow

**Issue**: Build takes too long

**Solutions**:
1. **Check .dockerignore**: Ensure large files are excluded
2. **Use build cache**: Don't use `--no-cache` unless necessary
3. **Optimize layer order**: Put frequently changing commands last
4. **Use faster base images**: Alpine images are smaller and faster

### Image Size Too Large

**Issue**: Image exceeds target size

**Solutions**:
1. **Use multi-stage builds**: Separate build and runtime stages
2. **Use minimal base images**: Alpine or slim variants
3. **Clean up in same layer**: Remove temporary files in same RUN command
4. **Exclude unnecessary files**: Update .dockerignore

**Check layer sizes**:
```bash
docker history todo-backend:latest
```

### Container Won't Start

**Issue**: Container exits immediately

**Solutions**:
```bash
# Check logs
docker logs <container-name>

# Run interactively
docker run -it todo-backend:latest /bin/bash

# Check health status
docker inspect --format='{{.State.Health.Status}}' <container-name>
```

### Health Check Fails

**Issue**: Container marked as unhealthy

**Solutions**:
```bash
# Check health check logs
docker inspect --format='{{range .State.Health.Log}}{{.Output}}{{end}}' <container-name>

# Test health endpoint manually
docker exec <container-name> curl -f http://localhost:8006/health

# Increase start period if app takes longer to start
# Edit Dockerfile: --start-period=60s
```

---

## Next Steps

After building images:

1. **Test locally**: Run containers with docker run or docker-compose
2. **Load into Minikube**: `minikube image load todo-backend:latest`
3. **Deploy to Kubernetes**: Follow `docs/helm-deployment.md`
4. **Verify deployment**: Check pods, services, and application functionality

---

## Additional Resources

- **Docker Documentation**: https://docs.docker.com/
- **Multi-Stage Builds**: https://docs.docker.com/build/building/multi-stage/
- **Best Practices**: https://docs.docker.com/develop/dev-best-practices/
- **Dockerfile Reference**: https://docs.docker.com/engine/reference/builder/

---

## Build Script

For convenience, use the automated build script:

```bash
# Build both images
./scripts/build-images.sh

# Build with version tag
./scripts/build-images.sh v1.0.0

# Build and push to registry
./scripts/build-images.sh v1.0.0 --push
```

See `scripts/build-images.sh` for implementation details.
