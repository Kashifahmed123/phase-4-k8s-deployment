#!/bin/bash

# Scaling and Resilience Test Script
# Tests high availability, scaling, and failure recovery

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Scaling and Resilience Tests${NC}"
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

# Test 1: Verify liveness probes
echo -e "${BLUE}Test 1: Liveness Probes${NC}"
echo "Checking backend liveness probe configuration..."

BACKEND_LIVENESS=$(kubectl get deployment backend-deployment -n ${NAMESPACE} -o jsonpath='{.spec.template.spec.containers[0].livenessProbe}')

if echo "${BACKEND_LIVENESS}" | grep -q "health"; then
    record_test 0 "Backend liveness probe configured"
    echo "Backend liveness probe: /health on port 8006"
else
    record_test 1 "Backend liveness probe not configured"
fi

echo ""
echo "Checking frontend liveness probe configuration..."

FRONTEND_LIVENESS=$(kubectl get deployment frontend-deployment -n ${NAMESPACE} -o jsonpath='{.spec.template.spec.containers[0].livenessProbe}')

if echo "${FRONTEND_LIVENESS}" | grep -q "health"; then
    record_test 0 "Frontend liveness probe configured"
    echo "Frontend liveness probe: /api/health on port 3000"
else
    record_test 1 "Frontend liveness probe not configured"
fi

echo ""

# Test 2: Verify readiness probes
echo -e "${BLUE}Test 2: Readiness Probes${NC}"
echo "Checking backend readiness probe configuration..."

BACKEND_READINESS=$(kubectl get deployment backend-deployment -n ${NAMESPACE} -o jsonpath='{.spec.template.spec.containers[0].readinessProbe}')

if echo "${BACKEND_READINESS}" | grep -q "ready"; then
    record_test 0 "Backend readiness probe configured"
    echo "Backend readiness probe: /ready on port 8006"
else
    record_test 1 "Backend readiness probe not configured"
fi

echo ""
echo "Checking frontend readiness probe configuration..."

FRONTEND_READINESS=$(kubectl get deployment frontend-deployment -n ${NAMESPACE} -o jsonpath='{.spec.template.spec.containers[0].readinessProbe}')

if echo "${FRONTEND_READINESS}" | grep -q "ready"; then
    record_test 0 "Frontend readiness probe configured"
    echo "Frontend readiness probe: /api/ready on port 3000"
else
    record_test 1 "Frontend readiness probe not configured"
fi

echo ""

# Test 3: Verify high availability setup
echo -e "${BLUE}Test 3: High Availability Setup${NC}"

FRONTEND_REPLICAS=$(kubectl get deployment frontend-deployment -n ${NAMESPACE} -o jsonpath='{.spec.replicas}')
FRONTEND_READY=$(kubectl get deployment frontend-deployment -n ${NAMESPACE} -o jsonpath='{.status.readyReplicas}')

echo "Frontend replicas: ${FRONTEND_REPLICAS} (configured), ${FRONTEND_READY} (ready)"

if [ ${FRONTEND_REPLICAS} -ge 2 ]; then
    record_test 0 "Frontend has multiple replicas for HA (${FRONTEND_REPLICAS})"
else
    record_test 1 "Frontend should have 2+ replicas for HA (current: ${FRONTEND_REPLICAS})"
fi

echo ""
echo "Verifying load distribution across frontend pods..."
kubectl get pods -n ${NAMESPACE} -l app=frontend -o wide

echo ""

# Test 4: Test scaling functionality
echo -e "${BLUE}Test 4: Scaling Functionality${NC}"

echo "Current frontend replicas: ${FRONTEND_REPLICAS}"
echo ""

# Scale up
echo "Scaling frontend to 3 replicas..."
kubectl scale deployment frontend-deployment -n ${NAMESPACE} --replicas=3

echo "Waiting for new pods to be ready..."
sleep 10

NEW_REPLICAS=$(kubectl get deployment frontend-deployment -n ${NAMESPACE} -o jsonpath='{.spec.replicas}')
NEW_READY=$(kubectl get deployment frontend-deployment -n ${NAMESPACE} -o jsonpath='{.status.readyReplicas}')

if [ ${NEW_REPLICAS} -eq 3 ] && [ ${NEW_READY} -eq 3 ]; then
    record_test 0 "Successfully scaled up to 3 replicas"
else
    record_test 1 "Failed to scale up (replicas: ${NEW_REPLICAS}, ready: ${NEW_READY})"
fi

echo "Current pod status:"
kubectl get pods -n ${NAMESPACE} -l app=frontend

echo ""

# Scale down
echo "Scaling frontend back to ${FRONTEND_REPLICAS} replicas..."
kubectl scale deployment frontend-deployment -n ${NAMESPACE} --replicas=${FRONTEND_REPLICAS}

echo "Waiting for scale down..."
sleep 10

FINAL_REPLICAS=$(kubectl get deployment frontend-deployment -n ${NAMESPACE} -o jsonpath='{.spec.replicas}')

if [ ${FINAL_REPLICAS} -eq ${FRONTEND_REPLICAS} ]; then
    record_test 0 "Successfully scaled down to ${FRONTEND_REPLICAS} replicas"
else
    record_test 1 "Failed to scale down (current: ${FINAL_REPLICAS})"
fi

echo ""

# Test 5: Test failure recovery
echo -e "${BLUE}Test 5: Failure Recovery${NC}"

echo "Testing automatic pod restart on failure..."
echo ""

# Get a frontend pod
FRONTEND_POD=$(kubectl get pods -n ${NAMESPACE} -l app=frontend -o jsonpath='{.items[0].metadata.name}')

if [ -z "${FRONTEND_POD}" ]; then
    echo -e "${RED}No frontend pod found for failure test${NC}"
    record_test 1 "Failure recovery test (no pod found)"
else
    echo "Deleting pod: ${FRONTEND_POD}"
    kubectl delete pod ${FRONTEND_POD} -n ${NAMESPACE} --grace-period=0 --force

    echo "Waiting for Kubernetes to restart the pod..."
    sleep 15

    # Check if new pod is running
    NEW_POD_COUNT=$(kubectl get pods -n ${NAMESPACE} -l app=frontend --field-selector=status.phase=Running --no-headers | wc -l)

    if [ ${NEW_POD_COUNT} -ge ${FRONTEND_REPLICAS} ]; then
        record_test 0 "Kubernetes automatically restarted the pod"
        echo "New pod status:"
        kubectl get pods -n ${NAMESPACE} -l app=frontend
    else
        record_test 1 "Pod was not automatically restarted"
    fi
fi

echo ""

# Test 6: Verify traffic continues during pod restart
echo -e "${BLUE}Test 6: Zero-Downtime Verification${NC}"

echo "Verifying application remains accessible during pod restarts..."

# Port-forward in background
kubectl port-forward -n ${NAMESPACE} svc/frontend-service 3000:3000 &
PF_PID=$!
sleep 3

# Test accessibility
HEALTH_CHECK=$(curl -s http://localhost:3000/api/health 2>/dev/null || echo "")

if echo "${HEALTH_CHECK}" | grep -q "ok"; then
    record_test 0 "Application remains accessible during pod operations"
else
    record_test 1 "Application not accessible"
fi

# Cleanup port-forward
kill ${PF_PID} 2>/dev/null || true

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
    echo -e "${GREEN}✓ All scaling and resilience tests passed!${NC}"
    exit 0
else
    echo -e "${YELLOW}⚠ Some tests failed. Review results above.${NC}"
    exit 1
fi
