#!/bin/bash

# Deployment Verification Script
# Verifies that the Todo-AI application is deployed correctly to Minikube

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Deployment Verification${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

NAMESPACE="todo-app"
FAILED_CHECKS=0

# Function to check and report
check_status() {
    if [ $1 -eq 0 ]; then
        echo -e "${GREEN}✓ $2${NC}"
    else
        echo -e "${RED}✗ $2${NC}"
        FAILED_CHECKS=$((FAILED_CHECKS + 1))
    fi
}

# Check 1: Namespace exists
echo -e "${BLUE}Check 1: Namespace${NC}"
kubectl get namespace ${NAMESPACE} &> /dev/null
check_status $? "Namespace ${NAMESPACE} exists"
echo ""

# Check 2: All pods are running
echo -e "${BLUE}Check 2: Pod Status${NC}"
kubectl get pods -n ${NAMESPACE}
echo ""

BACKEND_PODS=$(kubectl get pods -n ${NAMESPACE} -l app=backend --field-selector=status.phase=Running --no-headers 2>/dev/null | wc -l)
FRONTEND_PODS=$(kubectl get pods -n ${NAMESPACE} -l app=frontend --field-selector=status.phase=Running --no-headers 2>/dev/null | wc -l)

if [ ${BACKEND_PODS} -gt 0 ]; then
    check_status 0 "Backend pods running (${BACKEND_PODS})"
else
    check_status 1 "Backend pods running (${BACKEND_PODS})"
fi

if [ ${FRONTEND_PODS} -gt 0 ]; then
    check_status 0 "Frontend pods running (${FRONTEND_PODS})"
else
    check_status 1 "Frontend pods running (${FRONTEND_PODS})"
fi
echo ""

# Check 3: Services exist
echo -e "${BLUE}Check 3: Services${NC}"
kubectl get svc -n ${NAMESPACE}
echo ""

kubectl get svc backend-service -n ${NAMESPACE} &> /dev/null
check_status $? "Backend service exists"

kubectl get svc frontend-service -n ${NAMESPACE} &> /dev/null
check_status $? "Frontend service exists"
echo ""

# Check 4: Service endpoints
echo -e "${BLUE}Check 4: Service Endpoints${NC}"
kubectl get endpoints -n ${NAMESPACE}
echo ""

BACKEND_ENDPOINTS=$(kubectl get endpoints backend-service -n ${NAMESPACE} -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | wc -w)
FRONTEND_ENDPOINTS=$(kubectl get endpoints frontend-service -n ${NAMESPACE} -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | wc -w)

if [ ${BACKEND_ENDPOINTS} -gt 0 ]; then
    check_status 0 "Backend service has endpoints (${BACKEND_ENDPOINTS})"
else
    check_status 1 "Backend service has endpoints (${BACKEND_ENDPOINTS})"
fi

if [ ${FRONTEND_ENDPOINTS} -gt 0 ]; then
    check_status 0 "Frontend service has endpoints (${FRONTEND_ENDPOINTS})"
else
    check_status 1 "Frontend service has endpoints (${FRONTEND_ENDPOINTS})"
fi
echo ""

# Check 5: ConfigMap and Secret
echo -e "${BLUE}Check 5: Configuration${NC}"
kubectl get configmap todo-app-config -n ${NAMESPACE} &> /dev/null
check_status $? "ConfigMap exists"

kubectl get secret todo-app-secrets -n ${NAMESPACE} &> /dev/null
check_status $? "Secret exists"
echo ""

# Check 6: Service networking (DNS resolution)
echo -e "${BLUE}Check 6: Service Networking${NC}"

# Test DNS resolution from frontend pod
FRONTEND_POD=$(kubectl get pods -n ${NAMESPACE} -l app=frontend -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)

if [ ! -z "${FRONTEND_POD}" ]; then
    echo "Testing DNS resolution from frontend pod..."
    kubectl exec -n ${NAMESPACE} ${FRONTEND_POD} -- nslookup backend-service &> /dev/null
    check_status $? "Frontend can resolve backend-service DNS"

    # Test backend connectivity
    echo "Testing backend connectivity from frontend pod..."
    kubectl exec -n ${NAMESPACE} ${FRONTEND_POD} -- wget -qO- --timeout=5 http://backend-service:8006/health &> /dev/null
    check_status $? "Frontend can connect to backend service"
else
    echo -e "${YELLOW}⚠ No frontend pod found for networking test${NC}"
fi
echo ""

# Check 7: Recent events
echo -e "${BLUE}Check 7: Recent Events${NC}"
echo "Recent events (last 10):"
kubectl get events -n ${NAMESPACE} --sort-by='.lastTimestamp' | tail -10
echo ""

# Check for warning events
WARNING_COUNT=$(kubectl get events -n ${NAMESPACE} --field-selector type=Warning 2>/dev/null | grep -v "LAST SEEN" | wc -l)
if [ ${WARNING_COUNT} -eq 0 ]; then
    check_status 0 "No warning events"
else
    echo -e "${YELLOW}⚠ ${WARNING_COUNT} warning events found${NC}"
    kubectl get events -n ${NAMESPACE} --field-selector type=Warning
fi
echo ""

# Check 8: Pod logs (check for errors)
echo -e "${BLUE}Check 8: Pod Logs${NC}"

echo "Backend logs (last 10 lines):"
kubectl logs -n ${NAMESPACE} -l app=backend --tail=10 2>/dev/null || echo "No backend logs available"
echo ""

echo "Frontend logs (last 10 lines):"
kubectl logs -n ${NAMESPACE} -l app=frontend --tail=10 2>/dev/null || echo "No frontend logs available"
echo ""

# Summary
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Verification Summary${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

if [ ${FAILED_CHECKS} -eq 0 ]; then
    echo -e "${GREEN}✓ All checks passed!${NC}"
    echo ""
    echo "Deployment is healthy and ready to use."
    echo ""
    echo "Next steps:"
    echo "  1. Access the application: http://$(minikube ip):30000"
    echo "  2. Or use port-forward: kubectl port-forward -n ${NAMESPACE} svc/frontend-service 3000:3000"
    echo "  3. Test all Phase III features"
    echo ""
    exit 0
else
    echo -e "${RED}✗ ${FAILED_CHECKS} check(s) failed${NC}"
    echo ""
    echo "Troubleshooting steps:"
    echo "  1. Check pod status: kubectl get pods -n ${NAMESPACE}"
    echo "  2. Check pod logs: kubectl logs -n ${NAMESPACE} <pod-name>"
    echo "  3. Check events: kubectl get events -n ${NAMESPACE}"
    echo "  4. See docs/troubleshooting.md for more help"
    echo ""
    exit 1
fi
