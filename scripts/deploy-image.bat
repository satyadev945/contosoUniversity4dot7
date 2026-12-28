@echo off
setlocal enabledelayedexpansion
rem Deploy the pushed image to Azure AKS with kubectl.
rem Run from the repository root: scripts\deploy-image.bat

set "APP_NAME=check-dotnet-with-mssql-db"
set "NAMESPACE=check-dotnet-with-mssql-db"
set "TMP_FILE=%TEMP%\deploy-image-value.tmp"
set "MANIFEST_BACKUP=%TEMP%\deploy-image-deployment.yaml.orig"

echo === Deploying !APP_NAME! to Azure AKS ===

where az >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo The Azure CLI is not installed
    exit /b 1
)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo kubectl is not installed
    exit /b 1
)

set "RESOURCE_GROUP="
set "CLUSTER_NAME="
set "IMAGE_URI="
set "DB_SERVER="
set "DB_NAME="
set "DB_USER="
set "DB_PASSWORD="

set /p RESOURCE_GROUP="Enter the Azure resource group: "
set /p CLUSTER_NAME="Enter the AKS cluster name: "
set /p IMAGE_URI="Enter the image URI (registry, repository and tag): "
if "!RESOURCE_GROUP!"=="" (
    echo Resource group, cluster name and image URI are required
    exit /b 1
)
if "!CLUSTER_NAME!"=="" (
    echo Resource group, cluster name and image URI are required
    exit /b 1
)
if "!IMAGE_URI!"=="" (
    echo Resource group, cluster name and image URI are required
    exit /b 1
)

set /p DB_SERVER="Enter value for DB_SERVER (or press Enter to skip): "
set /p DB_NAME="Enter value for DB_NAME (or press Enter to skip): "
set /p DB_USER="Enter value for DB_USER (or press Enter to skip): "
powershell -NoProfile -Command "$s = Read-Host -AsSecureString 'Enter value for DB_PASSWORD (input hidden, press Enter to skip)'; $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s); [Runtime.InteropServices.Marshal]::PtrToStringAuto($b) | Set-Content -NoNewline -Path $env:TMP_FILE"
if exist "!TMP_FILE!" (
    set /p DB_PASSWORD=<"!TMP_FILE!"
    del "!TMP_FILE!" >nul 2>&1
)

echo Step 1 of 7 - configuring kubectl for the AKS cluster
az aks get-credentials --resource-group !RESOURCE_GROUP! --name !CLUSTER_NAME! --overwrite-existing
if !ERRORLEVEL! neq 0 (
    echo az aks get-credentials failed. Check the resource group, the cluster name and az login
    exit /b 1
)
kubectl cluster-info
if !ERRORLEVEL! neq 0 (
    echo kubectl cannot reach the cluster
    exit /b 1
)

echo Step 2 of 7 - checking for a Windows node pool
kubectl get nodes -l kubernetes.io/os=windows --no-headers
if !ERRORLEVEL! neq 0 (
    echo WARNING could not list the Windows nodes. Pods stay Pending without a Windows node pool
)

echo Step 3 of 7 - creating the namespace
kubectl apply -f kubernetes/namespace.yaml
if !ERRORLEVEL! neq 0 (
    echo Applying namespace.yaml failed
    exit /b 1
)

echo Step 4 of 7 - creating the Secret !APP_NAME!-secrets
kubectl create secret generic !APP_NAME!-secrets -n !NAMESPACE! --from-literal=DB_PASSWORD="!DB_PASSWORD!" --dry-run=client -o yaml | kubectl apply -f -
if !ERRORLEVEL! neq 0 (
    echo Creating the Secret failed
    exit /b 1
)

echo Step 5 of 7 - filling in the placeholders, the original manifest is restored afterwards
copy /y kubernetes\deployment.yaml "!MANIFEST_BACKUP!" >nul
if !ERRORLEVEL! neq 0 (
    echo Could not back up deployment.yaml
    exit /b 1
)
powershell -NoProfile -Command "$p = 'kubernetes/deployment.yaml'; $c = Get-Content -Raw -Path $p; $c = $c.Replace('{{IMAGE_URI}}', [string]$env:IMAGE_URI).Replace('{{NAMESPACE}}', [string]$env:NAMESPACE).Replace('{{DB_SERVER}}', [string]$env:DB_SERVER).Replace('{{DB_NAME}}', [string]$env:DB_NAME).Replace('{{DB_USER}}', [string]$env:DB_USER); Set-Content -NoNewline -Path $p -Value $c"
if !ERRORLEVEL! neq 0 (
    echo Filling in the placeholders failed
    copy /y "!MANIFEST_BACKUP!" kubernetes\deployment.yaml >nul
    exit /b 1
)

echo Step 6 of 7 - applying the manifests
kubectl apply -f kubernetes/deployment.yaml
if !ERRORLEVEL! neq 0 (
    echo Applying deployment.yaml failed
    copy /y "!MANIFEST_BACKUP!" kubernetes\deployment.yaml >nul
    echo Rollback with kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
    exit /b 1
)
copy /y "!MANIFEST_BACKUP!" kubernetes\deployment.yaml >nul
del "!MANIFEST_BACKUP!" >nul 2>&1

kubectl apply -f kubernetes/service.yaml
if !ERRORLEVEL! neq 0 (
    echo Applying service.yaml failed
    exit /b 1
)
kubectl apply -f kubernetes/ingress.yaml
if !ERRORLEVEL! neq 0 (
    echo Applying ingress.yaml failed
    exit /b 1
)

echo Step 7 of 7 - waiting for the rollout, Windows images are large and this can take several minutes
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=900s
if !ERRORLEVEL! neq 0 (
    echo The rollout failed or timed out
    echo Inspect with kubectl describe pods -n !NAMESPACE!
    echo Roll back with kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
    exit /b 1
)

kubectl get pods,svc,ingress -n !NAMESPACE!

set "INGRESS_ADDRESS="
kubectl get ingress !APP_NAME!-ingress -n !NAMESPACE! -o jsonpath="{.status.loadBalancer.ingress[0].ip}" > "!TMP_FILE!" 2>nul
if exist "!TMP_FILE!" (
    set /p INGRESS_ADDRESS=<"!TMP_FILE!"
    del "!TMP_FILE!" >nul 2>&1
)
if not "!INGRESS_ADDRESS!"=="" (
    echo The ingress address is !INGRESS_ADDRESS!, use the host name !APP_NAME!.example.com
) else (
    echo The ingress has no address yet, check with kubectl get ingress -n !NAMESPACE!
)
echo Rollback if needed with kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
endlocal
