# Kubernetes Setup Guide

**Purpose**: Install and configure Kubernetes tools for local development with Minikube

**Target Audience**: Developers setting up Phase IV deployment environment

**Prerequisites**: Docker Desktop installed and running

---

## Overview

This guide walks through installing the required Kubernetes tools for deploying the Todo-AI application to a local Minikube cluster. All tools are required for Phase IV deployment.

## Required Tools

1. **Minikube** (1.32+): Local Kubernetes cluster
2. **kubectl** (1.28+): Kubernetes command-line tool
3. **Helm** (3.x): Kubernetes package manager
4. **Docker** (24.0+): Container runtime (prerequisite)

---

## Installation Instructions

### Windows Installation

#### 1. Install Minikube

**Using Chocolatey** (Recommended):
```powershell
choco install minikube
```

**Using Direct Download**:
1. Download the latest Minikube installer from: https://minikube.sigs.k8s.io/docs/start/
2. Run the installer: `minikube-installer.exe`
3. Add to PATH if not done automatically

**Verify Installation**:
```powershell
minikube version
# Expected: minikube version: v1.32.0 or higher
```

#### 2. Install kubectl

**Using Chocolatey**:
```powershell
choco install kubernetes-cli
```

**Using Direct Download**:
1. Download kubectl from: https://kubernetes.io/docs/tasks/tools/install-kubectl-windows/
2. Place `kubectl.exe` in a directory in your PATH
3. Verify: `kubectl version --client`

**Verify Installation**:
```powershell
kubectl version --client
# Expected: Client Version: v1.28.0 or higher
```

#### 3. Install Helm

**Using Chocolatey**:
```powershell
choco install kubernetes-helm
```

**Using Direct Download**:
1. Download Helm from: https://github.com/helm/helm/releases
2. Extract and add to PATH
3. Verify: `helm version`

**Verify Installation**:
```powershell
helm version
# Expected: version.BuildInfo{Version:"v3.x.x"}
```

---

### macOS Installation

#### 1. Install Minikube

**Using Homebrew** (Recommended):
```bash
brew install minikube
```

**Verify Installation**:
```bash
minikube version
# Expected: minikube version: v1.32.0 or higher
```

#### 2. Install kubectl

**Using Homebrew**:
```bash
brew install kubectl
```

**Verify Installation**:
```bash
kubectl version --client
# Expected: Client Version: v1.28.0 or higher
```

#### 3. Install Helm

**Using Homebrew**:
```bash
brew install helm
```

**Verify Installation**:
```bash
helm version
# Expected: version.BuildInfo{Version:"v3.x.x"}
```

---

### Linux Installation

#### 1. Install Minikube

**Using curl**:
```bash
curl -LO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
sudo install minikube-linux-amd64 /usr/local/bin/minikube
```

**Verify Installation**:
```bash
minikube version
# Expected: minikube version: v1.32.0 or higher
```

#### 2. Install kubectl

**Using curl**:
```bash
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
```

**Verify Installation**:
```bash
kubectl version --client
# Expected: Client Version: v1.28.0 or higher
```

#### 3. Install Helm

**Using script**:
```bash
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
```

**Verify Installation**:
```bash
helm version
# Expected: version.BuildInfo{Version:"v3.x.x"}
```

---

## Minikube Configuration

### Start Minikube Cluster

**Recommended Configuration** (4GB RAM, 2 CPUs):
```bash
minikube start \
  --driver=docker \
  --cpus=2 \
  --memory=4096 \
  --kubernetes-version=v1.28.0
```

**For Development** (8GB RAM, 4 CPUs - if available):
```bash
minikube start \
  --driver=docker \
  --cpus=4 \
  --memory=8192 \
  --kubernetes-version=v1.28.0
```

**Expected Output**:
```
😄  minikube v1.32.0 on Windows 11
✨  Using the docker driver based on user configuration
👍  Starting control plane node minikube in cluster minikube
🚜  Pulling base image ...
🔥  Creating docker container (CPUs=2, Memory=4096MB) ...
🐳  Preparing Kubernetes v1.28.0 on Docker 24.0.7 ...
🔗  Configuring bridge CNI (Container Networking Interface) ...
🔎  Verifying Kubernetes components...
🌟  Enabled addons: storage-provisioner, default-storageclass
🏄  Done! kubectl is now configured to use "minikube" cluster
```

### Verify Cluster Status

```bash
# Check Minikube status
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

# Check cluster info
kubectl cluster-info
# Expected: Kubernetes control plane is running at https://...
```

### Enable Useful Addons

```bash
# Enable metrics server (for kubectl top)
minikube addons enable metrics-server

# Enable dashboard (optional)
minikube addons enable dashboard

# List all addons
minikube addons list
```

---

## Configuration Files

### kubectl Configuration

kubectl automatically configures itself to use the Minikube cluster. Configuration is stored in:
- **Windows**: `%USERPROFILE%\.kube\config`
- **macOS/Linux**: `~/.kube/config`

**View current context**:
```bash
kubectl config current-context
# Expected: minikube
```

**View cluster info**:
```bash
kubectl config view
```

### Helm Configuration

Helm uses the same kubectl configuration. No additional setup required.

**Verify Helm can access cluster**:
```bash
helm list --all-namespaces
# Expected: (empty list if no releases installed)
```

---

## Troubleshooting

### Minikube Won't Start

**Issue**: Minikube fails to start with driver errors

**Solution**:
```bash
# Delete existing cluster
minikube delete

# Start with explicit driver
minikube start --driver=docker --force

# If Docker driver fails, try hyperv (Windows) or virtualbox
minikube start --driver=hyperv  # Windows
minikube start --driver=virtualbox  # Cross-platform
```

### kubectl Cannot Connect

**Issue**: `kubectl` commands fail with connection errors

**Solution**:
```bash
# Verify Minikube is running
minikube status

# Update kubectl config
minikube update-context

# Restart Minikube
minikube stop
minikube start
```

### Insufficient Resources

**Issue**: Minikube fails due to insufficient memory/CPU

**Solution**:
```bash
# Check current resource allocation
minikube config view

# Increase resources
minikube delete
minikube start --cpus=4 --memory=8192

# Or reduce if system has limited resources
minikube start --cpus=2 --memory=2048
```

### Port Conflicts

**Issue**: Minikube ports conflict with existing services

**Solution**:
```bash
# Check what's using the port
netstat -ano | findstr :8443  # Windows
lsof -i :8443  # macOS/Linux

# Stop conflicting service or use different port
minikube start --apiserver-port=8444
```

---

## Useful Commands

### Cluster Management

```bash
# Start cluster
minikube start

# Stop cluster (preserves state)
minikube stop

# Delete cluster (clean slate)
minikube delete

# Get cluster IP
minikube ip

# SSH into Minikube VM
minikube ssh

# View Minikube logs
minikube logs
```

### kubectl Basics

```bash
# Get cluster info
kubectl cluster-info

# Get nodes
kubectl get nodes

# Get all resources in all namespaces
kubectl get all --all-namespaces

# Describe a resource
kubectl describe node minikube

# Get events
kubectl get events --all-namespaces --sort-by='.lastTimestamp'
```

### Helm Basics

```bash
# List installed releases
helm list --all-namespaces

# Search for charts
helm search hub <keyword>

# Show chart values
helm show values <chart>

# Install a chart
helm install <release-name> <chart>

# Upgrade a release
helm upgrade <release-name> <chart>

# Uninstall a release
helm uninstall <release-name>
```

---

## Next Steps

After completing this setup:

1. **Verify all tools are installed**: Run all verification commands above
2. **Start Minikube cluster**: `minikube start --driver=docker --cpus=2 --memory=4096`
3. **Proceed to Docker build guide**: See `docs/docker-build.md`
4. **Build application images**: Follow instructions in `docs/docker-build.md`
5. **Deploy to Minikube**: Follow instructions in `docs/helm-deployment.md`

---

## System Requirements

**Minimum**:
- CPU: 2 cores
- RAM: 4GB
- Disk: 20GB free space
- OS: Windows 10/11, macOS 11+, or Linux

**Recommended**:
- CPU: 4 cores
- RAM: 8GB
- Disk: 40GB free space
- SSD for better performance

---

## Additional Resources

- **Minikube Documentation**: https://minikube.sigs.k8s.io/docs/
- **kubectl Documentation**: https://kubernetes.io/docs/reference/kubectl/
- **Helm Documentation**: https://helm.sh/docs/
- **Kubernetes Documentation**: https://kubernetes.io/docs/

---

## Support

For issues specific to this project:
1. Check `docs/troubleshooting.md` for common problems
2. Review Minikube logs: `minikube logs`
3. Check cluster events: `kubectl get events --all-namespaces`
4. Consult official documentation links above
