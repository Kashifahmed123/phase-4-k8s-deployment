# Data Model: Kubernetes Resources for Phase IV

**Feature**: Local Kubernetes Deployment & Orchestration
**Date**: 2026-02-16
**Status**: Complete

## Overview

This document defines the Kubernetes resource models for deploying the Todo-AI application to a local Minikube cluster. Unlike traditional data models that describe database entities, this model describes the infrastructure resources (containers, pods, services, deployments) that orchestrate the application.

## Resource Hierarchy

```
Namespace (todo-app)
├── ConfigMap (todo-app-config)
├── Secret (todo-app-secrets)
├── Backend Stack
│   ├── Deployment (backend-deployment)
│   │   └── Pod Template
│   │       └── Container (backend)
│   └── Service (backend-service)
└── Frontend Stack
    ├── Deployment (frontend-deployment)
    │   └── Pod Template
    │       └── Container (frontend)
    └── Service (frontend-service)
```

## Core Resources

### 1. Namespace

**Purpose**: Logical isolation for all Todo-AI resources

**Attributes**:
- `name`: "todo-app"
- `labels`: app=todo-app, phase=4

**Relationships**: Contains all other resources

**Lifecycle**: Created first, deleted last

---

### 2. Docker Image

**Purpose**: Containerized application artifact

**Backend Image Specification**:
- **Base Image**: python:3.13-slim
- **Build Stage**: Install uv, build dependencies
- **Runtime Stage**: Copy application code, set non-root user
- **Entry Point**: `uvicorn src.main:app --host 0.0.0.0 --port 8006`
- **Exposed Ports**: 8006
- **Health Check**: GET /health
- **Size Target**: < 300MB

**Frontend Image Specification**:
- **Base Image**: node:20-alpine
- **Build Stage**: npm install, next build
- **Runtime Stage**: Copy .next/ standalone output
- **Entry Point**: `node server.js`
- **Exposed Ports**: 3000
- **Health Check**: GET /api/health
- **Size Target**: < 500MB

**Image Layers** (Backend):
1. Base OS (python:3.13-slim)
2. System dependencies
3. Python packages (via uv)
4. Application code
5. Non-root user setup

**Image Layers** (Frontend):
1. Base OS (node:20-alpine)
2. Node.js runtime
3. npm dependencies
4. Next.js build output
5. Production server

---

### 3. ConfigMap

**Purpose**: Non-sensitive configuration data

**Attributes**:
- `name`: "todo-app-config"
- `namespace`: "todo-app"
- `data`:
  - `FRONTEND_URL`: "http://localhost:3000"
  - `ENVIRONMENT`: "development"
  - `LOG_LEVEL`: "info"

**Relationships**: Referenced by Deployments as environment variables

**Usage Pattern**:
```yaml
envFrom:
  - configMapRef:
      name: todo-app-config
```

---

### 4. Secret

**Purpose**: Sensitive configuration data (base64-encoded)

**Attributes**:
- `name`: "todo-app-secrets"
- `namespace`: "todo-app"
- `type`: Opaque
- `data` (base64-encoded):
  - `DATABASE_URL`: Connection string for SQLite/PostgreSQL
  - `BETTER_AUTH_SECRET`: JWT signing key
  - `JWT_ALGORITHM`: "HS256"

**Relationships**: Referenced by backend Deployment as environment variables

**Security Considerations**:
- Never commit to Git
- Rotate regularly
- Use RBAC to restrict access
- Enable encryption at rest (Phase V)

**Usage Pattern**:
```yaml
envFrom:
  - secretRef:
      name: todo-app-secrets
```

---

### 5. Deployment (Backend)

**Purpose**: Manages backend pod replicas and updates

**Attributes**:
- `name`: "backend-deployment"
- `namespace`: "todo-app"
- `replicas`: 1
- `selector`: app=backend, tier=api
- `strategy`: RollingUpdate (maxSurge=1, maxUnavailable=0)

**Pod Template Specification**:
- **Container Name**: backend
- **Image**: todo-backend:latest
- **Image Pull Policy**: IfNotPresent (for local images)
- **Ports**: 8006 (HTTP)
- **Environment**: From ConfigMap and Secret
- **Resources**:
  - Requests: cpu=250m, memory=256Mi
  - Limits: cpu=500m, memory=512Mi
- **Liveness Probe**: HTTP GET /health (30s delay, 10s period)
- **Readiness Probe**: HTTP GET /ready (10s delay, 5s period)
- **Security Context**: runAsNonRoot=true, runAsUser=1000

**Relationships**:
- Creates and manages backend Pods
- Referenced by backend Service via selector
- Mounts ConfigMap and Secret

**Update Strategy**: Rolling update with zero downtime

---

### 6. Deployment (Frontend)

**Purpose**: Manages frontend pod replicas and updates

**Attributes**:
- `name`: "frontend-deployment"
- `namespace`: "todo-app"
- `replicas`: 2 (for load balancing demonstration)
- `selector`: app=frontend, tier=web
- `strategy`: RollingUpdate (maxSurge=1, maxUnavailable=0)

**Pod Template Specification**:
- **Container Name**: frontend
- **Image**: todo-frontend:latest
- **Image Pull Policy**: IfNotPresent
- **Ports**: 3000 (HTTP)
- **Environment**:
  - `NEXT_PUBLIC_API_URL`: "http://backend-service:8006"
  - From ConfigMap (non-sensitive)
- **Resources**:
  - Requests: cpu=250m, memory=256Mi
  - Limits: cpu=500m, memory=512Mi
- **Liveness Probe**: HTTP GET /api/health (20s delay, 10s period)
- **Readiness Probe**: HTTP GET /api/ready (10s delay, 5s period)
- **Security Context**: runAsNonRoot=true, runAsUser=1000

**Relationships**:
- Creates and manages frontend Pods
- Referenced by frontend Service via selector
- Mounts ConfigMap

**Scaling**: Can scale to 3+ replicas for load testing

---

### 7. Service (Backend)

**Purpose**: Stable network endpoint for backend pods

**Attributes**:
- `name`: "backend-service"
- `namespace`: "todo-app"
- `type`: ClusterIP (internal only)
- `selector`: app=backend, tier=api
- `ports`:
  - `port`: 8006 (service port)
  - `targetPort`: 8006 (container port)
  - `protocol`: TCP

**DNS Name**: `backend-service.todo-app.svc.cluster.local`

**Relationships**:
- Routes traffic to backend Pods matching selector
- Accessed by frontend Pods via DNS name

**Load Balancing**: Round-robin across healthy backend Pods

---

### 8. Service (Frontend)

**Purpose**: Stable network endpoint for frontend pods with external access

**Attributes**:
- `name`: "frontend-service"
- `namespace`: "todo-app"
- `type`: NodePort (external access for development)
- `selector`: app=frontend, tier=web
- `ports`:
  - `port`: 3000 (service port)
  - `targetPort`: 3000 (container port)
  - `nodePort`: 30000 (external port on Minikube node)
  - `protocol`: TCP

**DNS Name**: `frontend-service.todo-app.svc.cluster.local`

**Relationships**:
- Routes traffic to frontend Pods matching selector
- Accessible externally via Minikube IP:30000

**Load Balancing**: Round-robin across healthy frontend Pods (2+ replicas)

---

### 9. Pod

**Purpose**: Running instance of a containerized application

**Backend Pod Attributes**:
- `name`: backend-deployment-<hash>-<random>
- `namespace`: "todo-app"
- `labels`: app=backend, tier=api, pod-template-hash=<hash>
- `containers`: [backend container]
- `status`: Pending → Running → Succeeded/Failed
- `restartPolicy`: Always

**Frontend Pod Attributes**:
- `name`: frontend-deployment-<hash>-<random>
- `namespace`: "todo-app"
- `labels`: app=frontend, tier=web, pod-template-hash=<hash>
- `containers`: [frontend container]
- `status`: Pending → Running → Succeeded/Failed
- `restartPolicy`: Always

**Lifecycle**:
1. **Pending**: Scheduled to node, pulling image
2. **Running**: Container started, health checks passing
3. **Terminating**: Graceful shutdown initiated
4. **Succeeded/Failed**: Container exited

**Health States**:
- **Liveness**: Is the process alive? (restart if fails)
- **Readiness**: Can it handle traffic? (remove from service if fails)

---

## Helm Chart Structure

### Chart Metadata (Chart.yaml)

**Attributes**:
- `apiVersion`: v2
- `name`: "todo-app"
- `version`: "1.0.0" (chart version)
- `appVersion`: "3.0.0" (application version - Phase III)
- `description`: "Todo-AI application with AI chatbot"
- `type`: "application"
- `keywords`: [todo, ai, chatbot, kubernetes]

---

### Values Schema (values.yaml)

**Structure**:
```yaml
backend:
  image: todo-backend:latest
  replicas: 1
  resources:
    requests: {cpu: 250m, memory: 256Mi}
    limits: {cpu: 500m, memory: 512Mi}
  probes:
    liveness: {path: /health, initialDelay: 30, period: 10}
    readiness: {path: /ready, initialDelay: 10, period: 5}

frontend:
  image: todo-frontend:latest
  replicas: 2
  resources:
    requests: {cpu: 250m, memory: 256Mi}
    limits: {cpu: 500m, memory: 512Mi}
  probes:
    liveness: {path: /api/health, initialDelay: 20, period: 10}
    readiness: {path: /api/ready, initialDelay: 10, period: 5}

config:
  frontendUrl: "http://localhost:3000"
  environment: "development"
  logLevel: "info"

secrets:
  databaseUrl: ""  # Provided at install time
  authSecret: ""   # Provided at install time
  jwtAlgorithm: "HS256"

service:
  backend:
    type: ClusterIP
    port: 8006
  frontend:
    type: NodePort
    port: 3000
    nodePort: 30000
```

---

## Resource Relationships

### Dependency Graph

```
1. Namespace (created first)
   ↓
2. ConfigMap + Secret (configuration)
   ↓
3. Deployments (reference ConfigMap/Secret)
   ↓
4. Pods (created by Deployments)
   ↓
5. Services (route to Pods)
```

### Communication Flow

```
External User
   ↓ (HTTP)
Frontend Service (NodePort 30000)
   ↓ (Load Balance)
Frontend Pods (2 replicas)
   ↓ (HTTP to backend-service:8006)
Backend Service (ClusterIP)
   ↓ (Load Balance)
Backend Pod (1 replica)
   ↓ (SQLite file or PostgreSQL)
Database
```

---

## Resource Sizing

### Total Resource Requirements

**Minimum (1 backend + 2 frontend)**:
- CPU Requests: 750m (0.75 cores)
- CPU Limits: 1500m (1.5 cores)
- Memory Requests: 768Mi
- Memory Limits: 1536Mi (1.5 GB)

**With Kubernetes Overhead**:
- Total CPU: ~2 cores (includes control plane)
- Total Memory: ~4 GB (includes control plane + buffer)

**Minikube Configuration**:
- Minimum: 2 CPUs, 4GB RAM
- Recommended: 4 CPUs, 8GB RAM (for development comfort)

---

## State Management

### Stateless Components
- **Frontend Pods**: No local state, can be killed/restarted freely
- **Backend Pods**: No local state, all data in database

### Stateful Components
- **Database**: SQLite file persisted in backend container (Phase IV)
- **Future**: PostgreSQL with PersistentVolumeClaim (Phase V)

### Configuration State
- **ConfigMap**: Immutable after creation, update requires pod restart
- **Secret**: Immutable after creation, update requires pod restart

---

## Validation Rules

### Image Validation
- Must exist locally or in registry
- Must have health check endpoint
- Must run as non-root user
- Must have resource limits defined

### Deployment Validation
- Replicas >= 1
- Resource requests <= limits
- Probes must have reasonable timing
- Selector must match pod template labels

### Service Validation
- Selector must match at least one pod
- Port must match container port
- Type must be ClusterIP or NodePort (no LoadBalancer for Minikube)

---

## Migration Path (Phase V)

### Database Migration
- Current: SQLite in container (ephemeral)
- Phase V: PostgreSQL with PersistentVolumeClaim (persistent)

### Service Type Migration
- Current: NodePort for frontend (local access)
- Phase V: LoadBalancer or Ingress (cloud access)

### Image Registry Migration
- Current: Local images loaded into Minikube
- Phase V: Push to Docker Hub or cloud registry (ACR, ECR, GCR)

### Resource Scaling
- Current: Fixed replicas (1 backend, 2 frontend)
- Phase V: HorizontalPodAutoscaler based on CPU/memory metrics
