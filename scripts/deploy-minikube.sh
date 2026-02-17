#!/bin/bash

# Minikube Deployment Script for Todo-AI Application
# Deploys the application to local Minikube cluster using Helm

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Todo-AI Minikube Deployment${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Configuration
NAMESPACE="todo-app"
RELEASE_NAME="todo-app"
CHART_PATH="./k8s/helm/todo-app"
BACKEND_IMAGE="todo-backend:latest"
FRONTEND_IMAGE="todo-frontend:latest"

# Secrets (should be provided via environment variables or command line)
DATABASE_URL="${DATABASE_URL:-sqlite+aiosqlite:///./test.db}"
AUTH_SECRET="${AUTH_SECRET:-dev-secret-key-32-characters-long}"

# Step 1: Check prerequisites
echo -e "${BLUE}Step 1: Checking prerequisites...${NC}"

# Check if Minikube is installed
if ! command -v minikube &> /dev/null; then
    echo -e "${RED}Error: Minikube is not installed${NC}"
    echo "Please install Minikube: https://minikube.sigs.k8s.io/docs/start/"
    exit 1
fi

# Check if kubectl is installed
if ! command -v kubectl &> /dev/null; then
    echo -e "${RED}Error: kubectl is not installed${NC}"
    echo "Please install kubectl: https://kubernetes.io/docs/tasks/tools/"
    exit 1
fi

# Check if Helm is installed
if ! command -v helm &> /dev/null; then
    echo -e "${RED}Error: Helm is not installed${NC}"
    echo "Please install Helm: https://helm.sh/docs/intro/install/"
    exit 1
fi

echo -e "${GREEN}✓ All prerequisites installed${NC}"
echo ""

# Step 2: Check Minikube status
echo -e "${BLUE}Step 2: Checking Minikube status...${NC}"

if ! minikube status &> /dev/null; then
    echo -e "${YELLOW}Minikube is not running. Starting Minikube...${NC}"
    minikube start --driver=docker --cpus=2 --memory=4096 --kubernetes-version=v1.28.0

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Minikube started successfully${NC}"
    else
        echo -e "${RED}✗ Failed to start Minikube${NC}"
        exit 1
    fi
else
    echo -e "${GREEN}✓ Minikube is running${NC}"
fi

echo ""

# Step 3: Check if images exist locally
echo -e "${BLUE}Step 3: Checking Docker images...${NC}"

if ! docker images ${BACKEND_IMAGE} | grep -q todo-backend; then
    echo -e "${RED}Error: Backend image not found: ${BACKEND_IMAGE}${NC}"
    echo "Please build the image first: ./scripts/build-images.sh"
    exit 1
fi

if ! docker images ${FRONTEND_IMAGE} | grep -q todo-frontend; then
    echo -e "${RED}Error: Frontend image not found: ${FRONTEND_IMAGE}${NC}"
    echo "Please build the image first: ./scripts/build-images.sh"
    exit 1
fi

echo -e "${GREEN}✓ Docker images found${NC}"
echo ""

# Step 4: Load images into Minikube
echo -e "${BLUE}Step 4: Loading images into Minikube...${NC}"

echo "Loading backend image..."
minikube image load ${BACKEND_IMAGE}

echo "Loading frontend image..."
minikube image load ${FRONTEND_IMAGE}

# Verify images are loaded
if minikube image ls | grep -q todo-backend && minikube image ls | grep -q todo-frontend; then
    echo -e "${GREEN}✓ Images loaded into Minikube${NC}"
else
    echo -e "${RED}✗ Failed to load images into Minikube${NC}"
    exit 1
fi

echo ""

# Step 5: Create namespace (if not exists)
echo -e "${BLUE}Step 5: Creating namespace...${NC}"

if kubectl get namespace ${NAMESPACE} &> /dev/null; then
    echo -e "${YELLOW}Namespace ${NAMESPACE} already exists${NC}"
else
    kubectl create namespace ${NAMESPACE}
    echo -e "${GREEN}✓ Namespace ${NAMESPACE} created${NC}"
fi

echo ""

# Step 6: Install/Upgrade Helm release
echo -e "${BLUE}Step 6: Deploying application with Helm...${NC}"

# Check if release already exists
if helm list -n ${NAMESPACE} | grep -q ${RELEASE_NAME}; then
    echo -e "${YELLOW}Release ${RELEASE_NAME} already exists. Upgrading...${NC}"

    helm upgrade ${RELEASE_NAME} ${CHART_PATH} \
        --namespace ${NAMESPACE} \
        --set secrets.databaseUrl="${DATABASE_URL}" \
        --set secrets.authSecret="${AUTH_SECRET}" \
        --reuse-values

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Helm release upgraded successfully${NC}"
    else
        echo -e "${RED}✗ Helm upgrade failed${NC}"
        exit 1
    fi
else
    echo "Installing new release..."

    helm install ${RELEASE_NAME} ${CHART_PATH} \
        --namespace ${NAMESPACE} \
        --set secrets.databaseUrl="${DATABASE_URL}" \
        --set secrets.authSecret="${AUTH_SECRET}"

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Helm release installed successfully${NC}"
    else
        echo -e "${RED}✗ Helm install failed${NC}"
        exit 1
    fi
fi

echo ""

# Step 7: Wait for pods to be ready
echo -e "${BLUE}Step 7: Waiting for pods to be ready...${NC}"

echo "Waiting for backend pods..."
kubectl wait --for=condition=ready pod -l app=backend -n ${NAMESPACE} --timeout=120s

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Backend pods are ready${NC}"
else
    echo -e "${RED}✗ Backend pods failed to become ready${NC}"
    echo "Check pod status: kubectl get pods -n ${NAMESPACE}"
    echo "Check pod logs: kubectl logs -n ${NAMESPACE} -l app=backend"
    exit 1
fi

echo "Waiting for frontend pods..."
kubectl wait --for=condition=ready pod -l app=frontend -n ${NAMESPACE} --timeout=120s

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Frontend pods are ready${NC}"
else
    echo -e "${RED}✗ Frontend pods failed to become ready${NC}"
    echo "Check pod status: kubectl get pods -n ${NAMESPACE}"
    echo "Check pod logs: kubectl logs -n ${NAMESPACE} -l app=frontend"
    exit 1
fi

echo ""

# Step 8: Verify deployment
echo -e "${BLUE}Step 8: Verifying deployment...${NC}"

# Check all resources
kubectl get all -n ${NAMESPACE}

echo ""

# Check services
echo "Services:"
kubectl get svc -n ${NAMESPACE}

echo ""

# Check configmap and secret
echo "ConfigMap and Secret:"
kubectl get configmap,secret -n ${NAMESPACE}

echo ""

# Step 9: Display access information
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Deployment Complete!${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

MINIKUBE_IP=$(minikube ip)
NODE_PORT=30000

echo "Application deployed successfully!"
echo ""
echo "Access the application:"
echo "  Option 1 (NodePort): http://${MINIKUBE_IP}:${NODE_PORT}"
echo "  Option 2 (Port-forward): kubectl port-forward -n ${NAMESPACE} svc/frontend-service 3000:3000"
echo "                          Then open: http://localhost:3000"
echo ""
echo "Check pod status:"
echo "  kubectl get pods -n ${NAMESPACE}"
echo ""
echo "View logs:"
echo "  Backend:  kubectl logs -n ${NAMESPACE} -l app=backend -f"
echo "  Frontend: kubectl logs -n ${NAMESPACE} -l app=frontend -f"
echo ""
echo "Health checks:"
echo "  Backend:  kubectl port-forward -n ${NAMESPACE} svc/backend-service 8006:8006 &"
echo "            curl http://localhost:8006/health"
echo "  Frontend: kubectl port-forward -n ${NAMESPACE} svc/frontend-service 3000:3000 &"
echo "            curl http://localhost:3000/api/health"
echo ""
echo -e "${GREEN}✓ Deployment successful!${NC}"
echo ""
