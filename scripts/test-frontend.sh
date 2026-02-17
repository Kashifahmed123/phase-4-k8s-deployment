#!/bin/bash

# Frontend Container Test Script
# Tests the frontend Docker container locally before Kubernetes deployment

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Frontend Container Test${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Configuration
CONTAINER_NAME="todo-frontend-test"
IMAGE_NAME="todo-frontend:latest"
PORT=3000
BACKEND_URL="http://localhost:8006"

# Check if image exists
if ! docker images ${IMAGE_NAME} | grep -q todo-frontend; then
    echo -e "${RED}Error: Image ${IMAGE_NAME} not found${NC}"
    echo "Please build the image first: ./scripts/build-images.sh"
    exit 1
fi

echo -e "${GREEN}✓ Image ${IMAGE_NAME} found${NC}"
echo ""

# Check if backend is running
echo "Checking if backend is available..."
if curl -s http://localhost:8006/health > /dev/null 2>&1; then
    echo -e "${GREEN}✓ Backend is running at ${BACKEND_URL}${NC}"
else
    echo -e "${YELLOW}⚠ Backend is not running at ${BACKEND_URL}${NC}"
    echo "Frontend will work but API calls will fail"
    echo "To start backend: docker run -d -p 8006:8006 -e DATABASE_URL='sqlite+aiosqlite:///./test.db' -e BETTER_AUTH_SECRET='dev-secret-key-32-characters-long' todo-backend:latest"
fi

echo ""

# Stop and remove existing container if running
if docker ps -a | grep -q ${CONTAINER_NAME}; then
    echo "Stopping existing container..."
    docker stop ${CONTAINER_NAME} > /dev/null 2>&1 || true
    docker rm ${CONTAINER_NAME} > /dev/null 2>&1 || true
    echo -e "${GREEN}✓ Cleaned up existing container${NC}"
    echo ""
fi

# Run frontend container
echo -e "${BLUE}Starting frontend container...${NC}"
docker run -d \
    --name ${CONTAINER_NAME} \
    -p ${PORT}:${PORT} \
    -e NEXT_PUBLIC_API_URL="${BACKEND_URL}" \
    -e NODE_ENV="production" \
    ${IMAGE_NAME}

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Container started successfully${NC}"
else
    echo -e "${RED}✗ Failed to start container${NC}"
    exit 1
fi

echo ""
echo "Waiting for container to be ready (20 seconds)..."
sleep 20

# Check if container is running
if ! docker ps | grep -q ${CONTAINER_NAME}; then
    echo -e "${RED}✗ Container is not running${NC}"
    echo "Container logs:"
    docker logs ${CONTAINER_NAME}
    exit 1
fi

echo -e "${GREEN}✓ Container is running${NC}"
echo ""

# Test health endpoint
echo -e "${BLUE}Testing health endpoint...${NC}"
HEALTH_RESPONSE=$(curl -s http://localhost:${PORT}/api/health)

if echo ${HEALTH_RESPONSE} | grep -q "ok"; then
    echo -e "${GREEN}✓ Health check passed${NC}"
    echo "Response: ${HEALTH_RESPONSE}"
else
    echo -e "${RED}✗ Health check failed${NC}"
    echo "Response: ${HEALTH_RESPONSE}"
fi

echo ""

# Test ready endpoint
echo -e "${BLUE}Testing ready endpoint...${NC}"
READY_RESPONSE=$(curl -s http://localhost:${PORT}/api/ready)

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Ready endpoint accessible${NC}"
    echo "Response: ${READY_RESPONSE}"
else
    echo -e "${YELLOW}⚠ Ready endpoint not accessible${NC}"
fi

echo ""

# Test root page
echo -e "${BLUE}Testing root page...${NC}"
ROOT_RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:${PORT}/)

if [ "${ROOT_RESPONSE}" = "200" ]; then
    echo -e "${GREEN}✓ Root page accessible (HTTP ${ROOT_RESPONSE})${NC}"
else
    echo -e "${RED}✗ Root page returned HTTP ${ROOT_RESPONSE}${NC}"
fi

echo ""

# Test static assets
echo -e "${BLUE}Testing static assets...${NC}"
FAVICON_RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:${PORT}/favicon.ico)

if [ "${FAVICON_RESPONSE}" = "200" ] || [ "${FAVICON_RESPONSE}" = "304" ]; then
    echo -e "${GREEN}✓ Static assets accessible${NC}"
else
    echo -e "${YELLOW}⚠ Static assets may not be accessible (HTTP ${FAVICON_RESPONSE})${NC}"
fi

echo ""

# Show container logs
echo -e "${BLUE}Container logs (last 20 lines):${NC}"
docker logs ${CONTAINER_NAME} --tail 20

echo ""
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Test Summary${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo "Container: ${CONTAINER_NAME}"
echo "Image: ${IMAGE_NAME}"
echo "Port: ${PORT}"
echo ""
echo "Endpoints tested:"
echo "  ✓ Health check: http://localhost:${PORT}/api/health"
echo "  ✓ Ready check: http://localhost:${PORT}/api/ready"
echo "  ✓ Root page: http://localhost:${PORT}/"
echo "  ✓ Static assets: http://localhost:${PORT}/favicon.ico"
echo ""
echo -e "${GREEN}✓ Frontend container test complete!${NC}"
echo ""
echo "Next steps:"
echo "  1. Open browser to: http://localhost:${PORT}"
echo "  2. Test login/register functionality"
echo "  3. Test task management (create, update, delete)"
echo "  4. Test AI chatbot (floating widget)"
echo ""
echo "To stop the container:"
echo "  docker stop ${CONTAINER_NAME}"
echo ""
echo "To remove the container:"
echo "  docker rm ${CONTAINER_NAME}"
echo ""
echo "To view logs:"
echo "  docker logs ${CONTAINER_NAME} -f"
echo ""
echo "Manual testing checklist:"
echo "  [ ] Login page loads"
echo "  [ ] User registration works"
echo "  [ ] User login works"
echo "  [ ] Task list displays"
echo "  [ ] Create new task works"
echo "  [ ] Update task works"
echo "  [ ] Delete task works"
echo "  [ ] AI chatbot widget appears"
echo "  [ ] AI chatbot responds to messages"
echo ""
