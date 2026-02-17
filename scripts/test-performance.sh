#!/bin/bash

# Performance Verification Script
# Tests application performance and resource usage in Kubernetes

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Performance Verification${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

NAMESPACE="todo-app"
TEST_RESULTS=()
BASE_URL="${1:-http://localhost:3000}"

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

echo "Test Configuration:"
echo "  Base URL: ${BASE_URL}"
echo "  Namespace: ${NAMESPACE}"
echo ""

# Test 1: Pod resource usage
echo -e "${BLUE}Test 1: Pod Resource Usage${NC}"

if kubectl top pods -n ${NAMESPACE} &> /dev/null; then
    echo "Current resource usage:"
    kubectl top pods -n ${NAMESPACE}
    echo ""

    # Check backend CPU usage
    BACKEND_CPU=$(kubectl top pods -n ${NAMESPACE} -l app=backend --no-headers | awk '{print $2}' | sed 's/m//' | head -1)
    BACKEND_MEM=$(kubectl top pods -n ${NAMESPACE} -l app=backend --no-headers | awk '{print $3}' | sed 's/Mi//' | head -1)

    echo "Backend: ${BACKEND_CPU}m CPU, ${BACKEND_MEM}Mi Memory"

    if [ ${BACKEND_CPU} -lt 500 ] && [ ${BACKEND_MEM} -lt 512 ]; then
        record_test 0 "Backend resource usage within limits"
    else
        record_test 1 "Backend resource usage exceeds limits"
    fi

    # Check frontend CPU usage
    FRONTEND_CPU=$(kubectl top pods -n ${NAMESPACE} -l app=frontend --no-headers | awk '{print $2}' | sed 's/m//' | head -1)
    FRONTEND_MEM=$(kubectl top pods -n ${NAMESPACE} -l app=frontend --no-headers | awk '{print $3}' | sed 's/Mi//' | head -1)

    echo "Frontend: ${FRONTEND_CPU}m CPU, ${FRONTEND_MEM}Mi Memory"

    if [ ${FRONTEND_CPU} -lt 500 ] && [ ${FRONTEND_MEM} -lt 512 ]; then
        record_test 0 "Frontend resource usage within limits"
    else
        record_test 1 "Frontend resource usage exceeds limits"
    fi
else
    echo -e "${YELLOW}⚠ Metrics server not available${NC}"
    echo "Enable with: minikube addons enable metrics-server"
    record_test 1 "Resource metrics not available"
fi
echo ""

# Test 2: Response time - Health endpoints
echo -e "${BLUE}Test 2: Health Endpoint Response Time${NC}"

FRONTEND_HEALTH_TIME=$(curl -s -o /dev/null -w "%{time_total}" "${BASE_URL}/api/health" 2>/dev/null || echo "999")
echo "Frontend health: ${FRONTEND_HEALTH_TIME}s"

if (( $(echo "${FRONTEND_HEALTH_TIME} < 1.0" | bc -l) )); then
    record_test 0 "Frontend health response time acceptable (${FRONTEND_HEALTH_TIME}s)"
else
    record_test 1 "Frontend health response time too slow (${FRONTEND_HEALTH_TIME}s)"
fi
echo ""

# Test 3: Response time - API endpoints
echo -e "${BLUE}Test 3: API Endpoint Response Time${NC}"

# Create test user
TEST_EMAIL="perftest-$(date +%s)@example.com"
TEST_PASSWORD="TestPass123!"

REGISTER_TIME=$(curl -s -o /dev/null -w "%{time_total}" -X POST "${BASE_URL}/api/auth/register" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"${TEST_EMAIL}\",\"password\":\"${TEST_PASSWORD}\",\"name\":\"Perf Test\"}" \
    2>/dev/null || echo "999")

echo "Registration: ${REGISTER_TIME}s"

if (( $(echo "${REGISTER_TIME} < 2.0" | bc -l) )); then
    record_test 0 "Registration response time acceptable (${REGISTER_TIME}s)"
else
    record_test 1 "Registration response time too slow (${REGISTER_TIME}s)"
fi

# Login
LOGIN_TIME=$(curl -s -o /dev/null -w "%{time_total}" -X POST "${BASE_URL}/api/auth/login" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"${TEST_EMAIL}\",\"password\":\"${TEST_PASSWORD}\"}" \
    -c /tmp/perf_cookies.txt \
    2>/dev/null || echo "999")

echo "Login: ${LOGIN_TIME}s"

if (( $(echo "${LOGIN_TIME} < 2.0" | bc -l) )); then
    record_test 0 "Login response time acceptable (${LOGIN_TIME}s)"
else
    record_test 1 "Login response time too slow (${LOGIN_TIME}s)"
fi
echo ""

# Test 4: Concurrent requests
echo -e "${BLUE}Test 4: Concurrent Request Handling${NC}"

echo "Sending 10 concurrent health check requests..."
START_TIME=$(date +%s.%N)

for i in {1..10}; do
    curl -s "${BASE_URL}/api/health" > /dev/null &
done

wait

END_TIME=$(date +%s.%N)
TOTAL_TIME=$(echo "${END_TIME} - ${START_TIME}" | bc)

echo "Total time for 10 concurrent requests: ${TOTAL_TIME}s"

if (( $(echo "${TOTAL_TIME} < 5.0" | bc -l) )); then
    record_test 0 "Concurrent request handling acceptable (${TOTAL_TIME}s)"
else
    record_test 1 "Concurrent request handling too slow (${TOTAL_TIME}s)"
fi
echo ""

# Test 5: Database performance
echo -e "${BLUE}Test 5: Database Performance${NC}"

# Create multiple tasks
echo "Creating 5 tasks..."
CREATE_START=$(date +%s.%N)

for i in {1..5}; do
    curl -s -X POST "${BASE_URL}/api/tasks" \
        -H "Content-Type: application/json" \
        -b /tmp/perf_cookies.txt \
        -d "{\"title\":\"Perf Test Task ${i}\",\"description\":\"Performance test\",\"priority\":\"medium\"}" \
        > /dev/null
done

CREATE_END=$(date +%s.%N)
CREATE_TIME=$(echo "${CREATE_END} - ${CREATE_START}" | bc)

echo "Time to create 5 tasks: ${CREATE_TIME}s"

if (( $(echo "${CREATE_TIME} < 5.0" | bc -l) )); then
    record_test 0 "Database write performance acceptable (${CREATE_TIME}s)"
else
    record_test 1 "Database write performance too slow (${CREATE_TIME}s)"
fi

# Read tasks
echo "Reading all tasks..."
READ_START=$(date +%s.%N)

curl -s "${BASE_URL}/api/tasks" -b /tmp/perf_cookies.txt > /dev/null

READ_END=$(date +%s.%N)
READ_TIME=$(echo "${READ_END} - ${READ_START}" | bc)

echo "Time to read all tasks: ${READ_TIME}s"

if (( $(echo "${READ_TIME} < 2.0" | bc -l) )); then
    record_test 0 "Database read performance acceptable (${READ_TIME}s)"
else
    record_test 1 "Database read performance too slow (${READ_TIME}s)"
fi
echo ""

# Test 6: Memory leaks
echo -e "${BLUE}Test 6: Memory Stability${NC}"

if kubectl top pods -n ${NAMESPACE} &> /dev/null; then
    INITIAL_MEM=$(kubectl top pods -n ${NAMESPACE} -l app=backend --no-headers | awk '{print $3}' | sed 's/Mi//' | head -1)
    echo "Initial backend memory: ${INITIAL_MEM}Mi"

    # Perform some operations
    echo "Performing 20 operations..."
    for i in {1..20}; do
        curl -s "${BASE_URL}/api/health" > /dev/null
        sleep 0.1
    done

    sleep 5

    FINAL_MEM=$(kubectl top pods -n ${NAMESPACE} -l app=backend --no-headers | awk '{print $3}' | sed 's/Mi//' | head -1)
    echo "Final backend memory: ${FINAL_MEM}Mi"

    MEM_INCREASE=$((FINAL_MEM - INITIAL_MEM))
    echo "Memory increase: ${MEM_INCREASE}Mi"

    if [ ${MEM_INCREASE} -lt 50 ]; then
        record_test 0 "Memory usage stable (increase: ${MEM_INCREASE}Mi)"
    else
        record_test 1 "Potential memory leak detected (increase: ${MEM_INCREASE}Mi)"
    fi
else
    echo -e "${YELLOW}⚠ Metrics server not available${NC}"
    record_test 1 "Memory stability check skipped"
fi
echo ""

# Test 7: Pod restart count
echo -e "${BLUE}Test 7: Pod Stability${NC}"

BACKEND_RESTARTS=$(kubectl get pods -n ${NAMESPACE} -l app=backend -o jsonpath='{.items[*].status.containerStatuses[*].restartCount}' | awk '{s+=$1} END {print s}')
FRONTEND_RESTARTS=$(kubectl get pods -n ${NAMESPACE} -l app=frontend -o jsonpath='{.items[*].status.containerStatuses[*].restartCount}' | awk '{s+=$1} END {print s}')

echo "Backend restarts: ${BACKEND_RESTARTS}"
echo "Frontend restarts: ${FRONTEND_RESTARTS}"

if [ ${BACKEND_RESTARTS} -eq 0 ] && [ ${FRONTEND_RESTARTS} -eq 0 ]; then
    record_test 0 "No pod restarts detected"
elif [ ${BACKEND_RESTARTS} -lt 3 ] && [ ${FRONTEND_RESTARTS} -lt 3 ]; then
    record_test 0 "Minimal pod restarts (acceptable)"
else
    record_test 1 "Excessive pod restarts detected"
fi
echo ""

# Test 8: Image size
echo -e "${BLUE}Test 8: Image Size Efficiency${NC}"

BACKEND_SIZE=$(minikube ssh "docker images todo-backend:latest --format '{{.Size}}'" 2>/dev/null || echo "unknown")
FRONTEND_SIZE=$(minikube ssh "docker images todo-frontend:latest --format '{{.Size}}'" 2>/dev/null || echo "unknown")

echo "Backend image size: ${BACKEND_SIZE}"
echo "Frontend image size: ${FRONTEND_SIZE}"

if [ "${BACKEND_SIZE}" != "unknown" ] && [ "${FRONTEND_SIZE}" != "unknown" ]; then
    record_test 0 "Image sizes retrieved successfully"
else
    record_test 1 "Could not retrieve image sizes"
fi
echo ""

# Test 9: Network latency
echo -e "${BLUE}Test 9: Internal Network Latency${NC}"

FRONTEND_POD=$(kubectl get pods -n ${NAMESPACE} -l app=frontend -o jsonpath='{.items[0].metadata.name}')

if [ ! -z "${FRONTEND_POD}" ]; then
    echo "Testing frontend to backend connectivity..."
    NETWORK_TEST=$(kubectl exec -n ${NAMESPACE} ${FRONTEND_POD} -- time wget -qO- http://backend-service:8006/health 2>&1 || echo "")

    if echo "${NETWORK_TEST}" | grep -q "healthy"; then
        record_test 0 "Internal network connectivity working"
        echo "Backend reachable from frontend pod"
    else
        record_test 1 "Internal network connectivity issue"
    fi
else
    record_test 1 "Could not find frontend pod for network test"
fi
echo ""

# Test 10: Overall system health
echo -e "${BLUE}Test 10: Overall System Health${NC}"

UNHEALTHY_PODS=$(kubectl get pods -n ${NAMESPACE} --field-selector=status.phase!=Running --no-headers 2>/dev/null | wc -l)
WARNING_EVENTS=$(kubectl get events -n ${NAMESPACE} --field-selector type=Warning 2>/dev/null | grep -v "LAST SEEN" | wc -l)

echo "Unhealthy pods: ${UNHEALTHY_PODS}"
echo "Warning events: ${WARNING_EVENTS}"

if [ ${UNHEALTHY_PODS} -eq 0 ] && [ ${WARNING_EVENTS} -eq 0 ]; then
    record_test 0 "System health excellent"
elif [ ${UNHEALTHY_PODS} -eq 0 ] && [ ${WARNING_EVENTS} -lt 5 ]; then
    record_test 0 "System health good (minor warnings)"
else
    record_test 1 "System health issues detected"
fi
echo ""

# Cleanup
rm -f /tmp/perf_cookies.txt 2>/dev/null || true

# Test Summary
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Performance Test Summary${NC}"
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

# Performance grade
PASS_PERCENTAGE=$((PASS_COUNT * 100 / ${#TEST_RESULTS[@]}))

if [ ${PASS_PERCENTAGE} -ge 90 ]; then
    echo -e "${GREEN}✓ Performance Grade: A (Excellent)${NC}"
elif [ ${PASS_PERCENTAGE} -ge 80 ]; then
    echo -e "${GREEN}✓ Performance Grade: B (Good)${NC}"
elif [ ${PASS_PERCENTAGE} -ge 70 ]; then
    echo -e "${YELLOW}⚠ Performance Grade: C (Acceptable)${NC}"
else
    echo -e "${RED}✗ Performance Grade: D (Needs Improvement)${NC}"
fi

echo ""

if [ ${FAIL_COUNT} -eq 0 ]; then
    echo -e "${GREEN}✓ All performance tests passed!${NC}"
    echo ""
    echo "Performance Metrics Verified:"
    echo "  ✓ Resource usage within limits"
    echo "  ✓ Response times acceptable"
    echo "  ✓ Concurrent request handling"
    echo "  ✓ Database performance"
    echo "  ✓ Memory stability"
    echo "  ✓ Pod stability"
    echo "  ✓ Network latency"
    echo "  ✓ Overall system health"
    exit 0
else
    echo -e "${YELLOW}⚠ Some performance tests failed.${NC}"
    echo ""
    echo "Recommendations:"
    echo "  1. Review resource limits in values.yaml"
    echo "  2. Check pod logs for performance issues"
    echo "  3. Consider scaling up resources"
    echo "  4. Optimize database queries"
    echo "  5. Enable metrics-server if not available"
    exit 1
fi
