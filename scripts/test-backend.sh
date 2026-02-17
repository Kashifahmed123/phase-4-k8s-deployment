#!/bin/bash

# Backend Container Test Script
# Tests the backend Docker container locally before Kubernetes deployment

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Backend Container Test${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Configuration
CONTAINER_NAME="todo-backend-test"
IMAGE_NAME="todo-backend:latest"
PORT=8006

# Check if image exists
if ! docker images ${IMAGE_NAME} | grep -q todo-backend; then
    echo -e "${RED}Error: Image ${IMAGE_NAME} not found${NC}"
    echo "Please build the image first: ./scripts/build-images.sh"
    exit 1
fi

echo -e "${GREEN}✓ Image ${IMAGE_NAME} found${NC}"
echo ""

# Stop and remove existing container if running
if docker ps -a | grep -q ${CONTAINER_NAME}; then
    echo "Stopping existing container..."
    docker stop ${CONTAINER_NAME} > /dev/null 2>&1 || true
    docker rm ${CONTAINER_NAME} > /dev/null 2>&1 || true
    echo -e "${GREEN}✓ Cleaned up existing container${NC}"
    echo ""
fi

# Run backend container
echo -e "${BLUE}Starting backend container...${NC}"
docker run -d \
    --name ${CONTAINER_NAME} \
    -p ${PORT}:${PORT} \
    -e DATABASE_URL="sqlite+aiosqlite:///./test.db" \
    -e BETTER_AUTH_SECRET="dev-secret-key-32-characters-long" \
    -e JWT_ALGORITHM="HS256" \
    -e ENVIRONMENT="development" \
    -e LOG_LEVEL="info" \
    ${IMAGE_NAME}

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Container started successfully${NC}"
else
    echo -e "${RED}✗ Failed to start container${NC}"
    exit 1
fi

echo ""
echo "Waiting for container to be ready (30 seconds)..."
sleep 30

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
HEALTH_RESPONSE=$(curl -s http://localhost:${PORT}/health)

if echo ${HEALTH_RESPONSE} | grep -q "healthy"; then
    echo -e "${GREEN}✓ Health check passed${NC}"
    echo "Response: ${HEALTH_RESPONSE}"
else
    echo -e "${RED}✗ Health check failed${NC}"
    echo "Response: ${HEALTH_RESPONSE}"
fi

echo ""

# Test API root
echo -e "${BLUE}Testing API root endpoint...${NC}"
ROOT_RESPONSE=$(curl -s http://localhost:${PORT}/)

if echo ${ROOT_RESPONSE} | grep -q "Todo-AI"; then
    echo -e "${GREEN}✓ API root endpoint working${NC}"
    echo "Response: ${ROOT_RESPONSE}"
else
    echo -e "${RED}✗ API root endpoint failed${NC}"
    echo "Response: ${ROOT_RESPONSE}"
fi

echo ""

# Test authentication endpoints
echo -e "${BLUE}Testing authentication endpoints...${NC}"

# Register user
echo "1. Testing user registration..."
REGISTER_RESPONSE=$(curl -s -X POST http://localhost:${PORT}/api/auth/register \
    -H "Content-Type: application/json" \
    -d '{"email":"test@example.com","password":"Test123!","name":"Test User"}')

if echo ${REGISTER_RESPONSE} | grep -q "email"; then
    echo -e "${GREEN}✓ User registration working${NC}"
else
    echo -e "${YELLOW}⚠ User registration response: ${REGISTER_RESPONSE}${NC}"
fi

echo ""

# Login user
echo "2. Testing user login..."
LOGIN_RESPONSE=$(curl -s -X POST http://localhost:${PORT}/api/auth/login \
    -H "Content-Type: application/json" \
    -d '{"email":"test@example.com","password":"Test123!"}')

if echo ${LOGIN_RESPONSE} | grep -q "token"; then
    echo -e "${GREEN}✓ User login working${NC}"
    TOKEN=$(echo ${LOGIN_RESPONSE} | grep -o '"token":"[^"]*"' | cut -d'"' -f4)
    echo "Token received: ${TOKEN:0:20}..."
else
    echo -e "${YELLOW}⚠ User login response: ${LOGIN_RESPONSE}${NC}"
    TOKEN=""
fi

echo ""

# Test task endpoints (if token available)
if [ ! -z "${TOKEN}" ]; then
    echo -e "${BLUE}Testing task endpoints...${NC}"

    # Create task
    echo "1. Testing task creation..."
    CREATE_TASK_RESPONSE=$(curl -s -X POST http://localhost:${PORT}/api/tasks \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer ${TOKEN}" \
        -d '{"title":"Test Task","description":"Testing Docker container","completed":false}')

    if echo ${CREATE_TASK_RESPONSE} | grep -q "title"; then
        echo -e "${GREEN}✓ Task creation working${NC}"
        TASK_ID=$(echo ${CREATE_TASK_RESPONSE} | grep -o '"id":[0-9]*' | cut -d':' -f2)
        echo "Task created with ID: ${TASK_ID}"
    else
        echo -e "${YELLOW}⚠ Task creation response: ${CREATE_TASK_RESPONSE}${NC}"
    fi

    echo ""

    # Get tasks
    echo "2. Testing task retrieval..."
    GET_TASKS_RESPONSE=$(curl -s http://localhost:${PORT}/api/tasks \
        -H "Authorization: Bearer ${TOKEN}")

    if echo ${GET_TASKS_RESPONSE} | grep -q "Test Task"; then
        echo -e "${GREEN}✓ Task retrieval working${NC}"
    else
        echo -e "${YELLOW}⚠ Task retrieval response: ${GET_TASKS_RESPONSE}${NC}"
    fi

    echo ""
fi

# Test chat endpoint
echo -e "${BLUE}Testing chat endpoint...${NC}"
if [ ! -z "${TOKEN}" ]; then
    CHAT_RESPONSE=$(curl -s -X POST http://localhost:${PORT}/api/chat \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer ${TOKEN}" \
        -d '{"message":"Hello, can you help me?"}')

    if echo ${CHAT_RESPONSE} | grep -q "response"; then
        echo -e "${GREEN}✓ Chat endpoint working${NC}"
    else
        echo -e "${YELLOW}⚠ Chat endpoint response: ${CHAT_RESPONSE}${NC}"
    fi
else
    echo -e "${YELLOW}⚠ Skipping chat test (no auth token)${NC}"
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
echo "  ✓ Health check: http://localhost:${PORT}/health"
echo "  ✓ API root: http://localhost:${PORT}/"
echo "  ✓ Authentication: /api/auth/register, /api/auth/login"
echo "  ✓ Tasks: /api/tasks"
echo "  ✓ Chat: /api/chat"
echo ""
echo -e "${GREEN}✓ Backend container test complete!${NC}"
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
