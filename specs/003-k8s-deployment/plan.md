# Implementation Plan: Local Kubernetes Deployment & Orchestration

**Branch**: `003-k8s-deployment` | **Date**: 2026-02-16 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/003-k8s-deployment/spec.md`

## Summary

Phase IV transforms the Phase III Todo-AI application into a cloud-native, containerized system deployed on local Kubernetes (Minikube). This phase focuses on containerization using Docker multi-stage builds, orchestration using Helm charts, and deployment to a local Kubernetes cluster. The implementation leverages AI-assisted DevOps tools (Gordon for Docker optimization, kubectl-ai for manifest generation, and Kagent for cluster analysis) to create production-ready container images and Kubernetes configurations while maintaining all Phase III functionality (authentication, task management, AI chatbot).

## Technical Context

**Language/Version**:
- Backend: Python 3.13+ (FastAPI)
- Frontend: TypeScript with Next.js 16+
- Container Runtime: Docker 24+
- Kubernetes: Minikube 1.32+ (Kubernetes 1.28+)

**Primary Dependencies**:
- **Containerization**: Docker, multi-stage builds
- **Orchestration**: Kubernetes (Minikube), Helm 3.x
- **Package Management**: uv (Python), npm (Node.js)
- **AI DevOps Tools**: Gordon (Docker AI), kubectl-ai, Kagent (optional enhancements)
- **Backend**: FastAPI, SQLModel, aiosqlite, python-jose, passlib
- **Frontend**: Next.js 16, React 19, Tailwind CSS

**Storage**:
- Development: SQLite (containerized with backend)
- Production-ready: PostgreSQL (Phase V migration path)
- Kubernetes: Secrets for sensitive config, ConfigMaps for non-sensitive config

**Testing**:
- Container testing: docker run with health checks
- Kubernetes testing: kubectl get pods, kubectl logs, kubectl port-forward
- Integration testing: End-to-end tests against deployed services
- Load testing: Multiple frontend replicas with distributed requests

**Target Platform**:
- Local development: Minikube on Docker driver (Windows/macOS/Linux)
- Container images: Multi-arch support (amd64, arm64)
- Deployment target: Local Kubernetes cluster (Minikube)

**Project Type**: Web application (frontend + backend) with Kubernetes deployment artifacts

**Performance Goals**:
- Image build time: < 5 minutes per service
- Container startup time: < 30 seconds for backend, < 20 seconds for frontend
- Pod deployment time: < 2 minutes for full application stack
- Image size: < 500MB frontend, < 300MB backend
- Resource usage: < 1GB RAM total for 2 frontend + 1 backend pods

**Constraints**:
- Local-only deployment (no cloud dependencies)
- Minimum system resources: 4GB RAM, 2 CPU cores for Minikube
- All Phase III features must work identically in Kubernetes
- Zero downtime during pod restarts (via readiness probes)
- Secrets must not be embedded in container images

**Scale/Scope**:
- 2 Docker images (frontend, backend)
- 1 Helm chart with 5+ Kubernetes resources
- 2+ frontend replicas for load balancing
- 3+ Kubernetes manifests (Deployment, Service, ConfigMap/Secret)
- Support for local development and testing workflows

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

### Phase IV Requirements (from Constitution)

**✅ PASS - Containerization via Gordon (Docker AI)**
- Requirement: Use Docker AI Agent (Gordon) for intelligent containerization
- Implementation: Multi-stage Dockerfiles optimized for production
- Status: Aligned with constitution Phase IV deliverables

**✅ PASS - Local Kubernetes orchestration via Helm and Minikube**
- Requirement: Deploy to local Kubernetes using Helm charts
- Implementation: Helm-first approach with Minikube cluster
- Status: Aligned with constitution Phase IV deliverables

**✅ PASS - Stateless Execution (Constitution Principle V)**
- Requirement: Backend and AI Agents must remain stateless
- Implementation: All state persisted to database, no in-memory session storage
- Status: Maintained from Phase III, containers are inherently stateless

**✅ PASS - Multi-Tenancy & Security (Constitution Principle IV)**
- Requirement: All data access filtered by user_id, JWT verification mandatory
- Implementation: Kubernetes Secrets for JWT keys, user_id isolation preserved
- Status: Security model unchanged from Phase III

**✅ PASS - Type Safety (Constitution Principle VI)**
- Requirement: 100% Type Hints (Python) and 100% TypeScript coverage
- Implementation: No changes to type coverage, containerization only
- Status: Inherited from Phase III codebase

**✅ PASS - Tech Stack Rigor (Constitution Technical Standards)**
- Backend: uv package manager ✓, Pydantic V2 ✓, Python 3.13+ ✓
- Frontend: TypeScript ✓, Tailwind CSS ✓, Next.js 16+ SSR ✓
- DevOps: Helm-first ✓, Docker ✓
- Status: All requirements met

**✅ PASS - Spec-Driven Development (Constitution Principle I)**
- Requirement: No file modification without /specs entry and approved /sp.plan
- Implementation: Following SDD workflow with spec → plan → tasks
- Status: Compliant

### Constitution Compliance Summary

**Overall Status**: ✅ PASS - All constitution requirements satisfied

No violations detected. Phase IV implementation aligns with:
- Evolutionary Roadmap (Phase IV: Cloud-Native)
- Technical Standards (Helm-first, Docker mandatory)
- Security Standards (Secrets management via Kubernetes)
- Quality Standards (Testing requirements for containerized services)

## Project Structure

### Documentation (this feature)

```text
specs/003-k8s-deployment/
├── plan.md              # This file (/sp.plan command output)
├── research.md          # Phase 0 output - Docker/K8s best practices
├── data-model.md        # Phase 1 output - Container/K8s resource models
├── quickstart.md        # Phase 1 output - Local deployment guide
├── contracts/           # Phase 1 output - Kubernetes API contracts
│   ├── deployment.yaml  # Deployment manifest contracts
│   ├── service.yaml     # Service manifest contracts
│   └── helm-values.yaml # Helm chart value contracts
└── tasks.md             # Phase 2 output (/sp.tasks command)
```

### Source Code (repository root)

```text
# Existing application structure (unchanged)
backend/
├── src/
│   ├── models/          # Phase III models (User, Task, Conversation, Message)
│   ├── services/        # Business logic
│   ├── api/             # REST endpoints (auth, tasks, chat)
│   └── core/            # Database, config, MCP tools
└── tests/

frontend/
├── src/
│   ├── components/      # React components (TaskList, ChatInterface, FloatingChat)
│   ├── app/             # Next.js 16 app router pages
│   └── lib/             # API clients, utilities
└── tests/

# NEW: Phase IV Kubernetes deployment artifacts
k8s/
├── dockerfiles/
│   ├── backend.Dockerfile      # Multi-stage backend image
│   └── frontend.Dockerfile     # Multi-stage frontend image
│
├── manifests/                  # Raw Kubernetes YAML (for reference)
│   ├── namespace.yaml
│   ├── configmap.yaml
│   ├── secret.yaml
│   ├── backend-deployment.yaml
│   ├── backend-service.yaml
│   ├── frontend-deployment.yaml
│   └── frontend-service.yaml
│
└── helm/
    └── todo-app/               # Helm chart
        ├── Chart.yaml          # Chart metadata
        ├── values.yaml         # Default configuration values
        ├── values-dev.yaml     # Development overrides
        └── templates/
            ├── _helpers.tpl    # Template helpers
            ├── namespace.yaml
            ├── configmap.yaml
            ├── secret.yaml
            ├── backend-deployment.yaml
            ├── backend-service.yaml
            ├── frontend-deployment.yaml
            ├── frontend-service.yaml
            └── NOTES.txt       # Post-install instructions

# NEW: Phase IV deployment scripts
scripts/
├── build-images.sh             # Build Docker images locally
├── push-images.sh              # Push to registry (optional)
├── deploy-minikube.sh          # Deploy to Minikube
├── port-forward.sh             # Expose services locally
└── cleanup.sh                  # Remove all K8s resources

# NEW: Phase IV documentation
docs/
├── kubernetes-setup.md         # Minikube installation guide
├── docker-build.md             # Image building instructions
├── helm-deployment.md          # Helm chart usage guide
└── troubleshooting.md          # Common issues and solutions
```

**Structure Decision**:

The project adopts a **hybrid structure** that preserves the existing Phase III web application layout (backend/ and frontend/) while adding new Kubernetes deployment artifacts in a dedicated k8s/ directory. This separation ensures:

1. **Clean separation of concerns**: Application code remains unchanged, deployment configuration is isolated
2. **Backward compatibility**: Phase III local development workflow continues to work
3. **Helm-first approach**: Primary deployment method via Helm chart in k8s/helm/todo-app/
4. **Reference manifests**: Raw YAML in k8s/manifests/ for learning and debugging
5. **Automation scripts**: Deployment scripts in scripts/ for common operations

The Helm chart structure follows standard conventions with templates/, values.yaml, and Chart.yaml, enabling professional-grade environment management and repeatability as required by the constitution.

## Complexity Tracking

> **No violations detected - this section is empty**

All Phase IV requirements align with constitution principles. No additional complexity or architectural deviations are introduced.

## Phase 0: Research & Technology Decisions

**Status**: To be completed by /sp.plan command

**Research Topics**:
1. Docker multi-stage build best practices for Python 3.13 and Next.js 16
2. Kubernetes resource limits and requests for FastAPI and Next.js applications
3. Helm chart structure and templating best practices
4. Minikube configuration for optimal local development
5. Health check probe patterns for FastAPI and Next.js
6. Kubernetes Secrets vs ConfigMaps usage patterns
7. Container image optimization techniques (layer caching, minimal base images)

**Output**: research.md with decisions and rationale for each topic

## Phase 1: Design & Contracts

**Status**: To be completed by /sp.plan command

**Deliverables**:

1. **data-model.md**: Kubernetes resource models
   - Docker Image specifications (base images, layers, entry points)
   - Kubernetes Pod specifications (containers, volumes, probes)
   - Kubernetes Service specifications (ports, selectors, types)
   - Kubernetes Deployment specifications (replicas, strategy, resources)
   - Helm Chart structure (values, templates, dependencies)

2. **contracts/**: Kubernetes API contracts
   - deployment.yaml: Deployment manifest contract
   - service.yaml: Service manifest contract
   - helm-values.yaml: Helm chart values contract
   - Each contract defines required fields, validation rules, and examples

3. **quickstart.md**: Local deployment guide
   - Prerequisites (Docker, Minikube, Helm, kubectl)
   - Step-by-step deployment instructions
   - Verification steps
   - Troubleshooting common issues
   - Cleanup procedures

4. **Agent context update**: Update CLAUDE.md with Phase IV technologies
   - Add Docker, Kubernetes, Helm to known technologies
   - Add k8s/ directory structure to project context
   - Add deployment workflow to operational instructions

## Implementation Strategy

### Containerization Approach (User Story 1 - P1)

**Objective**: Create optimized Docker images for frontend and backend

**Strategy**:
1. **Multi-stage builds**: Separate build and runtime stages to minimize image size
2. **Layer optimization**: Order Dockerfile commands to maximize cache hits
3. **Minimal base images**: Use python:3.13-slim and node:20-alpine
4. **Security scanning**: Scan images for vulnerabilities before deployment
5. **AI assistance**: Use Gordon (Docker AI) for Dockerfile optimization suggestions

**Backend Dockerfile Structure**:
```dockerfile
# Stage 1: Build dependencies
FROM python:3.13-slim as builder
# Install uv and build dependencies
# Copy only requirements first (cache layer)
# Install Python packages

# Stage 2: Runtime
FROM python:3.13-slim
# Copy only necessary files from builder
# Set up non-root user
# Configure health check endpoint
```

**Frontend Dockerfile Structure**:
```dockerfile
# Stage 1: Dependencies
FROM node:20-alpine as deps
# Copy package files
# Install dependencies

# Stage 2: Build
FROM node:20-alpine as builder
# Copy source and dependencies
# Build Next.js application

# Stage 3: Runtime
FROM node:20-alpine
# Copy built application
# Configure Next.js for production
```

### Kubernetes Deployment Approach (User Story 2 - P2)

**Objective**: Deploy containerized application to Minikube

**Strategy**:
1. **Namespace isolation**: Create dedicated namespace for todo-app
2. **Resource management**: Define CPU/memory limits for all pods
3. **Rolling updates**: Configure deployment strategy for zero-downtime updates
4. **Service discovery**: Use Kubernetes DNS for inter-service communication
5. **AI assistance**: Use kubectl-ai for manifest generation and validation

**Deployment Flow**:
1. Start Minikube cluster with Docker driver
2. Load Docker images into Minikube (minikube image load)
3. Create namespace: kubectl create namespace todo-app
4. Apply ConfigMaps and Secrets
5. Deploy backend: kubectl apply -f backend-deployment.yaml
6. Deploy frontend: kubectl apply -f frontend-deployment.yaml
7. Verify pods: kubectl get pods -n todo-app
8. Access application: kubectl port-forward or Ingress

### Networking Approach (User Story 3 - P2)

**Objective**: Enable frontend-to-backend communication within cluster

**Strategy**:
1. **ClusterIP Services**: Internal communication via Kubernetes DNS
2. **Environment variables**: Inject backend service URL into frontend pods
3. **NodePort/LoadBalancer**: External access for development/testing
4. **DNS resolution**: Use service name (backend-service.todo-app.svc.cluster.local)

**Service Configuration**:
- Backend Service: ClusterIP on port 8006, selector: app=backend
- Frontend Service: NodePort on port 3000, selector: app=frontend
- Frontend environment: NEXT_PUBLIC_API_URL=http://backend-service:8006

### Configuration Management Approach (User Story 4 - P3)

**Objective**: Manage secrets and configuration via Kubernetes primitives

**Strategy**:
1. **Kubernetes Secrets**: Store DATABASE_URL, BETTER_AUTH_SECRET, JWT keys
2. **ConfigMaps**: Store non-sensitive config (FRONTEND_URL, ENVIRONMENT)
3. **Environment injection**: Mount secrets/configmaps as environment variables
4. **Base64 encoding**: Encode secret values before creating Secret resources
5. **No hardcoding**: Verify no secrets in Docker images or source code

**Secret Structure**:
```yaml
apiVersion: v1
kind: Secret
metadata:
  name: todo-app-secrets
type: Opaque
data:
  DATABASE_URL: <base64-encoded>
  BETTER_AUTH_SECRET: <base64-encoded>
```

### Helm Chart Approach (User Story 5 - P3)

**Objective**: Package Kubernetes manifests for repeatable deployment

**Strategy**:
1. **Chart structure**: Follow Helm best practices (Chart.yaml, values.yaml, templates/)
2. **Templating**: Use Go templates for dynamic configuration
3. **Values hierarchy**: Support multiple environments (dev, staging, prod)
4. **Dependency management**: Define chart dependencies if needed
5. **Versioning**: Semantic versioning for chart releases

**Helm Values Structure**:
```yaml
backend:
  image: todo-backend:latest
  replicas: 1
  resources:
    limits: {cpu: 500m, memory: 512Mi}
    requests: {cpu: 250m, memory: 256Mi}

frontend:
  image: todo-frontend:latest
  replicas: 2
  resources:
    limits: {cpu: 500m, memory: 512Mi}
    requests: {cpu: 250m, memory: 256Mi}

secrets:
  databaseUrl: ""
  authSecret: ""
```

### Scaling & Health Monitoring Approach (User Stories 6-7 - P3/P4)

**Objective**: Implement high availability and automated health checks

**Strategy**:
1. **Replica sets**: Configure 2+ frontend replicas for load distribution
2. **Liveness probes**: Detect and restart unhealthy backend pods
3. **Readiness probes**: Control traffic routing to ready pods only
4. **Resource limits**: Prevent resource exhaustion and enable autoscaling
5. **AI assistance**: Use Kagent for resource optimization recommendations

**Health Check Configuration**:
```yaml
livenessProbe:
  httpGet:
    path: /health
    port: 8006
  initialDelaySeconds: 30
  periodSeconds: 10

readinessProbe:
  httpGet:
    path: /health
    port: 8006
  initialDelaySeconds: 10
  periodSeconds: 5
```

## Testing Strategy

### Container Testing
1. **Build verification**: Ensure images build without errors
2. **Local container testing**: Run containers with docker run, verify functionality
3. **Health check testing**: Verify health endpoints return correct status codes
4. **Environment variable testing**: Verify configuration injection works correctly

### Kubernetes Testing
1. **Deployment verification**: Verify all pods reach "Running" state
2. **Service connectivity**: Test frontend-to-backend communication
3. **Configuration testing**: Verify Secrets/ConfigMaps are mounted correctly
4. **Scaling testing**: Scale replicas up/down, verify load distribution
5. **Failure recovery**: Kill pods, verify Kubernetes restarts them automatically

### Integration Testing
1. **End-to-end testing**: Test all Phase III features in Kubernetes environment
2. **Authentication flow**: Login, register, JWT validation
3. **Task management**: Create, read, update, delete tasks
4. **AI chatbot**: Natural language task operations
5. **Performance testing**: Measure response times under load

## Deployment Workflow

### Development Workflow
1. Make code changes in backend/ or frontend/
2. Rebuild Docker images: ./scripts/build-images.sh
3. Load images into Minikube: minikube image load todo-backend:latest
4. Upgrade Helm release: helm upgrade todo-app ./k8s/helm/todo-app
5. Verify deployment: kubectl get pods -n todo-app
6. Test changes: kubectl port-forward svc/frontend-service 3000:3000

### Production-Ready Workflow (Phase V preparation)
1. Tag images with version: docker tag todo-backend:latest todo-backend:v1.0.0
2. Push to registry: docker push todo-backend:v1.0.0
3. Update Helm values: image.tag=v1.0.0
4. Deploy via Helm: helm install todo-app ./k8s/helm/todo-app
5. Monitor deployment: kubectl rollout status deployment/backend
6. Verify health: kubectl get pods -n todo-app

## Risk Mitigation

### Technical Risks

**Risk**: Docker images too large (>1GB)
- **Mitigation**: Multi-stage builds, minimal base images, .dockerignore
- **Fallback**: Use distroless images or Alpine Linux

**Risk**: Minikube resource exhaustion
- **Mitigation**: Set resource limits on all pods, monitor with kubectl top
- **Fallback**: Increase Minikube resources or reduce replica count

**Risk**: Database connection failures in Kubernetes
- **Mitigation**: Readiness probes, connection retry logic, health checks
- **Fallback**: Use init containers to wait for database availability

**Risk**: Secrets exposed in images or logs
- **Mitigation**: Kubernetes Secrets, .dockerignore, no console.log of secrets
- **Fallback**: Scan images with trivy, audit logs for sensitive data

### Operational Risks

**Risk**: Complex deployment process
- **Mitigation**: Automation scripts, comprehensive documentation, Helm charts
- **Fallback**: Provide step-by-step manual deployment guide

**Risk**: Debugging difficulty in containers
- **Mitigation**: kubectl logs, kubectl exec, port-forwarding for local access
- **Fallback**: Add debug endpoints, verbose logging in development mode

## Success Metrics

### Build Metrics
- Docker image build time: < 5 minutes per service ✓
- Image size: Frontend < 500MB, Backend < 300MB ✓
- Build success rate: 100% on clean builds ✓

### Deployment Metrics
- Pod startup time: < 2 minutes for full stack ✓
- Deployment success rate: 100% on valid manifests ✓
- Helm install time: < 1 minute ✓

### Runtime Metrics
- All Phase III features functional: 100% ✓
- Pod restart time: < 30 seconds ✓
- Service availability: 99%+ during normal operation ✓

### Quality Metrics
- Zero secrets in container images ✓
- All pods have resource limits defined ✓
- Health checks configured for all services ✓

## Next Steps

1. **Complete Phase 0**: Generate research.md with Docker/K8s best practices
2. **Complete Phase 1**: Generate data-model.md, contracts/, quickstart.md
3. **Run /sp.tasks**: Generate detailed task breakdown for implementation
4. **Implement**: Execute tasks in priority order (P1 → P2 → P3 → P4)
5. **Validate**: Test all success criteria before marking Phase IV complete
6. **Document**: Update README with Kubernetes deployment instructions
7. **Prepare Phase V**: Plan migration to cloud Kubernetes (AKS/GKE)
