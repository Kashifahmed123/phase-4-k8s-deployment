# Quickstart: Deploy Todo-AI to Local Kubernetes

**Feature**: Phase IV - Local Kubernetes Deployment & Orchestration
**Date**: 2026-02-16
**Estimated Time**: 30-45 minutes

## Prerequisites

### Required Software

1. **Docker Desktop** (24.0+)
   - Windows: https://docs.docker.com/desktop/install/windows-install/
   - macOS: https://docs.docker.com/desktop/install/mac-install/
   - Linux: https://docs.docker.com/desktop/install/linux-install/

2. **Minikube** (1.32+)
   ```bash
   # Windows (PowerShell)
   choco install minikube

   # macOS
   brew install minikube

   # Linux
   curl -LO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
   sudo install minikube-linux-amd64 /usr/local/bin/minikube
   ```

3. **kubectl** (1.28+)
   ```bash
   # Windows (PowerShell)
   choco install kubernetes-cli

   # macOS
   brew install kubectl

   # Linux
   curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
   sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
   ```

4. **Helm** (3.x)
   ```bash
   # Windows (PowerShell)
   choco install kubernetes-helm

   # macOS
   brew install helm

   # Linux
   curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
   ```

### System Requirements

- **CPU**: 2 cores minimum, 4 cores recommended
- **RAM**: 4GB minimum, 8GB recommended
- **Disk**: 20GB free space
- **OS**: Windows 10/11, macOS 11+, or Linux

### Verify Installation

```bash
# Check Docker
docker --version
# Expected: Docker version 24.0.0 or higher

# Check Minikube
minikube version
# Expected: minikube version: v1.32.0 or higher

# Check kubectl
kubectl version --client
# Expected: Client Version: v1.28.0 or higher

# Check Helm
helm version
# Expected: version.BuildInfo{Version:"v3.x.x"}
```

## Step 1: Start Minikube Cluster

### Start Cluster

```bash
# Start Minikube with Docker driver
minikube start \
  --driver=docker \
  --cpus=2 \
  --memory=4096 \
  --kubernetes-version=v1.28.0

# Expected output:
# 😄  minikube v1.32.0 on Windows 11
# ✨  Using the docker driver based on user configuration
# 👍  Starting control plane node minikube in cluster minikube
# 🚜  Pulling base image ...
# 🔥  Creating docker container (CPUs=2, Memory=4096MB) ...
# 🐳  Preparing Kubernetes v1.28.0 on Docker 24.0.7 ...
# 🔗  Configuring bridge CNI (Container Networking Interface) ...
# 🔎  Verifying Kubernetes components...
# 🌟  Enabled addons: storage-provisioner, default-storageclass
# 🏄  Done! kubectl is now configured to use "minikube" cluster
```

### Verify Cluster

```bash
# Check cluster status
minikube status
# Expected:
# minikube
# type: Control Plane
# host: Running
# kubelet: Running
# apiserver: Running
# kubeconfig: Configured

# Check nodes
kubectl get nodes
# Expected:
# NAME       STATUS   ROLES           AGE   VERSION
# minikube   Ready    control-plane   1m    v1.28.0
```

## Step 2: Build Docker Images

### Navigate to Project Root

```bash
cd /path/to/Todo-App-Final
```

### Build Backend Image

```bash
# Build backend Docker image
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:latest ./backend

# Expected output:
# [+] Building 120.5s (15/15) FINISHED
# => [internal] load build definition from backend.Dockerfile
# => => transferring dockerfile: 1.2kB
# ...
# => => naming to docker.io/library/todo-backend:latest

# Verify image
docker images | grep todo-backend
# Expected:
# todo-backend   latest   abc123def456   1 minute ago   280MB
```

### Build Frontend Image

```bash
# Build frontend Docker image
docker build -f k8s/dockerfiles/frontend.Dockerfile -t todo-frontend:latest ./frontend

# Expected output:
# [+] Building 180.3s (18/18) FINISHED
# => [internal] load build definition from frontend.Dockerfile
# ...
# => => naming to docker.io/library/todo-frontend:latest

# Verify image
docker images | grep todo-frontend
# Expected:
# todo-frontend   latest   def456ghi789   2 minutes ago   450MB
```

### Load Images into Minikube

```bash
# Load backend image
minikube image load todo-backend:latest
# Expected: Successfully loaded image todo-backend:latest

# Load frontend image
minikube image load todo-frontend:latest
# Expected: Successfully loaded image todo-frontend:latest

# Verify images in Minikube
minikube image ls | grep todo
# Expected:
# docker.io/library/todo-backend:latest
# docker.io/library/todo-frontend:latest
```

## Step 3: Deploy with Helm

### Create Namespace

```bash
# Create todo-app namespace
kubectl create namespace todo-app

# Verify namespace
kubectl get namespaces
# Expected: todo-app should be in the list
```

### Install Helm Chart

```bash
# Install with default values
helm install todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --set secrets.databaseUrl="sqlite+aiosqlite:///./test.db" \
  --set secrets.authSecret="dev-secret-key-32-characters-long"

# Expected output:
# NAME: todo-app
# LAST DEPLOYED: [timestamp]
# NAMESPACE: todo-app
# STATUS: deployed
# REVISION: 1
# NOTES:
# Thank you for installing todo-app!
#
# Your release is named todo-app.
#
# To access the application:
#   export NODE_PORT=$(kubectl get --namespace todo-app -o jsonpath="{.spec.ports[0].nodePort}" services frontend-service)
#   export NODE_IP=$(minikube ip)
#   echo http://$NODE_IP:$NODE_PORT
```

### Verify Deployment

```bash
# Check all resources
kubectl get all -n todo-app

# Expected output:
# NAME                                      READY   STATUS    RESTARTS   AGE
# pod/backend-deployment-xxxxx-yyyyy        1/1     Running   0          30s
# pod/frontend-deployment-xxxxx-yyyyy       1/1     Running   0          30s
# pod/frontend-deployment-xxxxx-zzzzz       1/1     Running   0          30s
#
# NAME                       TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)          AGE
# service/backend-service    ClusterIP   10.96.xxx.xxx   <none>        8006/TCP         30s
# service/frontend-service   NodePort    10.96.xxx.xxx   <none>        3000:30000/TCP   30s
#
# NAME                                  READY   UP-TO-DATE   AVAILABLE   AGE
# deployment.apps/backend-deployment    1/1     1            1           30s
# deployment.apps/frontend-deployment   2/2     2            2           30s

# Check pod logs
kubectl logs -n todo-app deployment/backend-deployment
# Expected: Uvicorn running on http://0.0.0.0:8006

kubectl logs -n todo-app deployment/frontend-deployment
# Expected: ready - started server on 0.0.0.0:3000
```

## Step 4: Access the Application

### Get Minikube IP

```bash
# Get Minikube IP address
minikube ip
# Expected: 192.168.49.2 (or similar)
```

### Access Frontend

```bash
# Option 1: Direct access via NodePort
# Open browser to: http://<minikube-ip>:30000
# Example: http://192.168.49.2:30000

# Option 2: Port forwarding (recommended for development)
kubectl port-forward -n todo-app svc/frontend-service 3000:3000

# Then open browser to: http://localhost:3000
```

### Test Backend Health

```bash
# Port forward backend service
kubectl port-forward -n todo-app svc/backend-service 8006:8006

# In another terminal, test health endpoint
curl http://localhost:8006/health
# Expected: {"status":"healthy"}

curl http://localhost:8006/
# Expected: {"message":"Todo-AI Phase III API","version":"3.0.0","status":"operational"}
```

## Step 5: Verify Phase III Features

### Test Authentication

1. Open http://localhost:3000 in browser
2. Click "Register" and create a new account
3. Login with your credentials
4. Verify JWT token is stored in localStorage

### Test Task Management

1. Click "Add New Task"
2. Create a task: "Test Kubernetes deployment"
3. Verify task appears in the list
4. Mark task as complete
5. Delete the task

### Test AI Chatbot

1. Click the floating chat button (bottom-right)
2. Type: "add a task to test AI"
3. Verify AI creates the task
4. Type: "show my tasks"
5. Verify AI lists all tasks
6. Type: "complete task 1"
7. Verify AI marks task as complete

## Step 6: Monitor and Debug

### Check Pod Status

```bash
# Get pod status
kubectl get pods -n todo-app

# Describe pod for details
kubectl describe pod -n todo-app <pod-name>

# Check pod events
kubectl get events -n todo-app --sort-by='.lastTimestamp'
```

### View Logs

```bash
# Backend logs
kubectl logs -n todo-app -l app=backend --tail=50

# Frontend logs
kubectl logs -n todo-app -l app=frontend --tail=50

# Follow logs in real-time
kubectl logs -n todo-app -l app=backend -f
```

### Check Resource Usage

```bash
# Enable metrics-server addon
minikube addons enable metrics-server

# Wait 1-2 minutes for metrics to be available

# Check pod resource usage
kubectl top pods -n todo-app

# Expected output:
# NAME                                   CPU(cores)   MEMORY(bytes)
# backend-deployment-xxxxx-yyyyy         50m          180Mi
# frontend-deployment-xxxxx-yyyyy        30m          150Mi
# frontend-deployment-xxxxx-zzzzz        30m          150Mi
```

### Test Load Balancing

```bash
# Watch pod logs to see which pod handles requests
kubectl logs -n todo-app -l app=frontend -f

# In another terminal, make multiple requests
for i in {1..10}; do
  curl -s http://$(minikube ip):30000 > /dev/null
  echo "Request $i sent"
done

# Observe logs showing requests distributed across frontend pods
```

## Step 7: Update and Rollback

### Update Application

```bash
# Rebuild images with changes
docker build -f k8s/dockerfiles/backend.Dockerfile -t todo-backend:v1.0.1 ./backend
minikube image load todo-backend:v1.0.1

# Upgrade Helm release
helm upgrade todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --set backend.image=todo-backend:v1.0.1 \
  --reuse-values

# Watch rollout
kubectl rollout status deployment/backend-deployment -n todo-app
```

### Rollback if Needed

```bash
# Check release history
helm history todo-app -n todo-app

# Rollback to previous version
helm rollback todo-app -n todo-app

# Verify rollback
kubectl get pods -n todo-app
```

## Step 8: Cleanup

### Delete Helm Release

```bash
# Uninstall Helm release
helm uninstall todo-app -n todo-app

# Verify resources deleted
kubectl get all -n todo-app
# Expected: No resources found
```

### Delete Namespace

```bash
# Delete namespace
kubectl delete namespace todo-app

# Verify deletion
kubectl get namespaces
# Expected: todo-app should not be in the list
```

### Stop Minikube

```bash
# Stop Minikube (preserves state)
minikube stop

# Or delete Minikube (clean slate)
minikube delete
```

## Troubleshooting

### Pods Not Starting

**Symptom**: Pods stuck in "Pending" or "ImagePullBackOff"

**Solution**:
```bash
# Check pod events
kubectl describe pod -n todo-app <pod-name>

# Common issues:
# 1. Image not loaded: minikube image load <image>
# 2. Insufficient resources: minikube start --memory=8192
# 3. Image pull policy: Set imagePullPolicy: IfNotPresent
```

### Cannot Access Application

**Symptom**: Browser shows "Connection refused" or timeout

**Solution**:
```bash
# Check service endpoints
kubectl get endpoints -n todo-app

# Verify pods are ready
kubectl get pods -n todo-app

# Use port-forward instead of NodePort
kubectl port-forward -n todo-app svc/frontend-service 3000:3000
```

### Backend Cannot Connect to Database

**Symptom**: Backend logs show database connection errors

**Solution**:
```bash
# Check secret is created
kubectl get secret todo-app-secrets -n todo-app

# Verify environment variables
kubectl exec -n todo-app deployment/backend-deployment -- env | grep DATABASE

# Check database file permissions (SQLite)
kubectl exec -n todo-app deployment/backend-deployment -- ls -la /app/
```

### Frontend Cannot Reach Backend

**Symptom**: Frontend shows API errors in browser console

**Solution**:
```bash
# Check backend service DNS
kubectl exec -n todo-app deployment/frontend-deployment -- nslookup backend-service

# Verify backend is healthy
kubectl exec -n todo-app deployment/frontend-deployment -- wget -qO- http://backend-service:8006/health

# Check environment variable
kubectl exec -n todo-app deployment/frontend-deployment -- env | grep NEXT_PUBLIC_API_URL
```

## Next Steps

1. **Explore Helm**: Try different values files (values-dev.yaml)
2. **Scale Services**: Increase replica counts and observe load balancing
3. **Monitor Resources**: Use `kubectl top` to track resource usage
4. **Test Resilience**: Kill pods and watch Kubernetes restart them
5. **Prepare for Phase V**: Plan migration to cloud Kubernetes (AKS/GKE)

## Additional Resources

- **Kubernetes Documentation**: https://kubernetes.io/docs/
- **Helm Documentation**: https://helm.sh/docs/
- **Minikube Documentation**: https://minikube.sigs.k8s.io/docs/
- **Docker Documentation**: https://docs.docker.com/

## Support

For issues or questions:
1. Check pod logs: `kubectl logs -n todo-app <pod-name>`
2. Check events: `kubectl get events -n todo-app`
3. Review troubleshooting section above
4. Consult Kubernetes documentation
