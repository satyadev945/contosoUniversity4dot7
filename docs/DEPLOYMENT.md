# ContosoUniversity Deployment Guide

## Overview

ContosoUniversity is an ASP.NET MVC 5 web application built on the .NET Framework 4.7. It is containerized as a Windows container and deployed to Amazon EKS (Elastic Kubernetes Service) on AWS.

## Prerequisites

### System Requirements

- **Docker Desktop** (Windows) with Windows container support enabled
- **AWS CLI** v2 (for ECR authentication and EKS cluster management)
- **kubectl** v1.21+ (for Kubernetes deployment)
- **eksctl** (for EKS cluster creation)
- **Windows Server 2019** or later (for building and running Windows containers)

### AWS Permissions

The following IAM permissions are required:

- `ecr:GetAuthorizationToken`
- `ecr:BatchCheckLayerAvailability`
- `ecr:CompleteLayerUpload`
- `ecr:UploadLayerPart`
- `ecr:InitiateLayerUpload`
- `ecr:PutImage`
- `ecr:BatchGetImage`
- `ecr:DescribeRepositories`
- `ecr:CreateRepository`
- `eks:DescribeCluster`
- `eks:ListClusters`
- `sts:GetCallerIdentity`

### EKS Cluster Setup

The EKS cluster must have a **Windows node group**. Windows containers can only run on Windows nodes.

```bash
# Create an EKS cluster (if not already created)
eksctl create cluster --name my-eks-cluster --region us-east-1 --version 1.28

# Add a Windows node group
eksctl create nodegroup \
  --cluster-name my-eks-cluster \
  --region us-east-1 \
  --name windows-ng \
  --node-type m5.large \
  --nodes 2 \
  --nodes-max 4 \
  --node-ami-family WindowsServerCore2019
```

### kubectl Configuration

```bash
aws eks update-kubeconfig --region us-east-1 --name my-eks-cluster
kubectl cluster-info
```

## Local Setup with Docker Compose

### Build and Run Locally

```bash
# Set environment variables for local development
set DB_HOST=localhost
set DB_NAME=ContosoUniversity
set DB_USER=sa
set DB_PASSWORD=YourStrong@Passw0rd

# Build and run with Docker Compose
docker-compose up --build
```

The application will be available at `http://localhost:80`.

### Health Check Endpoint

The application exposes a health check endpoint at `/health`. This endpoint returns a JSON response:

```json
{"status":"Healthy","timestamp":"2024-01-01T00:00:00Z"}
```

Use this endpoint for Kubernetes liveness and readiness probes.

## Building and Pushing the Container Image

### Using the Shell Script (Linux/macOS)

```bash
chmod +x scripts/build-push.sh
./scripts/build-push.sh
```

The script will prompt for:
1. AWS region
2. ECR repository name
3. Image tag

### Using the Batch Script (Windows)

```cmd
scripts\build-push.bat
```

The script will prompt for:
1. AWS region
2. ECR repository name
3. Image tag

### Manual Build

```bash
# Login to ECR
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin <account-id>.dkr.ecr.us-east-1.amazonaws.com

# Build the image
docker build -f Dockerfile -t <account-id>.dkr.ecr.us-east-1.amazonaws.com/contoso-university:latest .

# Push the image
docker push <account-id>.dkr.ecr.us-east-1.amazonaws.com/contoso-university:latest
```

## Kubernetes Deployment

### Deployment Walkthrough

The Kubernetes deployment consists of the following manifests:

#### 1. Namespace (`kubernetes/namespace.yaml`)

Creates a dedicated namespace `contoso-university` for the application.

#### 2. Deployment (`kubernetes/deployment.yaml`)

Deploys 2 replicas of the ContosoUniversity application on Windows nodes. Key configurations:

- **nodeSelector**: `kubernetes.io/os: windows` — ensures pods are scheduled on Windows nodes
- **containerPort**: 80 — IIS default port for the ASP.NET MVC application
- **Health probes**: Liveness and readiness probes hit `/health` endpoint
- **Resources**: CPU 500m-1000m, Memory 1Gi-2Gi (Windows containers require more resources than Linux)
- **Environment variables**: `ASPNET_ENVIRONMENT`, `DB_HOST`, `DB_NAME`, `DB_USER` (from ConfigMap-style values), `DB_PASSWORD` (from Kubernetes Secret)

#### 3. Service (`kubernetes/service.yaml`)

Creates a ClusterIP service on port 80 that routes traffic to the application pods.

#### 4. Ingress (`kubernetes/ingress.yaml`)

Creates an AWS ALB (Application Load Balancer) ingress with:
- `kubernetes.io/ingress.class: alb`
- `alb.ingress.kubernetes.io/scheme: internet-facing`
- Host: `contoso-university.example.com`

### Deploying to EKS

```bash
# Deploy using the shell script
chmod +x scripts/deploy-image.sh
./scripts/deploy-image.sh
```

The script will prompt for:
1. AWS region
2. EKS cluster name
3. Full image URI
4. Environment variable values (DB_HOST, DB_NAME, DB_USER, DB_PASSWORD)

### Manual Deployment

```bash
# Configure kubectl
aws eks update-kubeconfig --region us-east-1 --name my-eks-cluster

# Create the secret
kubectl create secret generic contoso-university-secrets -n contoso-university \
  --from-literal=db-password=<your-password> \
  --dry-run=client -o yaml | kubectl apply -f -

# Replace placeholders in deployment.yaml
sed -i.bak 's|{{IMAGE_URI}}|<account-id>.dkr.ecr.us-east-1.amazonaws.com/contoso-university:latest|g' kubernetes/deployment.yaml
sed -i.bak 's|{{DB_HOST}}|<db-host>|g' kubernetes/deployment.yaml
sed -i.bak 's|{{DB_NAME}}|<db-name>|g' kubernetes/deployment.yaml
sed -i.bak 's|{{DB_USER}}|<db-user>|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

# Apply manifests in order
kubectl apply -f kubernetes/namespace.yaml
kubectl apply -f kubernetes/deployment.yaml
kubectl apply -f kubernetes/service.yaml
kubectl apply -f kubernetes/ingress.yaml

# Wait for rollout
kubectl rollout status deployment/contoso-university -n contoso-university
```

## Configuration Management

### Environment Variables

The application reads the following environment variables:

| Variable | Description | Required |
|----------|-------------|----------|
| `ASPNET_ENVIRONMENT` | ASP.NET environment (set to `Production`) | Yes |
| `DB_HOST` | SQL Server database host | Yes |
| `DB_NAME` | Database name | Yes |
| `DB_USER` | Database username | Yes |
| `DB_PASSWORD` | Database password (stored in Kubernetes Secret) | Yes |

### Kubernetes Secrets

Database credentials are stored in a Kubernetes Secret named `contoso-university-secrets`:

```bash
kubectl create secret generic contoso-university-secrets -n contoso-university \
  --from-literal=db-password=<password>
```

The deployment references this secret for the `DB_PASSWORD` environment variable.

### Configuration File Overrides

The `Web.config` file is mounted as a read-only volume in the Docker Compose setup, allowing configuration overrides without rebuilding the image. In Kubernetes, environment variables are injected directly.

## Security Considerations

### Container Security

- **Non-root user**: The container runs as a non-root user where possible (Windows containers use the default container user)
- **Minimal base image**: The Dockerfile uses the ASP.NET base image with only necessary components
- **No package managers**: No apt-get, apk, or yum in the runtime stage
- **No health check tools**: No curl or wget installed in the container; health checks use the application's own `/health` endpoint
- **Debug symbols removed**: PDB and XML documentation files are removed from the runtime image

### HTTPS

- The application should be deployed behind an HTTPS-terminating load balancer (AWS ALB)
- The ingress is configured as `internet-facing` with TLS termination at the ALB
- Configure TLS certificates on the ALB using ACM (AWS Certificate Manager)

### Authentication and Authorization

- The application uses standard ASP.NET MVC authentication
- In production, consider integrating with AWS Cognito or Active Directory
- Ensure the Kubernetes cluster has proper RBAC configured

### Data Protection

- Database credentials are stored in Kubernetes Secrets, never in plain text
- The `Web.config` connection string references environment variables
- Use Azure Key Vault or AWS Secrets Manager for additional secret management

### CORS

- Configure CORS policies in the application if accessed from different origins
- The ALB ingress can be configured with WAF for additional protection

## .NET Notes

### Runtime Settings

- **Framework**: .NET Framework 4.7, ASP.NET MVC 5
- **Web Server**: IIS (via the `aspnet` base image)
- **Port**: 80 (IIS default)
- **Environment**: `ASPNET_ENVIRONMENT=Production`

### Garbage Collector Tuning

The Dockerfile sets the following environment variables for .NET GC tuning:

- `COMPLUS_ThreadPool_ForceMinWorkerThreads=50` — ensures sufficient worker threads

For production workloads, consider tuning these additional settings:

- `COMPLUS_gcServer=1` — enables server GC mode
- `COMPLUS_GCHeapHardLimit` — sets maximum heap size

### Monitoring

- The application uses Application Insights (configured in `ApplicationInsights.config`)
- The instrumentation key should be set via environment variable in production
- Consider enabling AWS X-Ray for distributed tracing

### Windows Container Limitations on Kubernetes

- Windows containers can only run on Windows nodes
- The EKS cluster must have a Windows node group
- Windows container images are significantly larger than Linux containers (~4-8 GB vs ~200 MB)
- Resource requests and limits should be set higher for Windows containers
- Not all Kubernetes features are available for Windows pods (e.g., some volume types)
- The host OS version must match the container image version

### Host OS Compatibility

- The container image is based on `windowsservercore-ltsc2019`
- The Windows node pool must run Windows Server 2019 or later
- Windows container images require matching host OS versions (LTSC 2019 containers on LTSC 2019 hosts)

### Licensing

- Windows Server container images require appropriate Windows Server licensing
- Ensure your AWS account has the necessary licensing for Windows containers on EKS

## Troubleshooting

### Pod Failures

```bash
# Check pod status
kubectl get pods -n contoso-university

# Check pod logs
kubectl logs <pod-name> -n contoso-university

# Describe pod for events
kubectl describe pod <pod-name> -n contoso-university

# Check if the node is Windows
kubectl get nodes -o wide
```

### Service Issues

```bash
# Check service
kubectl get svc -n contoso-university

# Check endpoints
kubectl get endpoints -n contoso-university

# Port-forward for local testing
kubectl port-forward svc/contoso-university-service 8080:80 -n contoso-university
```

### Ingress Problems

```bash
# Check ingress
kubectl get ingress -n contoso-university

# Check ingress address
kubectl get ingress contoso-university-ingress -n contoso-university -o wide

# Check ALB logs in AWS CloudWatch
```

### Image Pull Issues

```bash
# Check if the image exists in ECR
aws ecr describe-images --repository-name contoso-university --region us-east-1

# Verify ECR login
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin <account-id>.dkr.ecr.us-east-1.amazonaws.com
```

### Database Connection Issues

```bash
# Check environment variables
kubectl exec <pod-name> -n contoso-university -- set

# Check if the database is reachable
kubectl exec <pod-name> -n contoso-university -- powershell -Command "Test-NetConnection <db-host> -Port 1433"
```

## Scaling and Management

### Horizontal Pod Autoscaler (HPA)

```bash
# Create an HPA
kubectl autoscale deployment contoso-university --cpu-percent=70 --min=2 --max=10 -n contoso-university

# Check HPA status
kubectl get hpa -n contoso-university
```

### Rolling Updates

```bash
# Update the image
kubectl set image deployment/contoso-university contoso-university=<new-image> -n contoso-university

# Check rollout status
kubectl rollout status deployment/contoso-university -n contoso-university

# Rollback if needed
kubectl rollout undo deployment/contoso-university -n contoso-university
```

### Rollback

```bash
# Rollback to previous revision
kubectl rollout undo deployment/contoso-university -n contoso-university

# Rollback to specific revision
kubectl rollout history deployment/contoso-university -n contoso-university
kubectl rollout undo deployment/contoso-university --to-revision=2 -n contoso-university
```
