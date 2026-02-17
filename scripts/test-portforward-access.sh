#!/bin/bash

# Port-Forward Access Test Script
# Tests application accessibility via kubectl port-forward

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Port-Forward Access Test${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

NAMESPACE="todo-app"
TEST_RESULTS=()

# Function to record test result
record_test() {
    if [ $1 -eq 0 ]; then
        echo -e "${GREEN}✓ $2${NC}"
        TEST_RESULTS+=("PASS: $2")
    else
        echo -e "${RED}✗ $2${NC}"
        TEST_RESULTS+=("FAIL: $2")
    fi
}

# Function to cleanup port-forwards
cleanup() {
    echo ""
    echo "Cleaning up port-forwards..."
    if [ ! -z "${FRONTEND_PF_PID}" ]; then
        kill ${FRONTEND_PF_PID} 2>/dev/null || true
    fi
    if [ ! -z "${BACKEND_PF_PID}" ]; then
        kill ${BACKEND_PF_PID} 2>/dev/null || true
    fi
}

trap cleanup EXIT

# Step 1: Start frontend port-forward
echo -e "${BLUE}Step 1: Starting Frontend Port-Forward...${NC}"
kubectl port-forward -n ${NAMESPACE} svc/frontend-service 3000:3000 &
FRONTEND_PF_PID=$!

echo "Waiting for port-forward to be ready..."
sleep 3

if ! ps -p ${FRONTEND_PF_PID} > /dev/null; then
    echo -e "${RED}✗ Failed to start frontend port-forward${NC}"
    exit 1
fi

echo -e "${GREEN}✓ Frontend port-forward started (PID: ${FRONTEND_PF_PID})${NC}"
echo ""

# Step 2: Start backend port-forward
echo -e "${BLUE}Step 2: Starting Backend Port-Forward...${NC}"
kubectl port-forward -n ${NAMESPACE} svc/backend-service 8006:8006 &
BACKEND_PF_PID=$!

echo "Waiting for port-forward to be ready..."
sleep 3

if ! ps -p ${BACKEND_PF_PID} > /dev/null; then
    echo -e "${RED}✗ Failed to start backend port-forward${NC}"
    exit 1
fi

echo -e "${GREEN}✓ Backend port-forward started (PID: ${BACKEND_PF_PID})${NC}"
echo ""

# Test 1: Frontend health endpoint
echo -e "${BLUE}Test 1: Frontend Health Endpoint${NC}"
HEALTH_RESPONSE=$(curl -s http://localhost:3000/api/health 2>/dev/null || echo "")

if echo "${HEALTH_RESPONSE}" | grep -q "ok"; then
    record_test 0 "Frontend health endpoint accessible via port-forward"
    echo "Response: ${HEALTH_RESPONSE}"
else
    record_test 1 "Frontend health endpoint not accessible"
    echo "Response: ${HEALTH_RESPONSE}"
fi
echo ""

# Test 2: Frontend ready endpoint
echo -e "${BLUE}Test 2: Frontend Ready Endpoint${NC}"
READY_RESPONSE=$(curl -s http://localhost:3000/api/ready 2>/dev/null || echo "")

if echo "${READY_RESPONSE}" | grep -q "ready"; then
    record_test 0 "Frontend ready endpoint accessible via port-forward"
    echo "Response: ${READY_RESPONSE}"
else
    record_test 1 "Frontend ready endpoint not accessible"
    echo "Response: ${READY_RESPONSE}"
fi
echo ""

# Test 3: Backend health endpoint
echo -e "${BLUE}Test 3: Backend Health Endpoint${NC}"
BACKEND_HEALTH=$(curl -s http://localhost:8006/health 2>/dev/null || echo "")

if echo "${BACKEND_HEALTH}" | grep -q "healthy"; then
    record_test 0 "Backend health endpoint accessible via port-forward"
    echo "Response: ${BACKEND_HEALTH}"
else
    record_test 1 "Backend health endpoint not accessible"
    echo "Response: ${BACKEND_HEALTH}"
fi
echo ""

# Test 4: Backend ready endpoint
echo -e "${BLUE}Test 4: Backend Ready Endpoint${NC}"
BACKEND_READY=$(curl -s http://localhost:8006/ready 2>/dev/null || echo "")

if echo "${BACKEND_READY}" | grep -q "ready"; then
    record_test 0 "Backend ready endpoint accessible via port-forward"
    echo "Response: ${BACKEND_READY}"
else
    record_test 1 "Backend ready endpoint not accessible"
    echo "Response: ${BACKEND_READY}"
fi
echo ""

# Test 5: Frontend root page
echo -e "${BLUE}Test 5: Frontend Root Page${NC}"
ROOT_RESPONSE=$(curl -s -w "\n%{http_code}" http://localhost:3000/ 2>/dev/null || echo "000")
HTTP_CODE=$(echo "${ROOT_RESPONSE}" | tail -n1)

if [ "${HTTP_CODE}" = "200" ]; then
    record_test 0 "Frontend root page accessible via port-forward"
    echo "HTTP Status: ${HTTP_CODE}"
else
    record_test 1 "Frontend root page not accessible (HTTP ${HTTP_CODE})"
fi
echo ""

# Test 6: Backend API docs
echo -e "${BLUE}Test 6: Backend API Documentation${NC}"
DOCS_RESPONSE=$(curl -s -w "\n%{http_code}" http://localhost:8006/docs 2>/dev/null || echo "000")
HTTP_CODE=$(echo "${DOCS_RESPONSE}" | tail -n1)

if [ "${HTTP_CODE}" = "200" ]; then
    record_test 0 "Backend API docs accessible via port-forward"
    echo "HTTP Status: ${HTTP_CODE}"
else
    record_test 1 "Backend API docs not accessible (HTTP ${HTTP_CODE})"
fi
echo ""

# Test 7: Frontend to Backend connectivity
echo -e "${BLUE}Test 7: Frontend to Backend Connectivity${NC}"
# Test if frontend can reach backend through Kubernetes service
CONNECTIVITY_TEST=$(curl -s http://localhost:3000/api/backend/health 2>/dev/null || echo "")

if [ ! -z "${CONNECTIVITY_TEST}" ]; then
    record_test 0 "Frontend can communicate with backend"
    echo "Response: ${CONNECTIVITY_TEST}"
else
    record_test 1 "Frontend cannot communicate with backend"
fi
echo ""

# Test 8: Response time
echo -e "${BLUE}Test 8: Response Time${NC}"
FRONTEND_TIME=$(curl -s -o /dev/null -w "%{time_total}" http://localhost:3000/api/health 2>/dev/null || echo "999")
BACKEND_TIME=$(curl -s -o /dev/null -w "%{time_total}" http://localhost:8006/health 2>/dev/null || echo "999")

echo "Frontend response time: ${FRONTEND_TIME}s"
echo "Backend response time: ${BACKEND_TIME}s"

if (( $(echo "${FRONTEND_TIME} < 2.0" | bc -l) )) && (( $(echo "${BACKEND_TIME} < 2.0" | bc -l) )); then
    record_test 0 "Response times acceptable"
else
    record_test 1 "Response times too slow"
fi
echo ""

# Test Summary
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Test Summary${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

PASS_COUNT=0
FAIL_COUNT=0

for result in "${TEST_RESULTS[@]}"; do
    echo "${result}"
    if echo "${result}" | grep -q "PASS"; then
        PASS_COUNT=$((PASS_COUNT + 1))
    else
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
done

echo ""
echo "Total: ${#TEST_RESULTS[@]} tests"
echo -e "${GREEN}Passed: ${PASS_COUNT}${NC}"
echo -e "${RED}Failed: ${FAIL_COUNT}${NC}"
echo ""

if [ ${FAIL_COUNT} -eq 0 ]; then
    echo -e "${GREEN}✓ All port-forward access tests passed!${NC}"
    echo ""
    echo "Services are accessible at:"
    echo "  Frontend: http://localhost:3000"
    echo "  Backend:  http://localhost:8006"
    echo "  API Docs: http://localhost:8006/docs"
    echo ""
    echo "Port-forwards will remain active until you press Ctrl+C"
    echo ""
    echo "You can now:"
    echo "  1. Open http://localhost:3000 in your browser"
    echo "  2. Test authentication and task management"
    echo "  3. Try the AI chatbot features"
    echo ""
    echo -e "${YELLOW}Press Ctrl+C to stop port-forwards and exit${NC}"

    # Keep port-forwards alive
    wait
    exit 0
else
    echo -e "${YELLOW}⚠ Some tests failed. Review results above.${NC}"
    echo ""
    echo "Troubleshooting:"
    echo "  1. Check pod status: kubectl get pods -n ${NAMESPACE}"
    echo "  2. Check pod logs: kubectl logs -n ${NAMESPACE} -l app=frontend"
    echo "  3. Check pod logs: kubectl logs -n ${NAMESPACE} -l app=backend"
    echo "  4. Verify services: kubectl get svc -n ${NAMESPACE}"
    exit 1
fi
