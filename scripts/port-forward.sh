#!/bin/bash

# Port-Forward Script
# Provides easy access to services running in Kubernetes

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Kubernetes Port-Forward Setup${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

NAMESPACE="todo-app"

# Function to check if port is in use
check_port() {
    local port=$1
    if lsof -Pi :${port} -sTCP:LISTEN -t >/dev/null 2>&1 ; then
        return 0
    else
        return 1
    fi
}

# Function to start port-forward
start_port_forward() {
    local service=$1
    local local_port=$2
    local remote_port=$3
    local name=$4

    echo -e "${BLUE}Starting port-forward for ${name}...${NC}"

    if check_port ${local_port}; then
        echo -e "${YELLOW}⚠ Port ${local_port} is already in use${NC}"
        echo "Please stop the process using this port or choose a different port"
        return 1
    fi

    kubectl port-forward -n ${NAMESPACE} svc/${service} ${local_port}:${remote_port} &
    PF_PID=$!

    sleep 2

    if ps -p ${PF_PID} > /dev/null; then
        echo -e "${GREEN}✓ ${name} port-forward started (PID: ${PF_PID})${NC}"
        echo "  Access at: http://localhost:${local_port}"
        return 0
    else
        echo -e "${RED}✗ Failed to start ${name} port-forward${NC}"
        return 1
    fi
}

# Parse command line arguments
MODE="${1:-all}"

case ${MODE} in
    frontend)
        echo "Starting frontend port-forward only..."
        start_port_forward "frontend-service" 3000 3000 "Frontend"
        ;;

    backend)
        echo "Starting backend port-forward only..."
        start_port_forward "backend-service" 8006 8006 "Backend"
        ;;

    all)
        echo "Starting all port-forwards..."
        echo ""

        # Start backend
        start_port_forward "backend-service" 8006 8006 "Backend"
        BACKEND_PID=$PF_PID
        echo ""

        # Start frontend
        start_port_forward "frontend-service" 3000 3000 "Frontend"
        FRONTEND_PID=$PF_PID
        echo ""

        echo -e "${BLUE}========================================${NC}"
        echo -e "${BLUE}Port-Forward Active${NC}"
        echo -e "${BLUE}========================================${NC}"
        echo ""
        echo "Services are now accessible:"
        echo "  Frontend: http://localhost:3000"
        echo "  Backend:  http://localhost:8006"
        echo ""
        echo "Health checks:"
        echo "  Frontend: curl http://localhost:3000/api/health"
        echo "  Backend:  curl http://localhost:8006/health"
        echo ""
        echo -e "${YELLOW}Press Ctrl+C to stop all port-forwards${NC}"
        echo ""

        # Wait for interrupt
        trap "echo ''; echo 'Stopping port-forwards...'; kill ${BACKEND_PID} ${FRONTEND_PID} 2>/dev/null; echo 'Done'; exit 0" INT TERM

        wait
        ;;

    stop)
        echo "Stopping all port-forwards..."
        pkill -f "kubectl port-forward.*${NAMESPACE}" || echo "No port-forwards found"
        echo -e "${GREEN}✓ All port-forwards stopped${NC}"
        ;;

    status)
        echo "Checking port-forward status..."
        echo ""

        if pgrep -f "kubectl port-forward.*${NAMESPACE}" > /dev/null; then
            echo -e "${GREEN}Active port-forwards:${NC}"
            ps aux | grep "kubectl port-forward.*${NAMESPACE}" | grep -v grep
        else
            echo -e "${YELLOW}No active port-forwards found${NC}"
        fi
        ;;

    *)
        echo "Usage: $0 [frontend|backend|all|stop|status]"
        echo ""
        echo "Options:"
        echo "  frontend  - Port-forward frontend only (port 3000)"
        echo "  backend   - Port-forward backend only (port 8006)"
        echo "  all       - Port-forward all services (default)"
        echo "  stop      - Stop all port-forwards"
        echo "  status    - Check port-forward status"
        echo ""
        echo "Examples:"
        echo "  $0              # Start all port-forwards"
        echo "  $0 frontend     # Start frontend only"
        echo "  $0 stop         # Stop all port-forwards"
        exit 1
        ;;
esac
