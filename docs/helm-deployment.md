# Helm Deployment Guide

**Purpose**: Deploy the Todo-AI application to Minikube using Helm charts

**Target Audience**: Developers deploying the application to local Kubernetes

**Prerequisites**:
- Minikube cluster running (see `docs/kubernetes-setup.md`)
- Docker images built (see `docs/docker-build.md`)
- kubectl and Helm installed

---

## Overview

This guide walks through deploying the Todo-AI application to a local Minikube cluster using Helm charts. Helm provides a templated, repeatable deployment process with easy configuration management.

## Helm Chart Structure

```
k8s/helm/todo-app/
├── Chart.yaml              # Chart metadata
├── values.yaml             # Default configuration
├── values-dev.yaml         # Development overrides
├── templates/              # Kubernetes manifest templates
│   ├── _helpers.tpl        # Template helper functions
│   ├── namespace.yaml      # Namespace resource
│   ├── configmap.yaml      # Non-sensitive configuration
│   ├── secret.yaml         # Sensitive configuration
│   ├── backend-deployment.yaml    # Backend pods
│   ├── backend-service.yaml       # Backend networking
│   ├── frontend-deployment.yaml   # Frontend pods
│   ├── frontend-service.yaml      # Frontend networking
│   └── NOTES.txt           # Post-install instructions
└── README.md               # Chart documentation
```

---

## Quick Start

### 1. Prepare Minikube

```bash
# Ensure Minikube is running
minikube status

# If not running, start it
minikube start --driver=docker --cpus=2 --memory=4096

# Load Docker images into Minikube
minikube image load todo-backend:latest
minikube image load todo-frontend:latest

# Verify images are loaded
minikube image ls | grep todo
```

### 2. Install the Application

```bash
# From repository root
cd /path/to/Todo-App-Final

# Install with Helm
helm install todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --create-namespace \
  --set secrets.databaseUrl="sqlite+aiosqlite:///./test.db" \
  --set secrets.authSecret="dev-secret-key-32-characters-long"

# Expected output:
# NAME: todo-app
# LAST DEPLOYED: [timestamp]
# NAMESPACE: todo-app
# STATUS: deployed
# REVISION: 1
```

### 3. Verify Deployment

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

# Wait for pods to be ready
kubectl wait --for=condition=ready pod -l app=backend -n todo-app --timeout=120s
kubectl wait --for=condition=ready pod -l app=frontend -n todo-app --timeout=120s
```

### 4. Access the Application

```bash
# Get Minikube IP
minikube ip
# Example: 192.168.49.2

# Access via NodePort
# Open browser to: http://<minikube-ip>:30000
# Example: http://192.168.49.2:30000

# OR use port-forward (recommended for development)
kubectl port-forward -n todo-app svc/frontend-service 3000:3000
# Then open: http://localhost:3000
```

---

## Helm Chart Configuration

### Chart.yaml

Defines chart metadata:

```yaml
apiVersion: v2
name: todo-app
version: 1.0.0
appVersion: "3.0.0"
description: Todo-AI application with AI chatbot
type: application
keywords:
  - todo
  - ai
  - chatbot
  - kubernetes
maintainers:
  - name: Todo-AI Team
```

### values.yaml (Default Configuration)

The default values file contains all configurable parameters:

```yaml
# Backend configuration
backend:
  image: todo-backend:latest
  replicas: 1
  imagePullPolicy: IfNotPresent

  resources:
    requests:
      cpu: 250m
      memory: 256Mi
    limits:
      cpu: 500m
      memory: 512Mi

  probes:
    liveness:
      path: /health
      port: 8006
      initialDelaySeconds: 30
      periodSeconds: 10
    readiness:
      path: /ready
      port: 8006
      initialDelaySeconds: 10
      periodSeconds: 5

  service:
    type: ClusterIP
    port: 8006

# Frontend configuration
frontend:
  image: todo-frontend:latest
  replicas: 2
  imagePullPolicy: IfNotPresent

  resources:
    requests:
      cpu: 250m
      memory: 256Mi
    limits:
      cpu: 500m
      memory: 512Mi

  probes:
    liveness:
      path: /api/health
      port: 3000
      initialDelaySeconds: 20
      periodSeconds: 10
    readiness:
      path: /api/ready
      port: 3000
      initialDelaySeconds: 10
      periodSeconds: 5

  service:
    type: NodePort
    port: 3000
    nodePort: 30000

# Non-sensitive configuration
config:
  frontendUrl: "http://localhost:3000"
  environment: "development"
  logLevel: "info"

# Sensitive configuration (provide at install time)
secrets:
  databaseUrl: ""  # sqlite+aiosqlite:///./test.db
  authSecret: ""   # your-secret-key-here
  jwtAlgorithm: "HS256"
```

### values-dev.yaml (Development Overrides)

Override values for development:

```yaml
backend:
  replicas: 1
  imagePullPolicy: IfNotPresent

frontend:
  replicas: 1  # Single replica for faster development
  imagePullPolicy: IfNotPresent

config:
  environment: "development"
  logLevel: "debug"
```

---

## Installation Options

### Basic Installation

```bash
helm install todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --create-namespace \
  --set secrets.databaseUrl="sqlite+aiosqlite:///./test.db" \
  --set secrets.authSecret="dev-secret-key-32-characters-long"
```

### Installation with Development Values

```bash
helm install todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --create-namespace \
  -f ./k8s/helm/todo-app/values-dev.yaml \
  --set secrets.databaseUrl="sqlite+aiosqlite:///./test.db" \
  --set secrets.authSecret="dev-secret-key-32-characters-long"
```

### Installation with Custom Values File

Create a custom values file:

```bash
cat > custom-values.yaml <<EOF
secrets:
  databaseUrl: "sqlite+aiosqlite:///./test.db"
  authSecret: "my-secret-key-32-characters-long"

backend:
  replicas: 2

frontend:
  replicas: 3

config:
  logLevel: "debug"
EOF

# Install with custom values
helm install todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --create-namespace \
  -f custom-values.yaml
```

### Installation with Specific Image Tags

```bash
helm install todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --create-namespace \
  --set backend.image=todo-backend:v1.0.0 \
  --set frontend.image=todo-frontend:v1.0.0 \
  --set secrets.databaseUrl="sqlite+aiosqlite:///./test.db" \
  --set secrets.authSecret="dev-secret-key-32-characters-long"
```

---

## Helm Operations

### List Installed Releases

```bash
# List releases in all namespaces
helm list --all-namespaces

# List releases in specific namespace
helm list -n todo-app

# Expected output:
# NAME      NAMESPACE  REVISION  UPDATED                   STATUS    CHART           APP VERSION
# todo-app  todo-app   1         2026-02-16 15:30:00 UTC   deployed  todo-app-1.0.0  3.0.0
```

### Get Release Status

```bash
# Get release status
helm status todo-app -n todo-app

# Get release values
helm get values todo-app -n todo-app

# Get all release information
helm get all todo-app -n todo-app
```

### Upgrade Release

```bash
# Upgrade with new values
helm upgrade todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --set backend.replicas=2 \
  --set frontend.replicas=3 \
  --reuse-values

# Upgrade with new image versions
helm upgrade todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --set backend.image=todo-backend:v1.0.1 \
  --set frontend.image=todo-frontend:v1.0.1 \
  --reuse-values

# Watch rollout status
kubectl rollout status deployment/backend-deployment -n todo-app
kubectl rollout status deployment/frontend-deployment -n todo-app
```

### Rollback Release

```bash
# View release history
helm history todo-app -n todo-app

# Expected output:
# REVISION  UPDATED                   STATUS      CHART           APP VERSION  DESCRIPTION
# 1         2026-02-16 15:30:00 UTC   superseded  todo-app-1.0.0  3.0.0        Install complete
# 2         2026-02-16 16:00:00 UTC   deployed    todo-app-1.0.0  3.0.0        Upgrade complete

# Rollback to previous version
helm rollback todo-app -n todo-app

# Rollback to specific revision
helm rollback todo-app 1 -n todo-app

# Verify rollback
kubectl get pods -n todo-app
```

### Uninstall Release

```bash
# Uninstall release (keeps history)
helm uninstall todo-app -n todo-app

# Verify resources are deleted
kubectl get all -n todo-app
# Expected: No resources found

# Delete namespace (optional)
kubectl delete namespace todo-app
```

---

## Validation and Testing

### Pre-Installation Validation

```bash
# Lint the chart
helm lint ./k8s/helm/todo-app

# Expected output:
# ==> Linting ./k8s/helm/todo-app
# [INFO] Chart.yaml: icon is recommended
# 1 chart(s) linted, 0 chart(s) failed

# Dry run (simulate installation)
helm install todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --create-namespace \
  --dry-run --debug \
  --set secrets.databaseUrl="test" \
  --set secrets.authSecret="test"

# Template rendering (see generated YAML)
helm template todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --set secrets.databaseUrl="test" \
  --set secrets.authSecret="test" \
  > rendered-manifests.yaml
```

### Post-Installation Validation

```bash
# Check pod status
kubectl get pods -n todo-app

# Check pod logs
kubectl logs -n todo-app -l app=backend --tail=50
kubectl logs -n todo-app -l app=frontend --tail=50

# Check service endpoints
kubectl get endpoints -n todo-app

# Check events
kubectl get events -n todo-app --sort-by='.lastTimestamp'

# Test backend health
kubectl port-forward -n todo-app svc/backend-service 8006:8006 &
curl http://localhost:8006/health
# Expected: {"status":"healthy"}

# Test frontend health
kubectl port-forward -n todo-app svc/frontend-service 3000:3000 &
curl http://localhost:3000/api/health
# Expected: {"status":"ok"}
```

---

## Configuration Management

### Secrets Management

**IMPORTANT**: Never commit secrets to Git!

**Option 1: Command-line (Development)**
```bash
helm install todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --create-namespace \
  --set secrets.databaseUrl="sqlite+aiosqlite:///./test.db" \
  --set secrets.authSecret="dev-secret-key-32-characters-long"
```

**Option 2: Values File (Not committed)**
```bash
# Create secrets file (add to .gitignore)
cat > secrets.yaml <<EOF
secrets:
  databaseUrl: "sqlite+aiosqlite:///./test.db"
  authSecret: "dev-secret-key-32-characters-long"
EOF

# Install with secrets file
helm install todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --create-namespace \
  -f secrets.yaml
```

**Option 3: Environment Variables**
```bash
export DATABASE_URL="sqlite+aiosqlite:///./test.db"
export AUTH_SECRET="dev-secret-key-32-characters-long"

helm install todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --create-namespace \
  --set secrets.databaseUrl="$DATABASE_URL" \
  --set secrets.authSecret="$AUTH_SECRET"
```

**Option 4: External Secrets (Production)**
For production, use external secret management:
- Kubernetes External Secrets Operator
- HashiCorp Vault
- AWS Secrets Manager
- Azure Key Vault
- Google Secret Manager

### ConfigMap Updates

```bash
# Update non-sensitive configuration
helm upgrade todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --set config.logLevel="debug" \
  --reuse-values

# Restart pods to pick up new config
kubectl rollout restart deployment/backend-deployment -n todo-app
kubectl rollout restart deployment/frontend-deployment -n todo-app
```

---

## Scaling

### Manual Scaling

```bash
# Scale backend
helm upgrade todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --set backend.replicas=2 \
  --reuse-values

# Scale frontend
helm upgrade todo-app ./k8s/helm/todo-app \
  --namespace todo-app \
  --set frontend.replicas=3 \
  --reuse-values

# Verify scaling
kubectl get pods -n todo-app
```

### Direct kubectl Scaling (Temporary)

```bash
# Scale without Helm (temporary - will be overwritten on next Helm upgrade)
kubectl scale deployment backend-deployment -n todo-app --replicas=2
kubectl scale deployment frontend-deployment -n todo-app --replicas=3

# Verify
kubectl get deployment -n todo-app
```

---

## Monitoring

### Resource Usage

```bash
# Enable metrics-server addon
minikube addons enable metrics-server

# Wait for metrics to be available (1-2 minutes)
sleep 120

# Check pod resource usage
kubectl top pods -n todo-app

# Expected output:
# NAME                                   CPU(cores)   MEMORY(bytes)
# backend-deployment-xxxxx-yyyyy         50m          180Mi
# frontend-deployment-xxxxx-yyyyy        30m          150Mi
# frontend-deployment-xxxxx-zzzzz        30m          150Mi

# Check node resource usage
kubectl top nodes
```

### Logs

```bash
# Follow backend logs
kubectl logs -n todo-app -l app=backend -f

# Follow frontend logs
kubectl logs -n todo-app -l app=frontend -f

# Get logs from specific pod
kubectl logs -n todo-app <pod-name>

# Get previous pod logs (if pod restarted)
kubectl logs -n todo-app <pod-name> --previous
```

### Events

```bash
# Watch events in real-time
kubectl get events -n todo-app --watch

# Get recent events
kubectl get events -n todo-app --sort-by='.lastTimestamp' | tail -20

# Get warning events only
kubectl get events -n todo-app --field-selector type=Warning
```

---

## Troubleshooting

### Pods Not Starting

**Symptom**: Pods stuck in Pending or ImagePullBackOff

**Diagnosis**:
```bash
kubectl describe pod -n todo-app <pod-name>
kubectl get events -n todo-app
```

**Common Solutions**:
1. **Image not loaded**: `minikube image load todo-backend:latest`
2. **Insufficient resources**: Increase Minikube memory/CPU
3. **Image pull policy**: Set `imagePullPolicy: IfNotPresent` in values.yaml

### Application Not Accessible

**Symptom**: Cannot access application via browser

**Diagnosis**:
```bash
kubectl get svc -n todo-app
kubectl get endpoints -n todo-app
kubectl get pods -n todo-app
```

**Common Solutions**:
1. **Pods not ready**: Wait for readiness probes to pass
2. **Service misconfigured**: Check service selector matches pod labels
3. **Use port-forward**: `kubectl port-forward -n todo-app svc/frontend-service 3000:3000`

### Backend Connection Errors

**Symptom**: Frontend cannot connect to backend

**Diagnosis**:
```bash
kubectl exec -n todo-app deployment/frontend-deployment -- nslookup backend-service
kubectl exec -n todo-app deployment/frontend-deployment -- wget -qO- http://backend-service:8006/health
```

**Common Solutions**:
1. **DNS not working**: Verify CoreDNS is running: `kubectl get pods -n kube-system`
2. **Service name wrong**: Use `backend-service` (not `backend-service.todo-app`)
3. **Backend not ready**: Check backend pod logs

### Helm Install Fails

**Symptom**: `helm install` command fails

**Diagnosis**:
```bash
helm lint ./k8s/helm/todo-app
helm install todo-app ./k8s/helm/todo-app --dry-run --debug
```

**Common Solutions**:
1. **Missing required values**: Provide secrets via `--set`
2. **Invalid YAML**: Run `helm lint` to check syntax
3. **Namespace already exists**: Remove `--create-namespace` flag

---

## Best Practices

### 1. Use Values Files for Environments

```bash
# Development
helm install todo-app ./k8s/helm/todo-app -f values-dev.yaml

# Staging
helm install todo-app ./k8s/helm/todo-app -f values-staging.yaml

# Production
helm install todo-app ./k8s/helm/todo-app -f values-prod.yaml
```

### 2. Version Your Images

```bash
# Don't use :latest in production
helm install todo-app ./k8s/helm/todo-app \
  --set backend.image=todo-backend:v1.0.0 \
  --set frontend.image=todo-frontend:v1.0.0
```

### 3. Test Before Deploying

```bash
# Always lint and dry-run first
helm lint ./k8s/helm/todo-app
helm install todo-app ./k8s/helm/todo-app --dry-run --debug
```

### 4. Use Namespaces

```bash
# Isolate environments with namespaces
helm install todo-app-dev ./k8s/helm/todo-app -n dev
helm install todo-app-staging ./k8s/helm/todo-app -n staging
```

### 5. Monitor Rollouts

```bash
# Always watch rollout status after upgrade
helm upgrade todo-app ./k8s/helm/todo-app
kubectl rollout status deployment/backend-deployment -n todo-app
kubectl rollout status deployment/frontend-deployment -n todo-app
```

---

## Next Steps

After successful deployment:

1. **Verify all features**: Test authentication, task CRUD, AI chatbot
2. **Monitor resources**: Use `kubectl top` to check resource usage
3. **Test scaling**: Scale replicas up and down
4. **Test failure recovery**: Delete pods and verify auto-restart
5. **Review logs**: Check for errors or warnings
6. **Document issues**: Add to `docs/troubleshooting.md`

---

## Additional Resources

- **Helm Documentation**: https://helm.sh/docs/
- **Helm Best Practices**: https://helm.sh/docs/chart_best_practices/
- **Kubernetes Documentation**: https://kubernetes.io/docs/
- **Minikube Documentation**: https://minikube.sigs.k8s.io/docs/

---

## Deployment Checklist

Before deploying to production:

- [ ] All secrets are externalized (not in values.yaml)
- [ ] Image tags are specific versions (not :latest)
- [ ] Resource limits are defined for all pods
- [ ] Health probes are configured and tested
- [ ] Monitoring and logging are set up
- [ ] Backup and disaster recovery plan exists
- [ ] Rollback procedure is documented and tested
- [ ] Security scanning is performed on images
- [ ] Network policies are configured (if needed)
- [ ] RBAC is configured appropriately
