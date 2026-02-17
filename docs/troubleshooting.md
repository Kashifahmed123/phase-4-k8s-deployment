# Troubleshooting Guide

**Purpose**: Diagnose and resolve common issues with Phase IV Kubernetes deployment

**Target Audience**: Developers encountering problems during deployment or operation

**Prerequisites**: Basic understanding of Docker, Kubernetes, and Helm

---


## Quick Diagnostic Commands

Run these commands first to gather information:

```bash
# Check Minikube status
minikube status

# Check cluster nodes
kubectl get nodes

# Check all resources in todo-app namespace
kubectl get all -n todo-app

# Check pod status and events
kubectl describe pods -n todo-app

# Check recent events
kubectl get events -n todo-app --sort-by='.lastTimestamp' | tail -20

# Check pod logs
kubectl logs -n todo-app -l app=backend --tail=50
kubectl logs -n todo-app -l app=frontend --tail=50
```

---

## Common Issues

### 1. Minikube Won't Start

#### Symptom
```
❌ Exiting due to PROVIDER_DOCKER_NOT_RUNNING: "docker version --format -" exit status 1
```

#### Diagnosis
```bash
# Check if Docker is running
docker version

# Check Docker daemon status (Windows)
Get-Service docker

# Check Docker daemon status (Linux/macOS)
systemctl status docker  # Linux
docker info  # macOS
```

#### Solutions

**Solution 1: Start Docker Desktop**
- Windows/macOS: Open Docker Desktop application
- Wait for Docker to fully start (whale icon in system tray)
- Retry: `minikube start`

**Solution 2: Restart Docker Service**
```bash
# Windows (PowerShell as Administrator)
Restart-Service docker

# Linux
sudo systemctl restart docker

# macOS
# Restart Docker Desktop from menu bar
```

**Solution 3: Delete and Recreate Cluster**
```bash
minikube delete
minikube start --driver=docker --cpus=2 --memory=4096
```

**Solution 4: Try Different Driver**
```bash
# Windows: Try Hyper-V
minikube start --driver=hyperv

# Cross-platform: Try VirtualBox
minikube start --driver=virtualbox
```

---

### 2. Pods Stuck in "Pending" State

#### Symptom
```bash
kubectl get pods -n todo-app
# NAME                                  READY   STATUS    RESTARTS   AGE
# backend-deployment-xxxxx-yyyyy        0/1     Pending   0          5m
```

#### Diagnosis
```bash
# Describe the pod to see why it's pending
kubectl describe pod -n todo-app <pod-name>

# Check for resource constraints
kubectl top nodes
kubectl describe nodes
```

#### Common Causes and Solutions

**Cause 1: Insufficient Resources**

Error message: `0/1 nodes are available: 1 Insufficient memory/cpu`

Solution:
```bash
# Check current Minikube resources
minikube config view

# Delete and recreate with more resources
minikube delete
minikube start --driver=docker --cpus=4 --memory=8192

# Or reduce resource requests in values.yaml
helm upgrade todo-app ./k8s/helm/todo-app \
  --set backend.resources.requests.memory=128Mi \
  --set frontend.resources.requests.memory=128Mi \
  --reuse-values
```

**Cause 2: Image Not Available**

Error message: `Failed to pull image "todo-backend:latest": rpc error: code = Unknown`

Solution:
```bash
# Load images into Minikube
minikube image load todo-backend:latest
minikube image load todo-frontend:latest

# Verify images are loaded
minikube image ls | grep todo

# Restart pods
kubectl rollout restart deployment/backend-deployment -n todo-app
kubectl rollout restart deployment/frontend-deployment -n todo-app
```

**Cause 3: PersistentVolumeClaim Issues**

Error message: `persistentvolumeclaim "xxx" not found`

Solution:
```bash
# Check PVCs
kubectl get pvc -n todo-app

# If using SQLite, ensure no PVC is required
# Check deployment spec doesn't reference volumes
kubectl get deployment backend-deployment -n todo-app -o yaml | grep -A 10 volumes
```

---

### 3. Pods in "ImagePullBackOff" or "ErrImagePull"

#### Symptom
```bash
kubectl get pods -n todo-app
# NAME                                  READY   STATUS             RESTARTS   AGE
# backend-deployment-xxxxx-yyyyy        0/1     ImagePullBackOff   0          2m
```

#### Diagnosis
```bash
# Get detailed error
kubectl describe pod -n todo-app <pod-name> | grep -A 10 Events

# Check image pull policy
kubectl get deployment backend-deployment -n todo-app -o yaml | grep imagePullPolicy
```

#### Solutions

**Solution 1: Load Image into Minikube**
```bash
# Build image if not built
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:latest ./backend

# Load into Minikube
minikube image load todo-backend:latest

# Verify
minikube image ls | grep todo-backend

# Delete pod to force recreation
kubectl delete pod -n todo-app -l app=backend
```

**Solution 2: Set Correct Image Pull Policy**
```bash
# Update to IfNotPresent for local images
helm upgrade todo-app ./k8s/helm/todo-app \
  --set backend.imagePullPolicy=IfNotPresent \
  --set frontend.imagePullPolicy=IfNotPresent \
  --reuse-values
```

**Solution 3: Check Image Name**
```bash
# Verify image name matches deployment
docker images | grep todo
kubectl get deployment backend-deployment -n todo-app -o yaml | grep image:

# If mismatch, update deployment
helm upgrade todo-app ./k8s/helm/todo-app \
  --set backend.image=todo-backend:latest \
  --reuse-values
```

---

### 4. Pods in "CrashLoopBackOff"

#### Symptom
```bash
kubectl get pods -n todo-app
# NAME                                  READY   STATUS             RESTARTS   AGE
# backend-deployment-xxxxx-yyyyy        0/1     CrashLoopBackOff   5          5m
```

#### Diagnosis
```bash
# Check pod logs
kubectl logs -n todo-app <pod-name>

# Check previous logs if pod restarted
kubectl logs -n todo-app <pod-name> --previous

# Describe pod for events
kubectl describe pod -n todo-app <pod-name>
```

#### Common Causes and Solutions

**Cause 1: Missing Environment Variables**

Error in logs: `KeyError: 'DATABASE_URL'` or `Environment variable not set`

Solution:
```bash
# Check if secrets are created
kubectl get secret todo-app-secrets -n todo-app

# If missing, reinstall with secrets
helm upgrade todo-app ./k8s/helm/todo-app \
  --set secrets.databaseUrl="sqlite+aiosqlite:///./test.db" \
  --set secrets.authSecret="dev-secret-key-32-characters-long" \
  --reuse-values

# Verify environment variables in pod
kubectl exec -n todo-app deployment/backend-deployment -- env | grep DATABASE
```

**Cause 2: Application Error**

Error in logs: Python/Node.js error messages

Solution:
```bash
# Check full logs
kubectl logs -n todo-app <pod-name> --tail=100

# Test application locally first
docker run -p 8006:8006 \
  -e DATABASE_URL="sqlite+aiosqlite:///./test.db" \
  -e BETTER_AUTH_SECRET="dev-secret-key-32-characters-long" \
  todo-backend:latest

# Fix application code, rebuild image, reload into Minikube
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:latest ./backend
minikube image load todo-backend:latest
kubectl rollout restart deployment/backend-deployment -n todo-app
```

**Cause 3: Port Already in Use**

Error in logs: `Address already in use` or `Port 8006 is already allocated`

Solution:
```bash
# Check if multiple pods are trying to use same port (shouldn't happen in K8s)
kubectl get pods -n todo-app -o wide

# Check service configuration
kubectl get svc -n todo-app

# This is usually not an issue in Kubernetes, but if it occurs:
# Delete and recreate the deployment
kubectl delete deployment backend-deployment -n todo-app
helm upgrade todo-app ./k8s/helm/todo-app --reuse-values
```

**Cause 4: Health Check Failing**

Error in logs: `Liveness probe failed` or `Readiness probe failed`

Solution:
```bash
# Check health endpoint manually
kubectl port-forward -n todo-app svc/backend-service 8006:8006 &
curl http://localhost:8006/health

# If health endpoint doesn't exist, add it to application
# Or disable health checks temporarily
helm upgrade todo-app ./k8s/helm/todo-app \
  --set backend.probes.liveness.initialDelaySeconds=60 \
  --set backend.probes.readiness.initialDelaySeconds=30 \
  --reuse-values
```

---

### 5. Cannot Access Application

#### Symptom
Browser shows "Connection refused" or "This site can't be reached" when accessing `http://<minikube-ip>:30000`

#### Diagnosis
```bash
# Check Minikube IP
minikube ip

# Check service
kubectl get svc frontend-service -n todo-app

# Check endpoints
kubectl get endpoints frontend-service -n todo-app

# Check if pods are ready
kubectl get pods -n todo-app
```

#### Solutions

**Solution 1: Use Port-Forward Instead**
```bash
# Port-forward to localhost
kubectl port-forward -n todo-app svc/frontend-service 3000:3000

# Access at http://localhost:3000
```

**Solution 2: Check NodePort Configuration**
```bash
# Verify NodePort is configured
kubectl get svc frontend-service -n todo-app -o yaml | grep nodePort

# If missing, update service
helm upgrade todo-app ./k8s/helm/todo-app \
  --set frontend.service.type=NodePort \
  --set frontend.service.nodePort=30000 \
  --reuse-values
```

**Solution 3: Check Firewall**
```bash
# Windows: Allow port in firewall
New-NetFirewallRule -DisplayName "Minikube NodePort" -Direction Inbound -LocalPort 30000 -Protocol TCP -Action Allow

# Linux: Check iptables
sudo iptables -L -n | grep 30000

# macOS: Check if port is accessible
nc -zv $(minikube ip) 30000
```

**Solution 4: Restart Minikube Tunnel (if using)**
```bash
# Stop existing tunnel
pkill -f "minikube tunnel"

# Start new tunnel (requires sudo/admin)
minikube tunnel
```

---

### 6. Frontend Cannot Connect to Backend

#### Symptom
Browser console shows: `Failed to fetch` or `Network Error` when trying to login/create tasks

#### Diagnosis
```bash
# Check if backend is running
kubectl get pods -n todo-app -l app=backend

# Check backend service
kubectl get svc backend-service -n todo-app

# Test DNS resolution from frontend pod
kubectl exec -n todo-app deployment/frontend-deployment -- nslookup backend-service

# Test backend connectivity from frontend pod
kubectl exec -n todo-app deployment/frontend-deployment -- wget -qO- http://backend-service:8006/health
```

#### Solutions

**Solution 1: Check Environment Variable**
```bash
# Verify NEXT_PUBLIC_API_URL is set correctly
kubectl exec -n todo-app deployment/frontend-deployment -- env | grep NEXT_PUBLIC_API_URL

# Should be: http://backend-service:8006 (for internal communication)
# If wrong, update deployment
helm upgrade todo-app ./k8s/helm/todo-app \
  --set frontend.env.NEXT_PUBLIC_API_URL="http://backend-service:8006" \
  --reuse-values
```

**Solution 2: Check Backend Service Name**
```bash
# Verify service name
kubectl get svc -n todo-app

# Service should be named "backend-service"
# If different, update frontend environment variable to match
```

**Solution 3: Check Network Policies**
```bash
# Check if network policies are blocking traffic
kubectl get networkpolicies -n todo-app

# If policies exist and blocking, delete or update them
kubectl delete networkpolicy <policy-name> -n todo-app
```

**Solution 4: Check CORS Configuration**
```bash
# Check backend logs for CORS errors
kubectl logs -n todo-app -l app=backend | grep -i cors

# If CORS errors, update backend CORS configuration
# This should be handled in application code (backend/src/main.py)
```

---

### 7. Database Connection Errors

#### Symptom
Backend logs show: `OperationalError: unable to open database file` or `Connection refused`

#### Diagnosis
```bash
# Check backend logs
kubectl logs -n todo-app -l app=backend | grep -i database

# Check DATABASE_URL environment variable
kubectl exec -n todo-app deployment/backend-deployment -- env | grep DATABASE_URL

# Check if database file exists (for SQLite)
kubectl exec -n todo-app deployment/backend-deployment -- ls -la /app/
```

#### Solutions

**Solution 1: Verify DATABASE_URL**
```bash
# Check secret
kubectl get secret todo-app-secrets -n todo-app -o yaml

# Decode secret
kubectl get secret todo-app-secrets -n todo-app -o jsonpath='{.data.DATABASE_URL}' | base64 -d

# If incorrect, update
helm upgrade todo-app ./k8s/helm/todo-app \
  --set secrets.databaseUrl="sqlite+aiosqlite:///./test.db" \
  --reuse-values
```

**Solution 2: Check File Permissions (SQLite)**
```bash
# Check if app can write to database directory
kubectl exec -n todo-app deployment/backend-deployment -- touch /app/test.db
kubectl exec -n todo-app deployment/backend-deployment -- ls -la /app/test.db

# If permission denied, check Dockerfile USER directive
# Should be running as non-root user with write permissions
```

**Solution 3: Use PostgreSQL Instead**
```bash
# For production, use PostgreSQL instead of SQLite
# Deploy PostgreSQL to cluster
helm repo add bitnami https://charts.bitnami.com/bitnami
helm install postgresql bitnami/postgresql -n todo-app

# Get PostgreSQL password
export POSTGRES_PASSWORD=$(kubectl get secret --namespace todo-app postgresql -o jsonpath="{.data.postgres-password}" | base64 -d)

# Update application to use PostgreSQL
helm upgrade todo-app ./k8s/helm/todo-app \
  --set secrets.databaseUrl="postgresql://postgres:$POSTGRES_PASSWORD@postgresql:5432/tododb" \
  --reuse-values
```

---

### 8. Helm Install/Upgrade Fails

#### Symptom
```
Error: INSTALLATION FAILED: unable to build kubernetes objects from release manifest
```

#### Diagnosis
```bash
# Lint the chart
helm lint ./k8s/helm/todo-app

# Dry run to see what would be created
helm install todo-app ./k8s/helm/todo-app --dry-run --debug \
  --set secrets.databaseUrl="test" \
  --set secrets.authSecret="test"

# Check Helm version
helm version
```

#### Solutions

**Solution 1: Fix YAML Syntax Errors**
```bash
# Lint will show syntax errors
helm lint ./k8s/helm/todo-app

# Fix errors in template files
# Common issues: incorrect indentation, missing quotes, invalid field names
```

**Solution 2: Provide Required Values**
```bash
# Ensure all required values are provided
helm install todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --create-namespace \
  --set secrets.databaseUrl="sqlite+aiosqlite:///./test.db" \
  --set secrets.authSecret="dev-secret-key-32-characters-long"
```

**Solution 3: Delete Existing Release**
```bash
# If release exists in failed state
helm list -n todo-app

# Delete failed release
helm uninstall todo-app -n todo-app

# Reinstall
helm install todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --create-namespace \
  --set secrets.databaseUrl="sqlite+aiosqlite:///./test.db" \
  --set secrets.authSecret="dev-secret-key-32-characters-long"
```

**Solution 4: Update Helm**
```bash
# Check Helm version
helm version

# Update Helm (if old version)
# Windows: choco upgrade kubernetes-helm
# macOS: brew upgrade helm
# Linux: curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
```

---

### 9. High Resource Usage

#### Symptom
```bash
kubectl top pods -n todo-app
# NAME                                   CPU(cores)   MEMORY(bytes)
# backend-deployment-xxxxx-yyyyy         450m         480Mi  # Near limit!
```

#### Diagnosis
```bash
# Check resource limits
kubectl describe pod -n todo-app <pod-name> | grep -A 10 Limits

# Check node resources
kubectl top nodes

# Check pod events for OOMKilled
kubectl get events -n todo-app | grep OOMKilled
```

#### Solutions

**Solution 1: Increase Resource Limits**
```bash
helm upgrade todo-app ./k8s/helm/todo-app \
  --set backend.resources.limits.memory=1Gi \
  --set backend.resources.limits.cpu=1000m \
  --reuse-values
```

**Solution 2: Optimize Application**
```bash
# Check for memory leaks in application logs
kubectl logs -n todo-app -l app=backend | grep -i memory

# Profile application locally
# Fix memory leaks or inefficient code
# Rebuild and redeploy
```

**Solution 3: Increase Minikube Resources**
```bash
minikube delete
minikube start --driver=docker --cpus=4 --memory=8192
```

---

### 10. SSL/TLS Certificate Errors

#### Symptom
Browser shows: `NET::ERR_CERT_AUTHORITY_INVALID` or certificate warnings

#### Diagnosis
```bash
# Check if Ingress is configured with TLS
kubectl get ingress -n todo-app

# Check certificate
kubectl get secret -n todo-app | grep tls
```

#### Solutions

**Solution 1: Use HTTP for Local Development**
```bash
# Access via HTTP instead of HTTPS
# http://localhost:3000 or http://<minikube-ip>:30000
```

**Solution 2: Accept Self-Signed Certificate**
```bash
# In browser, click "Advanced" and "Proceed to site"
# Or add exception for localhost
```

**Solution 3: Install cert-manager (for production)**
```bash
# Install cert-manager
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml

# Create ClusterIssuer for Let's Encrypt
# Configure Ingress with TLS
```

---

## Performance Issues

### Slow Image Builds

**Issue**: Docker builds take too long

**Solutions**:
1. Use build cache: Don't use `--no-cache` unless necessary
2. Optimize .dockerignore: Exclude large unnecessary files
3. Order Dockerfile commands: Put frequently changing commands last
4. Use smaller base images: Alpine or slim variants

### Slow Pod Startup

**Issue**: Pods take too long to become ready

**Solutions**:
1. Reduce image size: Use multi-stage builds
2. Increase readiness probe initial delay: `--set backend.probes.readiness.initialDelaySeconds=30`
3. Optimize application startup: Lazy load dependencies
4. Use faster storage: SSD instead of HDD for Minikube

### Slow Application Response

**Issue**: Application is slow to respond

**Solutions**:
1. Check resource limits: Increase CPU/memory if constrained
2. Scale horizontally: Add more replicas
3. Optimize database queries: Add indexes, use connection pooling
4. Enable caching: Add Redis or in-memory cache

---

## Getting Help

### Collect Diagnostic Information

```bash
# Create diagnostic bundle
mkdir -p diagnostics
kubectl get all -n todo-app > diagnostics/resources.txt
kubectl describe pods -n todo-app > diagnostics/pods.txt
kubectl logs -n todo-app -l app=backend --tail=200 > diagnostics/backend-logs.txt
kubectl logs -n todo-app -l app=frontend --tail=200 > diagnostics/frontend-logs.txt
kubectl get events -n todo-app --sort-by='.lastTimestamp' > diagnostics/events.txt
helm list -n todo-app > diagnostics/helm-releases.txt
minikube logs > diagnostics/minikube-logs.txt

# Compress and share
tar -czf diagnostics.tar.gz diagnostics/
```

### Useful Resources

- **Kubernetes Documentation**: https://kubernetes.io/docs/
- **Minikube Documentation**: https://minikube.sigs.k8s.io/docs/
- **Helm Documentation**: https://helm.sh/docs/
- **Docker Documentation**: https://docs.docker.com/
- **Stack Overflow**: https://stackoverflow.com/questions/tagged/kubernetes

### Reset Everything

If all else fails, start fresh:

```bash
# Delete everything
helm uninstall todo-app -n todo-app
kubectl delete namespace todo-app
minikube delete

# Start over
minikube start --driver=docker --cpus=2 --memory=4096
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:latest ./backend
docker build -f k8s/dockerfiles/frontend.Dockerfile -t todo-frontend:latest ./frontend
minikube image load todo-backend:latest
minikube image load todo-frontend:latest
helm install todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --create-namespace \
  --set secrets.databaseUrl="sqlite+aiosqlite:///./test.db" \
  --set secrets.authSecret="dev-secret-key-32-characters-long"
```

---

## Prevention Tips

1. **Always test locally first**: Run containers with `docker run` before deploying to Kubernetes
2. **Use dry-run**: Test Helm installs with `--dry-run --debug`
3. **Check logs frequently**: Monitor logs during deployment
4. **Version your images**: Use specific tags, not `:latest`
5. **Document changes**: Keep track of configuration changes
6. **Backup data**: Export important data before major changes
7. **Test rollback**: Verify you can rollback to previous version
8. **Monitor resources**: Keep an eye on CPU/memory usage
9. **Keep tools updated**: Update Docker, Minikube, kubectl, Helm regularly
10. **Follow best practices**: Review Kubernetes and Helm best practices documentation
