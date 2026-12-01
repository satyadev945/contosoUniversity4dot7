@echo off
setlocal enabledelayedexpansion

REM =============================================================================
REM deploy-image.bat - Deploy ContosoUniversity to Azure AKS (Windows)
REM =============================================================================

set APP_NAME=contosouniversity
set NAMESPACE=contosouniversity
set KUBERNETES_DIR=kubernetes

echo ==============================================
echo   ContosoUniversity - AKS Deployment Script
echo ==============================================
echo.

REM ── Prompt for Azure details ──────────────────────────────────────────────────
set /p RESOURCE_GROUP="Enter Azure Resource Group name: "
if "!RESOURCE_GROUP!"=="" (
    echo ERROR: Resource group cannot be empty.
    exit /b 1
)

set /p CLUSTER_NAME="Enter AKS Cluster name: "
if "!CLUSTER_NAME!"=="" (
    echo ERROR: AKS cluster name cannot be empty.
    exit /b 1
)

REM ── Prompt for Docker image URI ───────────────────────────────────────────────
set /p IMAGE_URI="Enter full Docker image URI (e.g. myregistry.azurecr.io/contosouniversity:latest): "
if "!IMAGE_URI!"=="" (
    echo ERROR: Docker image URI cannot be empty.
    exit /b 1
)

REM ── Prompt for application environment variables ──────────────────────────────
echo.
echo --- Application Configuration ---
echo Press Enter to skip any optional value.
echo.

set /p DB_CONNECTION_STRING="Enter SQL Server connection string (ConnectionStrings__SchoolContext): "
if "!DB_CONNECTION_STRING!"=="" (
    set DB_CONNECTION_STRING=Server=^<your-sql-server^>;Database=ContosoUniversity;User Id=^<user^>;Password=^<password^>;TrustServerCertificate=True;
    echo   Using placeholder connection string. Update kubernetes\deployment.yaml before applying.
)

echo.
echo ==============================================
echo   Configuring kubectl for AKS cluster...
echo ==============================================
az aks get-credentials --resource-group !RESOURCE_GROUP! --name !CLUSTER_NAME! --overwrite-existing
if !ERRORLEVEL! neq 0 (
    echo ERROR: Failed to get AKS credentials.
    exit /b 1
)

echo.
echo Verifying cluster connectivity...
kubectl cluster-info
if !ERRORLEVEL! neq 0 (
    echo ERROR: Cannot connect to AKS cluster.
    exit /b 1
)

REM ── Update Kubernetes manifests with actual values ────────────────────────────
echo.
echo Updating Kubernetes manifests with deployment values...

powershell -NoProfile -Command "(Get-Content '!KUBERNETES_DIR!\deployment.yaml') -replace '{{IMAGE_URI}}', '!IMAGE_URI!' | Set-Content '!KUBERNETES_DIR!\deployment.yaml'"
if !ERRORLEVEL! neq 0 (
    echo ERROR: Failed to update IMAGE_URI in deployment.yaml.
    exit /b 1
)

powershell -NoProfile -Command "(Get-Content '!KUBERNETES_DIR!\deployment.yaml') -replace '{{DB_CONNECTION_STRING}}', '!DB_CONNECTION_STRING!' | Set-Content '!KUBERNETES_DIR!\deployment.yaml'"
if !ERRORLEVEL! neq 0 (
    echo ERROR: Failed to update DB_CONNECTION_STRING in deployment.yaml.
    exit /b 1
)

echo   Manifests updated successfully.

REM ── Apply Kubernetes manifests ────────────────────────────────────────────────
echo.
echo Applying Kubernetes manifests...

echo   [1/4] Applying namespace...
kubectl apply -f !KUBERNETES_DIR!\namespace.yaml
if !ERRORLEVEL! neq 0 (
    echo ERROR: Failed to apply namespace.yaml
    exit /b 1
)

echo   [2/4] Applying deployment...
kubectl apply -f !KUBERNETES_DIR!\deployment.yaml
if !ERRORLEVEL! neq 0 (
    echo ERROR: Failed to apply deployment.yaml
    exit /b 1
)

echo   [3/4] Applying service...
kubectl apply -f !KUBERNETES_DIR!\service.yaml
if !ERRORLEVEL! neq 0 (
    echo ERROR: Failed to apply service.yaml
    exit /b 1
)

echo   [4/4] Applying ingress...
kubectl apply -f !KUBERNETES_DIR!\ingress.yaml
if !ERRORLEVEL! neq 0 (
    echo ERROR: Failed to apply ingress.yaml
    exit /b 1
)

REM ── Wait for rollout ──────────────────────────────────────────────────────────
echo.
echo Waiting for deployment rollout to complete...
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=300s
if !ERRORLEVEL! neq 0 (
    echo ERROR: Deployment rollout failed or timed out.
    echo Run: kubectl describe deployment/!APP_NAME! -n !NAMESPACE!
    echo Run: kubectl logs -l app=!APP_NAME! -n !NAMESPACE! --tail=50
    echo.
    echo To rollback: kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
    exit /b 1
)

REM ── Verify resources ──────────────────────────────────────────────────────────
echo.
echo Verifying deployed resources...
kubectl get pods,svc,ingress -n !NAMESPACE!

echo.
echo ==============================================
echo   Deployment completed successfully!
echo   Application URL: http://contosouniversity.example.com
echo   Health endpoint: http://contosouniversity.example.com/health
echo.
echo   Useful commands:
echo     kubectl get pods -n !NAMESPACE!
echo     kubectl logs -l app=!APP_NAME! -n !NAMESPACE! --tail=50
echo     kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
echo ==============================================

endlocal
