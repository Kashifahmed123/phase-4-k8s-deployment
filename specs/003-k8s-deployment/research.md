# Research: Docker & Kubernetes Best Practices for Phase IV

**Feature**: Local Kubernetes Deployment & Orchestration
**Date**: 2026-02-16
**Status**: Complete

## Research Topics

### 1. Docker Multi-Stage Build Best Practices for Python 3.13 and Next.js 16

**Decision**: Use multi-stage builds with separate builder and runtime stages

**Rationale**:
- **Size optimization**: Builder stage contains build tools (compilers, dev dependencies) that aren't needed at runtime
- **Security**: Smaller runtime images have fewer attack surfaces
- **Cache efficiency**: Separate stages allow better layer caching
- **Python 3.13**: Use `python:3.13-slim` as base, install uv in builder stage
- **Next.js 16**: Use `node:20-alpine` for minimal footprint, leverage Next.js standalone output

**Best Practices**:
- Copy only package files first (package.json, pyproject.toml) to maximize cache hits
- Install dependencies in builder stage
- Copy only necessary runtime files to final stage
- Use `.dockerignore` to exclude unnecessary files (tests, docs, .git)
- Run as non-root user in runtime stage for security

**Alternatives Considered**:
- Single-stage builds: Rejected due to large image sizes (1GB+)
- Distroless images: Considered but rejected for complexity in debugging

---

### 2. Kubernetes Resource Limits and Requests for FastAPI and Next.js Applications

**Decision**: Set conservative limits with room for growth

**Rationale**:
- **Requests**: Guaranteed resources for scheduling decisions
- **Limits**: Maximum resources to prevent runaway processes
- **FastAPI**: Lightweight async framework, modest resource needs
- **Next.js SSR**: Higher memory usage due to Node.js runtime and SSR

**Recommended Values**:

**Backend (FastAPI)**:
```yaml
resources:
  requests:
    cpu: 250m        # 0.25 CPU cores
    memory: 256Mi    # 256 MB
  limits:
    cpu: 500m        # 0.5 CPU cores
    memory: 512Mi    # 512 MB
```

**Frontend (Next.js)**:
```yaml
resources:
  requests:
    cpu: 250m        # 0.25 CPU cores
    memory: 256Mi    # 256 MB
  limits:
    cpu: 500m        # 0.5 CPU cores
    memory: 512Mi    # 512 MB
```

**Rationale for Values**:
- **CPU**: 250m request allows 4 pods per core, 500m limit prevents CPU starvation
- **Memory**: 256Mi request is sufficient for startup, 512Mi limit handles traffic spikes
- **Headroom**: 2x limit-to-request ratio provides buffer for load

**Monitoring Strategy**:
- Use `kubectl top pods` to monitor actual usage
- Adjust limits based on observed patterns
- Set up alerts for pods approaching limits

**Alternatives Considered**:
- No limits: Rejected due to risk of resource exhaustion
- Higher limits (1GB+): Rejected as wasteful for local Minikube

---

### 3. Helm Chart Structure and Templating Best Practices

**Decision**: Follow standard Helm 3 conventions with values-based templating

**Rationale**:
- **Standard structure**: Familiar to DevOps engineers, well-documented
- **Values hierarchy**: Supports multiple environments (dev, staging, prod)
- **Template helpers**: Reusable functions reduce duplication
- **Semantic versioning**: Clear versioning for chart releases

**Chart Structure**:
```
helm/todo-app/
├── Chart.yaml           # Metadata (name, version, description)
├── values.yaml          # Default values
├── values-dev.yaml      # Development overrides
├── values-prod.yaml     # Production overrides (Phase V)
└── templates/
    ├── _helpers.tpl     # Template functions
    ├── namespace.yaml
    ├── configmap.yaml
    ├── secret.yaml
    ├── backend-deployment.yaml
    ├── backend-service.yaml
    ├── frontend-deployment.yaml
    ├── frontend-service.yaml
    └── NOTES.txt        # Post-install instructions
```

**Templating Best Practices**:
- Use `{{ .Values.backend.image }}` for parameterization
- Define helpers for common labels: `{{ include "todo-app.labels" . }}`
- Use `{{ .Release.Name }}` for unique resource names
- Validate required values with `{{ required "message" .Values.field }}`
- Use `{{ toYaml .Values.resources | nindent 12 }}` for complex structures

**Alternatives Considered**:
- Kustomize: Rejected in favor of Helm for better parameterization
- Raw YAML: Rejected due to lack of templating and versioning

---

### 4. Minikube Configuration for Optimal Local Development

**Decision**: Use Docker driver with 4GB RAM and 2 CPUs

**Rationale**:
- **Docker driver**: Best compatibility across Windows/macOS/Linux
- **Resource allocation**: Sufficient for 2 frontend + 1 backend pods
- **Kubernetes version**: Use latest stable (1.28+)
- **Addons**: Enable ingress and metrics-server for monitoring

**Minikube Start Command**:
```bash
minikube start \
  --driver=docker \
  --cpus=2 \
  --memory=4096 \
  --kubernetes-version=v1.28.0 \
  --addons=ingress,metrics-server
```

**Configuration Rationale**:
- **2 CPUs**: Minimum for Kubernetes control plane + application pods
- **4GB RAM**: Sufficient for control plane (1GB) + application (2GB) + buffer (1GB)
- **Docker driver**: No VM overhead, faster startup, better integration
- **Ingress addon**: Enables external access without NodePort
- **Metrics-server**: Required for `kubectl top` and HPA (Phase V)

**Development Workflow**:
1. Start Minikube: `minikube start`
2. Load images: `minikube image load todo-backend:latest`
3. Deploy: `helm install todo-app ./k8s/helm/todo-app`
4. Access: `minikube service frontend-service` or `kubectl port-forward`
5. Stop: `minikube stop` (preserves state)
6. Delete: `minikube delete` (clean slate)

**Alternatives Considered**:
- VirtualBox driver: Rejected due to slower performance
- Podman driver: Rejected due to limited Windows support
- Kind (Kubernetes in Docker): Considered but Minikube has better tooling

---

### 5. Health Check Probe Patterns for FastAPI and Next.js

**Decision**: Implement separate liveness and readiness probes with HTTP endpoints

**Rationale**:
- **Liveness probe**: Detects deadlocked processes, triggers restart
- **Readiness probe**: Controls traffic routing, prevents premature requests
- **HTTP probes**: More reliable than exec probes, easier to debug
- **Separate endpoints**: Different logic for liveness vs readiness

**FastAPI Health Endpoints**:
```python
@app.get("/health")
async def health_check():
    """Liveness probe - basic process health"""
    return {"status": "healthy"}

@app.get("/ready")
async def readiness_check():
    """Readiness probe - check dependencies"""
    try:
        # Check database connection
        await database.execute("SELECT 1")
        return {"status": "ready"}
    except Exception:
        raise HTTPException(status_code=503, detail="Not ready")
```

**Kubernetes Probe Configuration**:
```yaml
livenessProbe:
  httpGet:
    path: /health
    port: 8006
  initialDelaySeconds: 30    # Wait for startup
  periodSeconds: 10          # Check every 10s
  timeoutSeconds: 5          # 5s timeout
  failureThreshold: 3        # Restart after 3 failures

readinessProbe:
  httpGet:
    path: /ready
    port: 8006
  initialDelaySeconds: 10    # Start checking early
  periodSeconds: 5           # Check every 5s
  timeoutSeconds: 3          # 3s timeout
  failureThreshold: 2        # Remove from service after 2 failures
```

**Next.js Health Endpoints**:
```typescript
// app/api/health/route.ts
export async function GET() {
  return Response.json({ status: "healthy" });
}

// app/api/ready/route.ts
export async function GET() {
  // Check backend connectivity
  try {
    await fetch(`${process.env.NEXT_PUBLIC_API_URL}/health`);
    return Response.json({ status: "ready" });
  } catch {
    return Response.json({ status: "not ready" }, { status: 503 });
  }
}
```

**Probe Timing Rationale**:
- **initialDelaySeconds**: Allows application startup without false failures
- **periodSeconds**: Balance between responsiveness and overhead
- **failureThreshold**: Prevents flapping from transient failures

**Alternatives Considered**:
- TCP probes: Rejected as less informative than HTTP
- Exec probes: Rejected due to complexity and overhead
- Single probe: Rejected as liveness and readiness have different purposes

---

### 6. Kubernetes Secrets vs ConfigMaps Usage Patterns

**Decision**: Use Secrets for sensitive data, ConfigMaps for non-sensitive configuration

**Rationale**:
- **Secrets**: Base64-encoded, can be encrypted at rest, access-controlled
- **ConfigMaps**: Plain text, suitable for non-sensitive config
- **Separation**: Clear distinction between sensitive and non-sensitive data
- **Security**: Secrets not logged, can be rotated independently

**Secrets (Sensitive Data)**:
- `DATABASE_URL`: Contains credentials
- `BETTER_AUTH_SECRET`: JWT signing key
- `JWT_ALGORITHM`: Security-related configuration
- API keys, passwords, tokens

**ConfigMaps (Non-Sensitive Data)**:
- `FRONTEND_URL`: Public URL
- `ENVIRONMENT`: dev/staging/prod
- `LOG_LEVEL`: debug/info/warn/error
- Feature flags, timeouts, retry counts

**Creation Patterns**:

**Secrets (from literal values)**:
```bash
kubectl create secret generic todo-app-secrets \
  --from-literal=DATABASE_URL='sqlite+aiosqlite:///./test.db' \
  --from-literal=BETTER_AUTH_SECRET='your-secret-key-here' \
  --namespace=todo-app
```

**ConfigMaps (from file)**:
```bash
kubectl create configmap todo-app-config \
  --from-env-file=.env.production \
  --namespace=todo-app
```

**Helm Integration**:
```yaml
# values.yaml
secrets:
  databaseUrl: ""  # Provided at install time
  authSecret: ""   # Provided at install time

config:
  frontendUrl: "http://localhost:3000"
  environment: "development"
```

**Security Best Practices**:
- Never commit secrets to Git
- Use `--from-literal` or `--from-file` for secret creation
- Enable encryption at rest (Phase V with cloud providers)
- Rotate secrets regularly
- Use RBAC to restrict secret access

**Alternatives Considered**:
- External secret managers (Vault, AWS Secrets Manager): Deferred to Phase V
- Sealed Secrets: Considered but adds complexity for local development

---

### 7. Container Image Optimization Techniques

**Decision**: Combine multiple optimization strategies for minimal image size

**Rationale**:
- **Smaller images**: Faster pulls, less storage, smaller attack surface
- **Layer caching**: Faster builds during development
- **Security**: Fewer packages = fewer vulnerabilities
- **Performance**: Faster container startup

**Optimization Techniques**:

**1. Multi-Stage Builds**
- Separate build and runtime stages
- Only copy necessary artifacts to final stage
- Reduces image size by 50-70%

**2. Minimal Base Images**
- Python: `python:3.13-slim` (150MB) vs `python:3.13` (1GB)
- Node.js: `node:20-alpine` (120MB) vs `node:20` (1GB)
- Alpine Linux: Smallest but may have compatibility issues

**3. Layer Ordering**
- Copy package files first (changes infrequently)
- Install dependencies (cached if packages unchanged)
- Copy source code last (changes frequently)

**4. .dockerignore**
```
# Exclude from build context
.git/
.github/
node_modules/
__pycache__/
*.pyc
.env*
tests/
docs/
*.md
.vscode/
.idea/
```

**5. Dependency Optimization**
- Python: Use `uv` for faster installs, `--no-cache-dir` to skip pip cache
- Node.js: Use `npm ci` for reproducible installs, prune dev dependencies

**6. Single RUN Commands**
- Combine multiple commands with `&&` to reduce layers
- Clean up in same layer: `apt-get install && apt-get clean`

**7. Non-Root User**
```dockerfile
RUN adduser --disabled-password --gecos '' appuser
USER appuser
```

**Expected Image Sizes**:
- Backend: 250-300MB (Python 3.13-slim + dependencies)
- Frontend: 400-500MB (Node 20-alpine + Next.js build)

**Alternatives Considered**:
- Distroless images: Deferred due to debugging complexity
- Scratch images: Not suitable for Python/Node.js applications
- Docker Slim: Considered but manual optimization sufficient

---

## Summary of Decisions

| Topic | Decision | Primary Benefit |
|-------|----------|-----------------|
| Multi-stage builds | Separate builder and runtime stages | 50-70% size reduction |
| Resource limits | 250m/256Mi requests, 500m/512Mi limits | Prevents resource exhaustion |
| Helm structure | Standard Helm 3 conventions | Familiar, well-documented |
| Minikube config | Docker driver, 4GB RAM, 2 CPUs | Best compatibility |
| Health probes | Separate HTTP liveness and readiness | Reliable failure detection |
| Secrets vs ConfigMaps | Secrets for sensitive, ConfigMaps for public | Clear security boundary |
| Image optimization | Multi-stage + minimal base + .dockerignore | Minimal image size |

## Implementation Priorities

**Phase 0 Complete**: All research topics resolved, ready for Phase 1 design.

**Next Steps**:
1. Create data-model.md with Kubernetes resource specifications
2. Generate contracts/ with Kubernetes manifest contracts
3. Write quickstart.md with deployment instructions
4. Update CLAUDE.md with Phase IV context
