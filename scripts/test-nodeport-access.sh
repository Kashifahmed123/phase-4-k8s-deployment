#!/bin/bash

# NodePort Access Test Script
# Tests application accessibility via Minikube NodePort

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}NodePort Access Test${NC}"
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

# Get Minikube IP
echo -e "${BLUE}Step 1: Getting Minikube IP...${NC}"
MINIKUBE_IP=$(minikube ip 2>/dev/null)

if [ -z "${MINIKUBE_IP}" ]; then
    echo -e "${RED}✗ Failed to get Minikube IP${NC}"
    echo "Is Minikube running? Check with: minikube status"
    exit 1
fi

echo "Minikube IP: ${MINIKUBE_IP}"
echo ""

# Get NodePort
echo -e "${BLUE}Step 2: Getting Frontend NodePort...${NC}"
NODE_PORT=$(kubectl get svc frontend-service -n ${NAMESPACE} -o jsonpath='{.spec.ports[0].nodePort}' 2>/dev/null)

if [ -z "${NODE_PORT}" ]; then
    echo -e "${RED}✗ Failed to get NodePort${NC}"
    echo "Check service: kubectl get svc -n ${NAMESPACE}"
    exit 1
fi

echo "NodePort: ${NODE_PORT}"
echo ""

# Construct URL
BASE_URL="http://${MINIKUBE_IP}:${NODE_PORT}"
echo "Testing URL: ${BASE_URL}"
echo ""

# Test 1: Frontend health endpoint
echo -e "${BLUE}Test 1: Frontend Health Endpoint${NC}"
HEALTH_RESPONSE=$(curl -s -w "\n%{http_code}" "${BASE_URL}/api/health" 2>/dev/null || echo "000")
HTTP_CODE=$(echo "${HEALTH_RESPONSE}" | tail -n1)
RESPONSE_BODY=$(echo "${HEALTH_RESPONSE}" | head -n-1)

if [ "${HTTP_CODE}" = "200" ] && echo "${RESPONSE_BODY}" | grep -q "ok"; then
    record_test 0 "Frontend health endpoint accessible via NodePort"
    echo "Response: ${RESPONSE_BODY}"
else
    record_test 1 "Frontend health endpoint not accessible (HTTP ${HTTP_CODE})"
    echo "Response: ${RESPONSE_BODY}"
fi
echo ""

# Test 2: Frontend ready endpoint
echo -e "${BLUE}Test 2: Frontend Ready Endpoint${NC}"
READY_RESPONSE=$(curl -s -w "\n%{http_code}" "${BASE_URL}/api/ready" 2>/dev/null || echo "000")
HTTP_CODE=$(echo "${READY_RESPONSE}" | tail -n1)
RESPONSE_BODY=$(echo "${READY_RESPONSE}" | head -n-1)

if [ "${HTTP_CODE}" = "200" ] && echo "${RESPONSE_BODY}" | grep -q "ready"; then
    record_test 0 "Frontend ready endpoint accessible via NodePort"
    echo "Response: ${RESPONSE_BODY}"
else
    record_test 1 "Frontend ready endpoint not accessible (HTTP ${HTTP_CODE})"
    echo "Response: ${RESPONSE_BODY}"
fi
echo ""

# Test 3: Frontend root page
echo -e "${BLUE}Test 3: Frontend Root Page${NC}"
ROOT_RESPONSE=$(curl -s -w "\n%{http_code}" "${BASE_URL}/" 2>/dev/null || echo "000")
HTTP_CODE=$(echo "${ROOT_RESPONSE}" | tail -n1)

if [ "${HTTP_CODE}" = "200" ]; then
    record_test 0 "Frontend root page accessible via NodePort"
    echo "HTTP Status: ${HTTP_CODE}"
else
    record_test 1 "Frontend root page not accessible (HTTP ${HTTP_CODE})"
fi
echo ""

# Test 4: Backend connectivity through frontend
echo -e "${BLUE}Test 4: Backend Connectivity (via Frontend Proxy)${NC}"
BACKEND_RESPONSE=$(curl -s -w "\n%{http_code}" "${BASE_URL}/api/backend/health" 2>/dev/null || echo "000")
HTTP_CODE=$(echo "${BACKEND_RESPONSE}" | tail -n1)
RESPONSE_BODY=$(echo "${BACKEND_RESPONSE}" | head -n-1)

if [ "${HTTP_CODE}" = "200" ]; then
    record_test 0 "Backend accessible through frontend proxy"
    echo "Response: ${RESPONSE_BODY}"
else
    record_test 1 "Backend not accessible through frontend proxy (HTTP ${HTTP_CODE})"
    echo "Response: ${RESPONSE_BODY}"
fi
echo ""

# Test 5: Static assets
echo -e "${BLUE}Test 5: Static Assets${NC}"
FAVICON_RESPONSE=$(curl -s -w "\n%{http_code}" "${BASE_URL}/favicon.ico" 2>/dev/null || echo "000")
HTTP_CODE=$(echo "${FAVICON_RESPONSE}" | tail -n1)

if [ "${HTTP_CODE}" = "200" ] || [ "${HTTP_CODE}" = "304" ]; then
    record_test 0 "Static assets accessible via NodePort"
    echo "HTTP Status: ${HTTP_CODE}"
else
    record_test 1 "Static assets not accessible (HTTP ${HTTP_CODE})"
fi
echo ""

# Test 6: Response time
echo -e "${BLUE}Test 6: Response Time${NC}"
RESPONSE_TIME=$(curl -s -o /dev/null -w "%{time_total}" "${BASE_URL}/api/health" 2>/dev/null || echo "999")

if (( $(echo "${RESPONSE_TIME} < 2.0" | bc -l) )); then
    record_test 0 "Response time acceptable (${RESPONSE_TIME}s)"
else
    record_test 1 "Response time too slow (${RESPONSE_TIME}s)"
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
    echo -e "${GREEN}✓ All NodePort access tests passed!${NC}"
    echo ""
    echo "Application is accessible at: ${BASE_URL}"
    echo ""
    echo "You can now:"
    echo "  1. Open ${BASE_URL} in your browser"
    echo "  2. Test authentication and task management"
    echo "  3. Try the AI chatbot features"
    exit 0
else
    echo -e "${YELLOW}⚠ Some tests failed. Review results above.${NC}"
    echo ""
    echo "Troubleshooting:"
    echo "  1. Check pod status: kubectl get pods -n ${NAMESPACE}"
    echo "  2. Check service: kubectl get svc -n ${NAMESPACE}"
    echo "  3. Check pod logs: kubectl logs -n ${NAMESPACE} -l app=frontend"
    echo "  4. Verify Minikube: minikube status"
    exit 1
fi
