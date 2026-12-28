@echo off & setlocal enabledelayedexpansion
rem Deploy the pushed ContosoUniversity image to Azure AKS with kubectl.
rem Run from the repository root with scripts\deploy-image.bat
rem Needs the Azure CLI az and kubectl, and an AKS cluster with a Windows node pool.

set "APP_NAME=contosouniversity"
set "NAMESPACE=contosouniversity"
set "SECRET_NAME=contosouniversity-secrets"
set "TMP_FILE=%TEMP%\cu-deploy.txt"
set "TEMPLATE_COPY=%TEMP%\cu-deployment-template.yaml"
set "TEMPLATE_SAVED=0"

where az >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo The Azure CLI az is not installed or not on PATH
    exit /b 1
)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo kubectl is not installed or not on PATH
    exit /b 1
)

echo === Deploy !APP_NAME! to Azure AKS ===

set "RESOURCE_GROUP="
set "CLUSTER_NAME="
set "IMAGE_URI="
set /p RESOURCE_GROUP="Enter the Azure resource group: "
set /p CLUSTER_NAME="Enter the AKS cluster name: "
set /p IMAGE_URI="Enter the image URI - registry/repository and tag: "
if "!RESOURCE_GROUP!"=="" goto missing
if "!CLUSTER_NAME!"=="" goto missing
if "!IMAGE_URI!"=="" goto missing

set "DB_SERVER="
set "DB_NAME="
set "DB_USER="
set "DB_PASSWORD="
set /p DB_SERVER="Enter value for DB_SERVER (or press Enter to skip): "
set /p DB_NAME="Enter value for DB_NAME (or press Enter to skip): "
set /p DB_USER="Enter value for DB_USER (or press Enter to skip): "
powershell -NoProfile -Command "$s = Read-Host 'Enter value for DB_PASSWORD - hidden, or press Enter to skip' -AsSecureString; [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))" > "!TMP_FILE!"
set /p DB_PASSWORD=<"!TMP_FILE!"
del "!TMP_FILE!" >nul 2>&1

echo Configuring kubectl for the AKS cluster
az aks get-credentials --resource-group !RESOURCE_GROUP! --name !CLUSTER_NAME! --overwrite-existing
if !ERRORLEVEL! neq 0 (
    echo az aks get-credentials failed. Check az login, the subscription, the resource group and the cluster name.
    exit /b 1
)

kubectl cluster-info
if !ERRORLEVEL! neq 0 (
    echo kubectl cannot reach the cluster
    exit /b 1
)

kubectl get nodes -l kubernetes.io/os=windows --no-headers > "!TMP_FILE!" 2>&1
findstr /r "." "!TMP_FILE!" >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo WARNING the cluster has no Windows nodes. The pods stay Pending until a Windows node pool exists.
)
del "!TMP_FILE!" >nul 2>&1

echo Applying the namespace
kubectl apply -f kubernetes\namespace.yaml
if !ERRORLEVEL! neq 0 (
    echo Could not apply kubernetes\namespace.yaml
    exit /b 1
)

echo Creating the Secret !SECRET_NAME!
kubectl create secret generic !SECRET_NAME! -n !NAMESPACE! --from-literal=DB_PASSWORD="!DB_PASSWORD!" --dry-run=client -o yaml | kubectl apply -f -
if !ERRORLEVEL! neq 0 (
    echo Could not create the Secret !SECRET_NAME!
    exit /b 1
)

echo Filling in the placeholders in kubernetes\deployment.yaml
copy /y kubernetes\deployment.yaml "!TEMPLATE_COPY!" >nul
set "TEMPLATE_SAVED=1"
powershell -NoProfile -Command "$f='kubernetes\deployment.yaml'; $t=[IO.File]::ReadAllText($f); $t=$t.Replace('{{IMAGE_URI}}',$env:IMAGE_URI).Replace('{{NAMESPACE}}',$env:NAMESPACE).Replace('{{DB_SERVER}}',$env:DB_SERVER).Replace('{{DB_NAME}}',$env:DB_NAME).Replace('{{DB_USER}}',$env:DB_USER); [IO.File]::WriteAllText($f,$t)"
if !ERRORLEVEL! neq 0 (
    echo Could not fill in the placeholders
    goto fail
)

echo Applying the deployment, the service and the ingress
kubectl apply -f kubernetes\deployment.yaml
if !ERRORLEVEL! neq 0 (
    echo Could not apply kubernetes\deployment.yaml
    goto fail
)
kubectl apply -f kubernetes\service.yaml
if !ERRORLEVEL! neq 0 (
    echo Could not apply kubernetes\service.yaml
    goto fail
)
kubectl apply -f kubernetes\ingress.yaml
if !ERRORLEVEL! neq 0 (
    echo Could not apply kubernetes\ingress.yaml
    goto fail
)

echo Waiting for the rollout - Windows images are large, the first pull can take several minutes
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=1200s
if !ERRORLEVEL! neq 0 (
    echo The rollout did not finish
    goto fail
)

kubectl get pods,svc,ingress -n !NAMESPACE!

kubectl get ingress !APP_NAME!-ingress -n !NAMESPACE! -o jsonpath={.status.loadBalancer.ingress[0].ip} > "!TMP_FILE!" 2>nul
set "INGRESS_ADDRESS="
set /p INGRESS_ADDRESS=<"!TMP_FILE!"
del "!TMP_FILE!" >nul 2>&1

copy /y "!TEMPLATE_COPY!" kubernetes\deployment.yaml >nul
del "!TEMPLATE_COPY!" >nul 2>&1

echo.
echo Deployment finished
if not "!INGRESS_ADDRESS!"=="" (
    echo Application gateway address !INGRESS_ADDRESS! - point DNS for !APP_NAME!.example.com to it
) else (
    echo The ingress has no address yet. Run kubectl get ingress -n !NAMESPACE!
)
echo Application URL - open !APP_NAME!.example.com over http in a browser
echo Rollback if needed with kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
endlocal
exit /b 0

:missing
echo The resource group, the cluster name and the image URI are required
exit /b 1

:fail
if "!TEMPLATE_SAVED!"=="1" (
    copy /y "!TEMPLATE_COPY!" kubernetes\deployment.yaml >nul
    del "!TEMPLATE_COPY!" >nul 2>&1
)
echo Rollback with kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
echo Inspect with kubectl describe pods -n !NAMESPACE!
echo Remove everything with kubectl delete namespace !NAMESPACE!
exit /b 1
