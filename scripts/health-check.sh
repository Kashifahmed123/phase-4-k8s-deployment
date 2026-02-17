#!/bin/bash

# Health Check Script
# Comprehensive health monitoring for Todo-AI Kubernetes deployment

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Cluster Health Check${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

NAMESPACE="todo-app"
HEALTH_SCORE=0
MAX_SCORE=10

# Function to add points
add_points() {
    HEALTH_SCORE=$((HEALTH_SCORE + $1))
    echo -e "${GREEN}✓ $2 (+$1 points)${NC}"
}

# Function to report issues
report_issue() {
    echo -e "${RED}✗ $1${NC}"
}

# Check 1: Minikube status
echo -e "${BLUE}Check 1: Minikube Status${NC}"
if minikube status | grep -q "Running"; then
    add_points 1 "Minikube is running"
else
    report_issue "Minikube is not running"
fi
echo ""

# Check 2: Node status
echo -e "${BLUE}Check 2: Node Status${NC}"
kubectl get nodes
echo ""

NODE_STATUS=$(kubectl get nodes -o jsonpath='{.items[0].status.conditions[?(@.type=="Ready")].status}')
if [ "${NODE_STATUS}" = "True" ]; then
    add_points 1 "Node is ready"
else
    report_issue "Node is not ready"
fi
echo ""

# Check 3: Pod status
echo -e "${BLUE}Check 3: Pod Status${NC}"
kubectl get pods -n ${NAMESPACE}
echo ""

# Check if all pods are running
TOTAL_PODS=$(kubectl get pods -n ${NAMESPACE} --no-headers 2>/dev/null | wc -l)
RUNNING_PODS=$(kubectl get pods -n ${NAMESPACE} --field-selector=status.phase=Running --no-headers 2>/dev/null | wc -l)

if [ ${TOTAL_PODS} -eq ${RUNNING_PODS} ] && [ ${TOTAL_PODS} -gt 0 ]; then
    add_points 2 "All pods are running (${RUNNING_PODS}/${TOTAL_PODS})"
elif [ ${RUNNING_PODS} -gt 0 ]; then
    echo -e "${YELLOW}⚠ Some pods are not running (${RUNNING_PODS}/${TOTAL_PODS})${NC}"
    HEALTH_SCORE=$((HEALTH_SCORE + 1))
else
    report_issue "No pods are running"
fi
echo ""

# Check 4: Pod health (readiness)
echo -e "${BLUE}Check 4: Pod Readiness${NC}"

READY_PODS=$(kubectl get pods -n ${NAMESPACE} -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.conditions[?(@.type=="Ready")].status}{"\n"}{end}' | grep -c "True" || echo "0")

if [ ${READY_PODS} -eq ${TOTAL_PODS} ] && [ ${TOTAL_PODS} -gt 0 ]; then
    add_points 1 "All pods are ready (${READY_PODS}/${TOTAL_PODS})"
elif [ ${READY_PODS} -gt 0 ]; then
    echo -e "${YELLOW}⚠ Some pods are not ready (${READY_PODS}/${TOTAL_PODS})${NC}"
else
    report_issue "No pods are ready"
fi
echo ""

# Check 5: Service endpoints
echo -e "${BLUE}Check 5: Service Endpoints${NC}"
kubectl get endpoints -n ${NAMESPACE}
echo ""

BACKEND_ENDPOINTS=$(kubectl get endpoints backend-service -n ${NAMESPACE} -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | wc -w)
FRONTEND_ENDPOINTS=$(kubectl get endpoints frontend-service -n ${NAMESPACE} -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | wc -w)

if [ ${BACKEND_ENDPOINTS} -gt 0 ] && [ ${FRONTEND_ENDPOINTS} -gt 0 ]; then
    add_points 1 "All services have endpoints"
else
    report_issue "Some services have no endpoints"
fi
echo ""

# Check 6: Warning events
echo -e "${BLUE}Check 6: Cluster Events${NC}"

WARNING_COUNT=$(kubectl get events -n ${NAMESPACE} --field-selector type=Warning 2>/dev/null | grep -v "LAST SEEN" | wc -l)

if [ ${WARNING_COUNT} -eq 0 ]; then
    add_points 1 "No warning events"
else
    echo -e "${YELLOW}⚠ ${WARNING_COUNT} warning events found${NC}"
    kubectl get events -n ${NAMESPACE} --field-selector type=Warning --sort-by='.lastTimestamp' | tail -5
fi
echo ""

# Check 7: Pod restarts
echo -e "${BLUE}Check 7: Pod Restarts${NC}"

RESTART_COUNT=$(kubectl get pods -n ${NAMESPACE} -o jsonpath='{range .items[*]}{.status.containerStatuses[*].restartCount}{"\n"}{end}' 2>/dev/null | awk '{s+=$1} END {print s}')

if [ -z "${RESTART_COUNT}" ]; then
    RESTART_COUNT=0
fi

if [ ${RESTART_COUNT} -eq 0 ]; then
    add_points 1 "No pod restarts"
elif [ ${RESTART_COUNT} -lt 3 ]; then
    echo -e "${YELLOW}⚠ ${RESTART_COUNT} pod restart(s) detected${NC}"
    HEALTH_SCORE=$((HEALTH_SCORE + 1))
else
    report_issue "${RESTART_COUNT} pod restarts detected (high)"
fi
echo ""

# Check 8: Resource usage (if metrics-server is available)
echo -e "${BLUE}Check 8: Resource Usage${NC}"

if kubectl top nodes &> /dev/null; then
    echo "Node resource usage:"
    kubectl top nodes
    echo ""

    echo "Pod resource usage:"
    kubectl top pods -n ${NAMESPACE}
    echo ""

    add_points 1 "Resource metrics available"
else
    echo -e "${YELLOW}⚠ Metrics server not available${NC}"
    echo "Enable with: minikube addons enable metrics-server"
fi
echo ""

# Check 9: Backend health endpoint
echo -e "${BLUE}Check 9: Backend Health Endpoint${NC}"

BACKEND_POD=$(kubectl get pods -n ${NAMESPACE} -l app=backend -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)

if [ ! -z "${BACKEND_POD}" ]; then
    BACKEND_HEALTH=$(kubectl exec -n ${NAMESPACE} ${BACKEND_POD} -- curl -s http://localhost:8006/health 2>/dev/null || echo "")

    if echo "${BACKEND_HEALTH}" | grep -q "healthy"; then
        add_points 1 "Backend health endpoint responding"
        echo "Response: ${BACKEND_HEALTH}"
    else
        report_issue "Backend health endpoint not responding correctly"
        echo "Response: ${BACKEND_HEALTH}"
    fi
else
    report_issue "No backend pod found"
fi
echo ""

# Check 10: Frontend health endpoint
echo -e "${BLUE}Check 10: Frontend Health Endpoint${NC}"

FRONTEND_POD=$(kubectl get pods -n ${NAMESPACE} -l app=frontend -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)

if [ ! -z "${FRONTEND_POD}" ]; then
    FRONTEND_HEALTH=$(kubectl exec -n ${NAMESPACE} ${FRONTEND_POD} -- wget -qO- http://localhost:3000/api/health 2>/dev/null || echo "")

    if echo "${FRONTEND_HEALTH}" | grep -q "ok"; then
        add_points 1 "Frontend health endpoint responding"
        echo "Response: ${FRONTEND_HEALTH}"
    else
        report_issue "Frontend health endpoint not responding correctly"
        echo "Response: ${FRONTEND_HEALTH}"
    fi
else
    report_issue "No frontend pod found"
fi
echo ""

# Health Score Summary
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Health Score: ${HEALTH_SCORE}/${MAX_SCORE}${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

if [ ${HEALTH_SCORE} -eq ${MAX_SCORE} ]; then
    echo -e "${GREEN}✓ Excellent! Cluster is fully healthy${NC}"
    exit 0
elif [ ${HEALTH_SCORE} -ge 8 ]; then
    echo -e "${GREEN}✓ Good! Cluster is mostly healthy${NC}"
    echo "Minor issues detected, but cluster is operational"
    exit 0
elif [ ${HEALTH_SCORE} -ge 6 ]; then
    echo -e "${YELLOW}⚠ Fair. Cluster has some issues${NC}"
    echo "Review warnings and consider troubleshooting"
    exit 1
else
    echo -e "${RED}✗ Poor. Cluster has significant issues${NC}"
    echo "Immediate attention required"
    echo ""
    echo "Troubleshooting steps:"
    echo "  1. Check pod logs: kubectl logs -n ${NAMESPACE} <pod-name>"
    echo "  2. Describe pods: kubectl describe pods -n ${NAMESPACE}"
    echo "  3. Check events: kubectl get events -n ${NAMESPACE}"
    echo "  4. See docs/troubleshooting.md"
    exit 1
fi
