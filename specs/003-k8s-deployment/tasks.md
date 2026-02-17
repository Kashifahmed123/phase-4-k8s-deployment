# Tasks: Phase IV - Local Kubernetes Deployment & Orchestration

**Input**: Design documents from `/specs/003-k8s-deployment/`
**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md

**Tests**: Not explicitly requested in specification - focusing on deployment verification and integration testing

**Organization**: Tasks are grouped by deployment phases (Containerization → Kubernetes Foundations → Deployment & Health) following the user's preferred structure

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1-US7)
- Include exact file paths in descriptions

## Path Conventions

- **Web app structure**: `backend/`, `frontend/` at repository root
- **Kubernetes artifacts**: `k8s/dockerfiles/`, `k8s/manifests/`, `k8s/helm/`
- **Deployment scripts**: `scripts/`
- **Documentation**: `docs/`

---

## Phase 1: Setup (Project Infrastructure)

**Purpose**: Initialize Kubernetes deployment structure and prerequisites

- [X] T001 Create k8s directory structure (k8s/dockerfiles/, k8s/manifests/, k8s/helm/)
- [X] T002 Create scripts directory for deployment automation (scripts/)
- [X] T003 [P] Create .dockerignore for backend in backend/.dockerignore
- [X] T004 [P] Create .dockerignore for frontend in frontend/.dockerignore
- [X] T005 [P] Create docs directory for Kubernetes documentation (docs/)

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core documentation and prerequisites that MUST be complete before containerization

**⚠️ CRITICAL**: No containerization work can begin until this phase is complete

- [X] T006 [P] Create Kubernetes setup guide in docs/kubernetes-setup.md
- [X] T007 [P] Create Docker build guide in docs/docker-build.md
- [X] T008 [P] Create Helm deployment guide in docs/helm-deployment.md
- [X] T009 [P] Create troubleshooting guide in docs/troubleshooting.md
- [X] T010 Verify Phase III application is fully functional (authentication, tasks, AI chat)

**Checkpoint**: Foundation ready - containerization can now begin

---

## Phase A: Containerization (Gordon) - User Story 1 (Priority: P1) 🎯 MVP

**Goal**: Create optimized Docker images for frontend and backend services

**Independent Test**: Build Docker images locally, run containers with `docker run`, verify application works identically to Phase III local development

### Task 1: Generate & Build Dockerfiles

- [X] T011 [US1] Create multi-stage backend Dockerfile in k8s/dockerfiles/backend.Dockerfile
  - Stage 1: Builder with uv for dependency installation
  - Stage 2: Runtime with python:3.13-slim base
  - Non-root user (uid 1000)
  - Health check endpoint /health
  - Expose port 8006
  - Target size: < 300MB

- [X] T012 [US1] Create multi-stage frontend Dockerfile in k8s/dockerfiles/frontend.Dockerfile
  - Stage 1: Dependencies with node:20-alpine
  - Stage 2: Builder for Next.js build
  - Stage 3: Runtime with standalone output
  - Non-root user (uid 1000)
  - Health check endpoint /api/health
  - Expose port 3000
  - Target size: < 500MB

- [X] T013 [US1] Create build script in scripts/build-images.sh
  - Build backend image: docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:latest ./backend
  - Build frontend image: docker build -f k8s/dockerfiles/frontend.Dockerfile -t todo-frontend:latest ./frontend
  - Verify image sizes meet targets
  - Tag images with version numbers

### Task 2: Local Image Verification

- [X] T014 [US1] Test backend container locally
  - Run: docker run -p 8006:8006 --env-file backend/.env todo-backend:latest
  - Verify health endpoint: curl http://localhost:8006/health
  - Verify API root: curl http://localhost:8006/
  - Test authentication endpoints
  - Test task CRUD endpoints
  - Test chat endpoint

- [X] T015 [US1] Test frontend container locally
  - Run: docker run -p 3000:3000 -e NEXT_PUBLIC_API_URL=http://localhost:8006 todo-frontend:latest
  - Verify health endpoint: curl http://localhost:3000/api/health
  - Open browser to http://localhost:3000
  - Test login/register flow
  - Test task management UI
  - Test AI chatbot floating widget

- [X] T016 [US1] Create docker-compose.yml for local testing in repository root
  - Define backend service with environment variables
  - Define frontend service with API URL
  - Configure networking between services
  - Test full stack: docker-compose up

**Checkpoint**: Docker images built and verified - ready for Kubernetes deployment

---

## Phase B: Kubernetes Foundations (kubectl-ai) - User Stories 2-5 (Priority: P2-P3)

**Goal**: Create Kubernetes manifests and Helm charts for deployment

**Independent Test**: Deploy to Minikube, access application via cluster endpoint, verify all Phase III features work

### Task 3: Helm Chart Scaffolding

- [X] T017 [US5] Create Helm chart structure in k8s/helm/todo-app/
  - Create Chart.yaml with metadata (name: todo-app, version: 1.0.0, appVersion: 3.0.0)
  - Create values.yaml with default configuration
  - Create values-dev.yaml with development overrides
  - Create templates/ directory
  - Create templates/_helpers.tpl with template functions

- [X] T018 [P] [US5] Create Helm values schema in k8s/helm/todo-app/values.yaml
  - Backend configuration (image, replicas, resources, probes)
  - Frontend configuration (image, replicas, resources, probes)
  - Config section (frontendUrl, environment, logLevel)
  - Secrets section (databaseUrl, authSecret, jwtAlgorithm)
  - Service configuration (types, ports, nodePort)

- [X] T019 [P] [US5] Create development values override in k8s/helm/todo-app/values-dev.yaml
  - Single backend replica
  - Single frontend replica
  - Debug log level
  - IfNotPresent image pull policy

### Task 4: Manifest Generation & Secret Setup

#### Namespace & Configuration (US4)

- [X] T020 [P] [US4] Create namespace template in k8s/helm/todo-app/templates/namespace.yaml
  - Namespace: todo-app
  - Labels: app=todo-app, phase=4

- [X] T021 [P] [US4] Create ConfigMap template in k8s/helm/todo-app/templates/configmap.yaml
  - Name: todo-app-config
  - Data: FRONTEND_URL, ENVIRONMENT, LOG_LEVEL
  - Values from values.yaml config section

- [X] T022 [P] [US4] Create Secret template in k8s/helm/todo-app/templates/secret.yaml
  - Name: todo-app-secrets
  - Type: Opaque
  - Data: DATABASE_URL, BETTER_AUTH_SECRET, JWT_ALGORITHM (base64 encoded)
  - Values from values.yaml secrets section

#### Backend Deployment & Service (US2, US3)

- [X] T023 [US2] Create backend Deployment template in k8s/helm/todo-app/templates/backend-deployment.yaml
  - Name: backend-deployment
  - Replicas: {{ .Values.backend.replicas }}
  - Selector: app=backend, tier=api
  - Container: backend with image {{ .Values.backend.image }}
  - Port: 8006
  - EnvFrom: configMapRef (todo-app-config), secretRef (todo-app-secrets)
  - Resources: {{ .Values.backend.resources }}
  - LivenessProbe: HTTP GET /health on port 8006 (30s delay, 10s period)
  - ReadinessProbe: HTTP GET /ready on port 8006 (10s delay, 5s period)
  - SecurityContext: runAsNonRoot=true, runAsUser=1000
  - ImagePullPolicy: {{ .Values.backend.imagePullPolicy }}

- [X] T024 [US3] Create backend Service template in k8s/helm/todo-app/templates/backend-service.yaml
  - Name: backend-service
  - Type: ClusterIP (internal only)
  - Selector: app=backend, tier=api
  - Port: 8006 → targetPort: 8006
  - Protocol: TCP

#### Frontend Deployment & Service (US2, US3)

- [X] T025 [US2] Create frontend Deployment template in k8s/helm/todo-app/templates/frontend-deployment.yaml
  - Name: frontend-deployment
  - Replicas: {{ .Values.frontend.replicas }} (default: 2 for load balancing)
  - Selector: app=frontend, tier=web
  - Container: frontend with image {{ .Values.frontend.image }}
  - Port: 3000
  - Env: NEXT_PUBLIC_API_URL=http://backend-service:8006
  - EnvFrom: configMapRef (todo-app-config)
  - Resources: {{ .Values.frontend.resources }}
  - LivenessProbe: HTTP GET /api/health on port 3000 (20s delay, 10s period)
  - ReadinessProbe: HTTP GET /api/ready on port 3000 (10s delay, 5s period)
  - SecurityContext: runAsNonRoot=true, runAsUser=1000
  - ImagePullPolicy: {{ .Values.frontend.imagePullPolicy }}

- [X] T026 [US3] Create frontend Service template in k8s/helm/todo-app/templates/frontend-service.yaml
  - Name: frontend-service
  - Type: NodePort (external access for development)
  - Selector: app=frontend, tier=web
  - Port: 3000 → targetPort: 3000
  - NodePort: 30000 (fixed for easy access)
  - Protocol: TCP

#### Helm Chart Finalization (US5)

- [X] T027 [US5] Create NOTES.txt template in k8s/helm/todo-app/templates/NOTES.txt
  - Thank you message
  - Instructions to get Minikube IP
  - Instructions to access application (NodePort and port-forward)
  - Health check commands

- [X] T028 [US5] Create reference manifests in k8s/manifests/ (for learning/debugging)
  - Copy rendered templates as static YAML files
  - namespace.yaml, configmap.yaml, secret.yaml
  - backend-deployment.yaml, backend-service.yaml
  - frontend-deployment.yaml, frontend-service.yaml

**Checkpoint**: All Kubernetes manifests and Helm chart created - ready for deployment

---

## Phase C: Deployment & Health (Kagent) - User Stories 6-7 (Priority: P3-P4)

**Goal**: Deploy to Minikube, verify health, and validate all Phase III features

**Independent Test**: Access application via Minikube IP or port-forward, perform end-to-end testing of all features

### Task 5: Minikube Deployment

- [X] T029 [US2] Create Minikube deployment script in scripts/deploy-minikube.sh
  - Check Minikube is running (minikube status)
  - Load backend image: minikube image load todo-backend:latest
  - Load frontend image: minikube image load todo-frontend:latest
  - Create namespace: kubectl create namespace todo-app (if not exists)
  - Install Helm chart: helm install todo-app ./k8s/helm/todo-app --namespace todo-app --set secrets.databaseUrl="sqlite+aiosqlite:///./test.db" --set secrets.authSecret="dev-secret-key-32-characters-long"
  - Wait for pods to be ready: kubectl wait --for=condition=ready pod -l app=backend -n todo-app --timeout=120s
  - Wait for frontend pods: kubectl wait --for=condition=ready pod -l app=frontend -n todo-app --timeout=120s

- [X] T030 [US2] Create deployment verification script in scripts/verify-deployment.sh
  - Check all pods running: kubectl get pods -n todo-app
  - Check services created: kubectl get services -n todo-app
  - Check configmap created: kubectl get configmap -n todo-app
  - Check secret created: kubectl get secret -n todo-app
  - Verify pod logs: kubectl logs -n todo-app -l app=backend --tail=50
  - Verify frontend logs: kubectl logs -n todo-app -l app=frontend --tail=50

- [X] T031 [US3] Add service networking tests to verify-deployment.sh
  - Verify backend service DNS: kubectl exec -n todo-app deployment/frontend-deployment -- nslookup backend-service
  - Test backend health from frontend pod: kubectl exec -n todo-app deployment/frontend-deployment -- wget -qO- http://backend-service:8006/health
  - Verify service endpoints: kubectl get endpoints -n todo-app

### Task 6: Cluster Health Audit

- [X] T032 [US7] Create health check script in scripts/health-check.sh
  - Check Minikube status: minikube status
  - Check node status: kubectl get nodes
  - Check pod status: kubectl get pods -n todo-app
  - Check pod health: kubectl get pods -n todo-app -o jsonpath='{.items[*].status.conditions[?(@.type=="Ready")].status}'
  - Check service endpoints: kubectl get endpoints -n todo-app
  - Verify no errors in events: kubectl get events -n todo-app --field-selector type=Warning

- [X] T033 [US7] Create scaling test script in scripts/test-scaling.sh with liveness probe verification
  - Check backend liveness: kubectl describe pod -n todo-app -l app=backend | grep -A 5 "Liveness"
  - Verify probe configuration matches plan (30s delay, 10s period)
  - Test probe endpoint directly: kubectl port-forward -n todo-app svc/backend-service 8006:8006 & curl http://localhost:8006/health

- [X] T034 [US7] Add readiness probe verification to test-scaling.sh
  - Check backend readiness: kubectl describe pod -n todo-app -l app=backend | grep -A 5 "Readiness"
  - Check frontend readiness: kubectl describe pod -n todo-app -l app=frontend | grep -A 5 "Readiness"
  - Verify probes control traffic routing (pods not ready don't receive traffic)

- [X] T035 [US6] Add high availability verification to test-scaling.sh
  - Check frontend replica count: kubectl get deployment frontend-deployment -n todo-app -o jsonpath='{.spec.replicas}'
  - Verify multiple frontend pods running: kubectl get pods -n todo-app -l app=frontend
  - Test load balancing: Make multiple requests and verify distribution across pods

- [X] T036 [US6] Add scaling functionality tests to test-scaling.sh
  - Scale frontend up: kubectl scale deployment frontend-deployment -n todo-app --replicas=3
  - Verify new pods start: kubectl get pods -n todo-app -l app=frontend -w
  - Scale frontend down: kubectl scale deployment frontend-deployment -n todo-app --replicas=2
  - Verify pods terminate gracefully

- [X] T037 [US6] Add failure recovery tests to test-scaling.sh
  - Delete a frontend pod: kubectl delete pod -n todo-app -l app=frontend --force --grace-period=0 | head -1
  - Verify Kubernetes restarts it automatically
  - Verify application remains accessible during pod restart

### Task 7: End-to-End Web Verification

- [X] T038 [US2] Create port-forward script in scripts/port-forward.sh
  - Forward frontend: kubectl port-forward -n todo-app svc/frontend-service 3000:3000
  - Forward backend (optional): kubectl port-forward -n todo-app svc/backend-service 8006:8006

- [X] T039 [US2] Create NodePort access test script in scripts/test-nodeport-access.sh
  - Get Minikube IP: minikube ip
  - Access frontend: Open browser to http://<minikube-ip>:30000
  - Verify application loads correctly

- [X] T040 [US2] Create port-forward access test script in scripts/test-portforward-access.sh
  - Run port-forward script
  - Access frontend: Open browser to http://localhost:3000
  - Verify application loads correctly

- [X] T041 [US2] Create authentication feature test script in scripts/test-auth-features.sh
  - Test user registration (create new account)
  - Test user login (verify JWT token stored)
  - Test protected routes (verify authentication required)
  - Test logout functionality

- [X] T042 [US2] Create task management feature test script in scripts/test-task-features.sh
  - Create new task via UI
  - View task list
  - Update task (mark as complete)
  - Delete task
  - Verify all CRUD operations work

- [X] T043 [US2] Create AI chatbot feature test script in scripts/test-chat-features.sh
  - Open floating chat widget (bottom-right button)
  - Test natural language task creation: "add a task to test Kubernetes"
  - Test task listing: "show my tasks"
  - Test task completion: "complete task 1"
  - Test task deletion: "delete task 2"
  - Verify AI responses are accurate and tasks are created/modified

- [X] T044 [US2] Create performance verification script in scripts/test-performance.sh
  - Measure page load time (should be < 3 seconds)
  - Measure API response time (should be < 500ms)
  - Test with multiple concurrent users (simulate load)
  - Verify no memory leaks or resource exhaustion

**Checkpoint**: Application fully deployed and verified - Phase IV complete

---

## Phase 4: Polish & Cross-Cutting Concerns

**Purpose**: Deployment automation, documentation, and operational improvements

- [ ] T045 [P] Create cleanup script in scripts/cleanup.sh
  - Uninstall Helm release: helm uninstall todo-app -n todo-app
  - Delete namespace: kubectl delete namespace todo-app
  - Remove loaded images from Minikube: minikube image rm todo-backend:latest todo-frontend:latest

- [ ] T046 [P] Create image push script in scripts/push-images.sh (for future cloud deployment)
  - Tag images with registry prefix
  - Push to Docker Hub or cloud registry
  - Update Helm values with registry URLs

- [ ] T047 [P] Update main README.md with Phase IV deployment instructions
  - Prerequisites section (Docker, Minikube, Helm, kubectl)
  - Quick start guide (build, deploy, access)
  - Link to detailed documentation in docs/

- [ ] T048 [P] Create Helm chart README in k8s/helm/todo-app/README.md
  - Chart description and features
  - Installation instructions
  - Configuration options (values.yaml)
  - Upgrade and rollback procedures
  - Troubleshooting tips

- [ ] T049 Validate quickstart.md against actual deployment
  - Follow quickstart.md step-by-step
  - Verify all commands work correctly
  - Update any outdated instructions
  - Add missing troubleshooting scenarios

- [ ] T050 [P] Add resource monitoring documentation in docs/monitoring.md
  - Enable metrics-server: minikube addons enable metrics-server
  - Check resource usage: kubectl top pods -n todo-app
  - Monitor logs: kubectl logs -n todo-app -l app=backend -f
  - Debugging tips and common issues

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all containerization work
- **Phase A (Containerization)**: Depends on Foundational completion - BLOCKS Kubernetes work
- **Phase B (Kubernetes Foundations)**: Depends on Phase A completion - BLOCKS deployment
- **Phase C (Deployment & Health)**: Depends on Phase B completion - Final validation
- **Polish (Phase 4)**: Depends on Phase C completion - Optional improvements

### User Story Dependencies

- **US1 (Container Image Creation - P1)**: Can start after Foundational - No dependencies on other stories
- **US2 (Local Kubernetes Deployment - P2)**: Depends on US1 (needs images) - Can proceed once images exist
- **US3 (Service Networking - P2)**: Depends on US2 (needs deployments) - Can be implemented alongside US2
- **US4 (Configuration Management - P3)**: Depends on US2 (needs deployments) - Can be implemented alongside US2
- **US5 (Helm Chart Management - P3)**: Can be implemented in parallel with US2-US4 - Packages all manifests
- **US6 (High Availability & Scaling - P4)**: Depends on US2 (needs deployments) - Can be tested after deployment
- **US7 (Health Monitoring - P3)**: Depends on US2 (needs deployments) - Can be implemented alongside US2

### Within Each Phase

- **Phase A**: T011-T012 can run in parallel (different Dockerfiles), T013-T016 must run sequentially
- **Phase B**: T017-T019 sequential (Helm structure), T020-T026 can run in parallel (different manifests), T027-T028 sequential (finalization)
- **Phase C**: T029-T031 sequential (deployment flow), T032-T037 can run in parallel (different health checks), T038-T044 sequential (verification flow)
- **Phase 4**: All tasks marked [P] can run in parallel

### Parallel Opportunities

- **Setup Phase**: T003, T004, T005 can run in parallel (different files)
- **Foundational Phase**: T006, T007, T008, T009 can run in parallel (different documentation files)
- **Phase A**: T011 and T012 can run in parallel (backend and frontend Dockerfiles)
- **Phase B**: T020, T021, T022 can run in parallel (namespace, configmap, secret templates)
- **Phase B**: T023 and T025 can run in parallel (backend and frontend deployments)
- **Phase B**: T024 and T026 can run in parallel (backend and frontend services)
- **Phase C**: T032, T033, T034 can run in parallel (different health checks)
- **Phase 4**: T045, T046, T047, T048, T050 can run in parallel (different files)

---

## Parallel Example: Phase B (Kubernetes Foundations)

```bash
# Launch all configuration templates together:
Task: "Create namespace template in k8s/helm/todo-app/templates/namespace.yaml"
Task: "Create ConfigMap template in k8s/helm/todo-app/templates/configmap.yaml"
Task: "Create Secret template in k8s/helm/todo-app/templates/secret.yaml"

# Launch both deployment templates together:
Task: "Create backend Deployment template in k8s/helm/todo-app/templates/backend-deployment.yaml"
Task: "Create frontend Deployment template in k8s/helm/todo-app/templates/frontend-deployment.yaml"

# Launch both service templates together:
Task: "Create backend Service template in k8s/helm/todo-app/templates/backend-service.yaml"
Task: "Create frontend Service template in k8s/helm/todo-app/templates/frontend-service.yaml"
```

---

## Implementation Strategy

### MVP First (Phase A + Phase B + Phase C Task 5 Only)

1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational (CRITICAL - blocks all work)
3. Complete Phase A: Containerization (US1)
4. Complete Phase B: Kubernetes Foundations (US2-US5)
5. Complete Phase C Task 5: Minikube Deployment (US2)
6. **STOP and VALIDATE**: Access application and verify basic functionality
7. Deploy/demo if ready

### Incremental Delivery

1. Complete Setup + Foundational → Foundation ready
2. Add Phase A (Containerization) → Test containers locally → Validate images work
3. Add Phase B (Kubernetes Foundations) → Create all manifests → Validate syntax
4. Add Phase C Task 5 (Deployment) → Deploy to Minikube → Validate deployment
5. Add Phase C Tasks 6-7 (Health & Verification) → Full validation → Production-ready
6. Add Phase 4 (Polish) → Documentation and automation → Complete

### Parallel Team Strategy

With multiple developers:

1. Team completes Setup + Foundational together
2. Phase A (Containerization):
   - Developer A: Backend Dockerfile (T011)
   - Developer B: Frontend Dockerfile (T012)
   - Developer C: Build scripts and testing (T013-T016)
3. Phase B (Kubernetes Foundations):
   - Developer A: Helm chart structure + Backend manifests (T017-T019, T023-T024)
   - Developer B: Configuration manifests + Frontend manifests (T020-T022, T025-T026)
   - Developer C: Finalization and reference manifests (T027-T028)
4. Phase C (Deployment & Health):
   - Developer A: Deployment scripts and verification (T029-T031)
   - Developer B: Health checks and scaling tests (T032-T037)
   - Developer C: End-to-end verification (T038-T044)
5. Phase 4 (Polish): All developers work on different documentation files in parallel

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each phase builds on the previous phase - sequential execution required
- Verify Docker images work locally before deploying to Kubernetes
- Verify Helm chart syntax with `helm lint` before installation
- Test deployment on clean Minikube cluster to catch missing dependencies
- All Phase III features must work identically in Kubernetes environment
- Commit after each task or logical group
- Stop at any checkpoint to validate phase independently
- Avoid: skipping verification steps, deploying without testing images locally, hardcoding secrets in manifests
