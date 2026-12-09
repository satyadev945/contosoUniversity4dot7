@echo off
setlocal enabledelayedexpansion

REM Deploy image script for ContosoUniversity
REM Deploys the built image to AWS EKS

echo === ContosoUniversity Deployment to AWS EKS ===

set /p AWS_REGION="Enter AWS region (e.g., us-east-1): "
if "!AWS_REGION!"=="" (
    echo Error: AWS region is required
    exit /b 1
)

set /p CLUSTER_NAME="Enter EKS cluster name: "
if "!CLUSTER_NAME!"=="" (
    echo Error: EKS cluster name is required
    exit /b 1
)

set /p IMAGE_URI="Enter full image URI (registry/repo:tag): "
if "!IMAGE_URI!"=="" (
    echo Error: Image URI is required
    exit /b 1
)

set "NAMESPACE=contoso-university"

echo === Configuring kubectl for EKS cluster ===
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (
    echo Failed to configure kubectl
    exit /b 1
)

echo === Checking cluster connectivity ===
kubectl cluster-info
if !ERRORLEVEL! neq 0 (
    echo Failed to connect to cluster
    exit /b 1
)

echo === Enter environment variable values ===
set /p DB_HOST="Enter value for DB_HOST (or press Enter to skip): "
set /p DB_NAME="Enter value for DB_NAME (or press Enter to skip): "
set /p DB_USER="Enter value for DB_USER (or press Enter to skip): "
set /p DB_PASSWORD="Enter value for DB_PASSWORD (or press Enter to skip): "

echo === Creating Kubernetes Secret ===
if not "!DB_PASSWORD!"=="" (
    kubectl create secret generic contoso-university-secrets -n !NAMESPACE! --from-literal=db-password="!DB_PASSWORD!" --dry-run=client -o yaml | kubectl apply -f -
    if !ERRORLEVEL! neq 0 (
        echo Failed to create Kubernetes secret
        exit /b 1
    )
)

echo === Applying namespace ===
kubectl apply -f kubernetes/namespace.yaml
if !ERRORLEVEL! neq 0 (
    echo Failed to apply namespace
    exit /b 1
)

echo === Preparing deployment manifest ===
powershell -Command "(gc kubernetes/deployment.yaml) -replace '{{IMAGE_URI}}', '!IMAGE_URI!' | Out-File -encoding ASCII kubernetes/deployment.yaml"
powershell -Command "(gc kubernetes/deployment.yaml) -replace '{{DB_HOST}}', '!DB_HOST!' | Out-File -encoding ASCII kubernetes/deployment.yaml"
powershell -Command "(gc kubernetes/deployment.yaml) -replace '{{DB_NAME}}', '!DB_NAME!' | Out-File -encoding ASCII kubernetes/deployment.yaml"
powershell -Command "(gc kubernetes/deployment.yaml) -replace '{{DB_USER}}', '!DB_USER!' | Out-File -encoding ASCII kubernetes/deployment.yaml"

echo === Applying deployment ===
kubectl apply -f kubernetes/deployment.yaml
if !ERRORLEVEL! neq 0 (
    echo Failed to apply deployment
    exit /b 1
)

echo === Applying service ===
kubectl apply -f kubernetes/service.yaml
if !ERRORLEVEL! neq 0 (
    echo Failed to apply service
    exit /b 1
)

echo === Applying ingress ===
kubectl apply -f kubernetes/ingress.yaml
if !ERRORLEVEL! neq 0 (
    echo Failed to apply ingress
    exit /b 1
)

echo === Waiting for deployment rollout ===
kubectl rollout status deployment/contoso-university -n !NAMESPACE!
if !ERRORLEVEL! neq 0 (
    echo Deployment rollout failed
    exit /b 1
)

echo === Pod and service status ===
kubectl get pods,svc,ingress -n !NAMESPACE!

echo === Application URL ===
echo https://contoso-university.example.com

echo === Deployment complete ===
echo To rollback: kubectl rollout undo deployment/contoso-university -n !NAMESPACE!

endlocal
