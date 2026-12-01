# ContosoUniversity – Deployment Guide

## Overview

This guide covers the complete deployment process for the **ContosoUniversity** ASP.NET Core 6.0 MVC application to **Azure Kubernetes Service (AKS)**. The application has been migrated from ASP.NET MVC 5 / .NET Framework 4.7 (Windows-only) to ASP.NET Core 6.0 (Linux-compatible), enabling deployment to Linux AKS node pools.

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Project Structure](#project-structure)
3. [Local Development with Docker Compose](#local-development-with-docker-compose)
4. [Build and Push Docker Image](#build-and-push-docker-image)
5. [Azure AKS Prerequisites](#azure-aks-prerequisites)
6. [AKS Cluster Setup](#aks-cluster-setup)
7. [Kubernetes Deployment Walkthrough](#kubernetes-deployment-walkthrough)
8. [Configuration Management](#configuration-management)
9. [AKS Scaling and Management](#aks-scaling-and-management)
10. [Troubleshooting](#troubleshooting)
11. [Security Considerations](#security-considerations)
12. [.NET-Specific Notes](#net-specific-notes)

---

## Prerequisites

### Local Development
- **Docker Desktop** 20.10+ (with Linux containers enabled)
- **Docker Compose** v2.0+
- **.NET 6.0 SDK** (for local development without Docker)
- **Azure CLI** 2.40+ (`az --version`)
- **kubectl** 1.25+ (`kubectl version --client`)

### Azure Requirements
- Active **Azure Subscription**
- **Azure Container Registry (ACR)** or Docker Hub account
- **Azure Kubernetes Service (AKS)** cluster (Linux node pool)
- **Azure Application Gateway Ingress Controller (AGIC)** installed on AKS

---

## Project Structure

```
Compdotnetmssql/
├── ContosoUniversity/          # ASP.NET Core 6.0 application
│   ├── Controllers/            # MVC Controllers (Home, Students, Course, Instructor, Health)
│   ├── DAL/                    # Data Access Layer (EF Core DbContext, Interceptors)
│   ├── Models/                 # Entity models (Student, Course, Instructor, etc.)
│   ├── Views/                  # Razor views
│   ├── ViewModels/             # View model classes
│   ├── appsettings.json        # Application configuration
│   ├── Program.cs              # Application entry point
│   ├── ContosoUniversity.csproj
│   └── Dockerfile              # Multi-stage Docker build
├── docker-compose.yml          # Local development compose file
├── kubernetes/
│   ├── namespace.yaml          # Kubernetes namespace
│   ├── deployment.yaml         # Kubernetes deployment
│   ├── service.yaml            # Kubernetes ClusterIP service
│   └── ingress.yaml            # Azure Application Gateway ingress
├── scripts/
│   ├── build-push.sh           # Linux/macOS build & push script
│   ├── build-push.bat          # Windows build & push script
│   ├── deploy-image.sh         # Linux/macOS AKS deployment script
│   └── deploy-image.bat        # Windows AKS deployment script
└── docs/
    └── DEPLOYMENT.md           # This file
```

---

## Local Development with Docker Compose

### 1. Configure Environment Variables

Create a `.env` file in the `Compdotnetmssql/` directory:

```env
SCHOOL_CONTEXT_CONNECTION_STRING=Server=<your-sql-server>;Database=ContosoUniversity;User Id=<user>;Password=<password>;TrustServerCertificate=True;
```

### 2. Build and Start the Application

```bash
# From the Compdotnetmssql/ directory
docker-compose up --build
```

### 3. Access the Application

- **Application**: http://localhost:8080
- **Health Check**: http://localhost:8080/health

### 4. Stop the Application

```bash
docker-compose down
```

---

## Build and Push Docker Image

### Linux/macOS

```bash
# Make the script executable
chmod +x scripts/build-push.sh

# Run from the Compdotnetmssql/ directory
./scripts/build-push.sh
```

The script will prompt you to:
1. Enter an image tag (default: `latest`)
2. Select registry type (Azure ACR or Docker Hub)
3. Provide registry credentials

### Windows

```cmd
# Run from the Compdotnetmssql\ directory
scripts\build-push.bat
```

### Manual Build

```bash
# Build the image
docker build -f ContosoUniversity/Dockerfile -t contosouniversity:latest .

# Tag for ACR
docker tag contosouniversity:latest <acr-name>.azurecr.io/contosouniversity:latest

# Push to ACR
az acr login --name <acr-name>
docker push <acr-name>.azurecr.io/contosouniversity:latest
```

---

## Azure AKS Prerequisites

### 1. Install Azure CLI

```bash
# macOS
brew install azure-cli

# Linux
curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash

# Windows (PowerShell)
Invoke-WebRequest -Uri https://aka.ms/installazurecliwindows -OutFile .\AzureCLI.msi
Start-Process msiexec.exe -Wait -ArgumentList '/I AzureCLI.msi /quiet'
```

### 2. Install kubectl

```bash
# Using Azure CLI
az aks install-cli

# Or using package manager (macOS)
brew install kubectl
```

### 3. Login to Azure

```bash
az login
az account set --subscription "<your-subscription-id>"
```

### 4. Create Azure Container Registry (if not existing)

```bash
az acr create \
  --resource-group <resource-group> \
  --name <acr-name> \
  --sku Basic
```

---

## AKS Cluster Setup

### 1. Create AKS Cluster (if not existing)

```bash
az aks create \
  --resource-group <resource-group> \
  --name <cluster-name> \
  --node-count 2 \
  --node-vm-size Standard_DS2_v2 \
  --enable-addons monitoring \
  --generate-ssh-keys \
  --attach-acr <acr-name>
```

### 2. Configure kubectl

```bash
az aks get-credentials \
  --resource-group <resource-group> \
  --name <cluster-name>
```

### 3. Verify Cluster Connectivity

```bash
kubectl cluster-info
kubectl get nodes
```

### 4. Install Application Gateway Ingress Controller (AGIC)

```bash
# Enable AGIC add-on
az aks enable-addons \
  --resource-group <resource-group> \
  --name <cluster-name> \
  --addons ingress-appgw \
  --appgw-name <appgw-name> \
  --appgw-subnet-cidr "10.225.0.0/16"
```

---

## Kubernetes Deployment Walkthrough

### Manifest Descriptions

| File | Description |
|------|-------------|
| `namespace.yaml` | Creates the `contosouniversity` namespace to isolate resources |
| `deployment.yaml` | Defines 2 replicas of the application with health probes and resource limits |
| `service.yaml` | ClusterIP service exposing port 80 internally within the cluster |
| `ingress.yaml` | Azure Application Gateway ingress routing external traffic to the service |

### Deploy Using Scripts

#### Linux/macOS

```bash
chmod +x scripts/deploy-image.sh
./scripts/deploy-image.sh
```

#### Windows

```cmd
scripts\deploy-image.bat
```

### Manual Deployment

```bash
# 1. Update deployment.yaml with your image URI
sed -i 's|{{IMAGE_URI}}|<acr-name>.azurecr.io/contosouniversity:latest|g' kubernetes/deployment.yaml
sed -i 's|{{DB_CONNECTION_STRING}}|Server=<sql-server>;Database=ContosoUniversity;User Id=<user>;Password=<password>;TrustServerCertificate=True;|g' kubernetes/deployment.yaml

# 2. Apply manifests in order
kubectl apply -f kubernetes/namespace.yaml
kubectl apply -f kubernetes/deployment.yaml
kubectl apply -f kubernetes/service.yaml
kubectl apply -f kubernetes/ingress.yaml

# 3. Wait for rollout
kubectl rollout status deployment/contosouniversity -n contosouniversity

# 4. Verify resources
kubectl get pods,svc,ingress -n contosouniversity
```

### Health Check Endpoints

The application exposes a health endpoint at `/health` which returns:

```json
{
  "status": "Healthy",
  "service": "ContosoUniversity",
  "timestamp": "2024-01-01T00:00:00.0000000Z"
}
```

Kubernetes probes are configured as:
- **Liveness probe**: `GET /health` – initial delay 40s, period 30s
- **Readiness probe**: `GET /health` – initial delay 20s, period 15s

---

## Configuration Management

### Environment Variables

| Variable | Description | Required |
|----------|-------------|----------|
| `ASPNETCORE_ENVIRONMENT` | Runtime environment (`Production`, `Development`) | Yes |
| `ASPNETCORE_URLS` | Kestrel binding URL (`http://+:80`) | Yes |
| `ConnectionStrings__SchoolContext` | SQL Server connection string | Yes |

### Using Kubernetes Secrets (Recommended)

```bash
# Create a secret for the database connection string
kubectl create secret generic contosouniversity-secrets \
  --from-literal=ConnectionStrings__SchoolContext="Server=<sql-server>;Database=ContosoUniversity;User Id=<user>;Password=<password>;TrustServerCertificate=True;" \
  -n contosouniversity
```

Then update `deployment.yaml` to reference the secret:

```yaml
env:
  - name: ConnectionStrings__SchoolContext
    valueFrom:
      secretKeyRef:
        name: contosouniversity-secrets
        key: ConnectionStrings__SchoolContext
```

### Using Azure Key Vault with AKS Workload Identity

```bash
# Enable workload identity on AKS
az aks update \
  --resource-group <resource-group> \
  --name <cluster-name> \
  --enable-workload-identity \
  --enable-oidc-issuer
```

---

## AKS Scaling and Management

### Manual Scaling

```bash
# Scale to 3 replicas
kubectl scale deployment/contosouniversity --replicas=3 -n contosouniversity
```

### Horizontal Pod Autoscaler (HPA)

```bash
kubectl autoscale deployment/contosouniversity \
  --cpu-percent=70 \
  --min=2 \
  --max=10 \
  -n contosouniversity
```

### Rolling Updates

```bash
# Update image
kubectl set image deployment/contosouniversity \
  contosouniversity=<acr-name>.azurecr.io/contosouniversity:<new-tag> \
  -n contosouniversity

# Monitor rollout
kubectl rollout status deployment/contosouniversity -n contosouniversity
```

### Rollback

```bash
# Rollback to previous version
kubectl rollout undo deployment/contosouniversity -n contosouniversity

# Rollback to specific revision
kubectl rollout history deployment/contosouniversity -n contosouniversity
kubectl rollout undo deployment/contosouniversity --to-revision=<revision> -n contosouniversity
```

---

## Troubleshooting

### Pod Not Starting

```bash
# Check pod status
kubectl get pods -n contosouniversity

# Describe pod for events
kubectl describe pod <pod-name> -n contosouniversity

# Check logs
kubectl logs <pod-name> -n contosouniversity --tail=100
kubectl logs -l app=contosouniversity -n contosouniversity --tail=50
```

### Database Connection Issues

```bash
# Verify connection string secret
kubectl get secret contosouniversity-secrets -n contosouniversity -o yaml

# Check application logs for EF Core errors
kubectl logs -l app=contosouniversity -n contosouniversity | grep -i "error\|exception\|connection"
```

### Ingress Not Routing Traffic

```bash
# Check ingress status
kubectl describe ingress contosouniversity-ingress -n contosouniversity

# Check AGIC logs
kubectl logs -l app=ingress-appgw -n kube-system --tail=50

# Verify service endpoints
kubectl get endpoints contosouniversity-service -n contosouniversity
```

### Health Check Failures

```bash
# Test health endpoint directly from a pod
kubectl exec -it <pod-name> -n contosouniversity -- wget -qO- http://localhost:80/health

# Check readiness probe events
kubectl describe pod <pod-name> -n contosouniversity | grep -A5 "Readiness"
```

### Image Pull Errors

```bash
# Verify ACR integration
az aks check-acr --resource-group <resource-group> --name <cluster-name> --acr <acr-name>

# Attach ACR to AKS
az aks update --resource-group <resource-group> --name <cluster-name> --attach-acr <acr-name>
```

---

## Security Considerations

1. **Non-root container**: The Dockerfile creates a non-root user (`appuser`) for running the application.
2. **Secrets management**: Use Kubernetes Secrets or Azure Key Vault CSI Driver for sensitive configuration.
3. **Network policies**: Consider implementing Kubernetes NetworkPolicies to restrict pod-to-pod communication.
4. **Image scanning**: Enable ACR vulnerability scanning with Microsoft Defender for Containers.
5. **RBAC**: Use Kubernetes RBAC to restrict access to the `contosouniversity` namespace.
6. **TLS/HTTPS**: Configure TLS termination at the Application Gateway level using Azure-managed certificates.
7. **Workload Identity**: Use AKS Workload Identity instead of connection strings where possible.

---

## .NET-Specific Notes

### Framework Migration
- Application migrated from **ASP.NET MVC 5 / .NET Framework 4.7** to **ASP.NET Core 6.0**
- Uses **Entity Framework Core 6.0** with SQL Server provider (replaces EF 6)
- Runs on **Linux containers** (linux/amd64) – no Windows Server Core required

### Runtime Base Image
- **Build stage**: `mcr.microsoft.com/dotnet/sdk:6.0`
- **Runtime stage**: `mcr.microsoft.com/dotnet/framework/aspnet:4.7.2` (explicit base image)

### Performance Tuning
- Release builds suppress PDB generation (`DebugSymbols=false`, `DebugType=none`)
- Multi-stage Docker build minimizes final image size
- EF Core retry-on-failure configured (5 retries, 30s max delay)
- Kestrel server handles HTTP on port 80

### Logging
- Default log level: `Information`
- ASP.NET Core framework logs: `Warning`
- Logs are written to stdout/stderr (captured by AKS/Azure Monitor)

### Database Seeding
- `SchoolInitializer.Initialize()` runs on startup to seed the database
- Ensure the SQL Server database is accessible before the first pod starts
- Consider using Kubernetes init containers for database migration in production
