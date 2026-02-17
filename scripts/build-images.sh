#!/bin/bash

# Build script for Todo-AI Docker images
# Usage: ./scripts/build-images.sh [version]
# Example: ./scripts/build-images.sh v1.0.0

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
BACKEND_IMAGE="todo-backend"
FRONTEND_IMAGE="todo-frontend"
VERSION="${1:-latest}"
BACKEND_SIZE_LIMIT=314572800  # 300MB in bytes
FRONTEND_SIZE_LIMIT=524288000  # 500MB in bytes

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Todo-AI Docker Image Build Script${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Check if Docker is running
if ! docker info > /dev/null 2>&1; then
    echo -e "${RED}Error: Docker is not running${NC}"
    echo "Please start Docker Desktop and try again"
    exit 1
fi

echo -e "${GREEN}✓ Docker is running${NC}"
echo ""

# Build backend image
echo -e "${BLUE}Building backend image...${NC}"
echo "Image: ${BACKEND_IMAGE}:${VERSION}"
echo "Dockerfile: k8s/dockerfiles/backend.Dockerfile"
echo "Context: ./backend"
echo ""

docker build \
    -f k8s/dockerfiles/backend.Dockerfile \
    -t ${BACKEND_IMAGE}:${VERSION} \
    ./backend

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Backend image built successfully${NC}"
else
    echo -e "${RED}✗ Backend image build failed${NC}"
    exit 1
fi

# Check backend image size
BACKEND_SIZE=$(docker images ${BACKEND_IMAGE}:${VERSION} --format "{{.Size}}" | head -1)
BACKEND_SIZE_BYTES=$(docker inspect ${BACKEND_IMAGE}:${VERSION} --format='{{.Size}}')

echo "Backend image size: ${BACKEND_SIZE}"

if [ ${BACKEND_SIZE_BYTES} -gt ${BACKEND_SIZE_LIMIT} ]; then
    echo -e "${YELLOW}⚠ Warning: Backend image exceeds 300MB target${NC}"
else
    echo -e "${GREEN}✓ Backend image size within target (< 300MB)${NC}"
fi

echo ""

# Build frontend image
echo -e "${BLUE}Building frontend image...${NC}"
echo "Image: ${FRONTEND_IMAGE}:${VERSION}"
echo "Dockerfile: k8s/dockerfiles/frontend.Dockerfile"
echo "Context: ./frontend"
echo ""

docker build \
    -f k8s/dockerfiles/frontend.Dockerfile \
    -t ${FRONTEND_IMAGE}:${VERSION} \
    ./frontend

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Frontend image built successfully${NC}"
else
    echo -e "${RED}✗ Frontend image build failed${NC}"
    exit 1
fi

# Check frontend image size
FRONTEND_SIZE=$(docker images ${FRONTEND_IMAGE}:${VERSION} --format "{{.Size}}" | head -1)
FRONTEND_SIZE_BYTES=$(docker inspect ${FRONTEND_IMAGE}:${VERSION} --format='{{.Size}}')

echo "Frontend image size: ${FRONTEND_SIZE}"

if [ ${FRONTEND_SIZE_BYTES} -gt ${FRONTEND_SIZE_LIMIT} ]; then
    echo -e "${YELLOW}⚠ Warning: Frontend image exceeds 500MB target${NC}"
else
    echo -e "${GREEN}✓ Frontend image size within target (< 500MB)${NC}"
fi

echo ""

# Tag with additional versions if not latest
if [ "${VERSION}" != "latest" ]; then
    echo -e "${BLUE}Tagging images...${NC}"

    # Tag backend
    docker tag ${BACKEND_IMAGE}:${VERSION} ${BACKEND_IMAGE}:latest
    echo -e "${GREEN}✓ Tagged ${BACKEND_IMAGE}:${VERSION} as latest${NC}"

    # Tag frontend
    docker tag ${FRONTEND_IMAGE}:${VERSION} ${FRONTEND_IMAGE}:latest
    echo -e "${GREEN}✓ Tagged ${FRONTEND_IMAGE}:${VERSION} as latest${NC}"

    echo ""
fi

# Summary
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Build Summary${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo "Backend Image:"
echo "  Name: ${BACKEND_IMAGE}:${VERSION}"
echo "  Size: ${BACKEND_SIZE}"
echo ""
echo "Frontend Image:"
echo "  Name: ${FRONTEND_IMAGE}:${VERSION}"
echo "  Size: ${FRONTEND_SIZE}"
echo ""

# List built images
echo "Built images:"
docker images | grep -E "(REPOSITORY|todo-backend|todo-frontend)"
echo ""

echo -e "${GREEN}✓ All images built successfully!${NC}"
echo ""
echo "Next steps:"
echo "  1. Test locally: docker-compose up"
echo "  2. Load into Minikube: minikube image load ${BACKEND_IMAGE}:${VERSION}"
echo "  3. Deploy to Kubernetes: helm install todo-app ./k8s/helm/todo-app"
echo ""
