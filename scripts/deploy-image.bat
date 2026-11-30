@echo off & setlocal enabledelayedexpansion
rem Deploys the pushed image to AWS EKS. Run from the repository root with scripts\deploy-image.bat

set "APP_NAME=mono-cs-mqqsl-db-1"
set "NAMESPACE=mono-cs-mqqsl-db-1"

echo === Deploying !APP_NAME! to AWS EKS ===

where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo ERROR - the AWS CLI is required
    exit /b 1
)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo ERROR - kubectl is required
    exit /b 1
)

set /p AWS_REGION="Enter the AWS region, for example us-east-1: "
set /p CLUSTER_NAME="Enter the EKS cluster name: "
set /p IMAGE_URI="Enter the image URI, registry/repository and tag: "
if "!AWS_REGION!"=="" (echo ERROR - the region is required & exit /b 1)
if "!CLUSTER_NAME!"=="" (echo ERROR - the cluster name is required & exit /b 1)
if "!IMAGE_URI!"=="" (echo ERROR - the image URI is required & exit /b 1)

rem The application's only setting is its database connection string, a credential.
rem The value is read with PowerShell so that it is not echoed.
set "SECRET_FILE=%TEMP%\db_conn_%RANDOM%.txt"
powershell -NoProfile -Command "$s = Read-Host 'Enter value for DB_CONNECTION_STRING (input is hidden)' -AsSecureString; [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)) | Set-Content -NoNewline -Path '!SECRET_FILE!'"
set /p DB_CONNECTION_STRING=<"!SECRET_FILE!"
del "!SECRET_FILE!" >nul 2>&1
if "!DB_CONNECTION_STRING!"=="" (echo ERROR - DB_CONNECTION_STRING is required & exit /b 1)

echo Configuring kubectl for cluster !CLUSTER_NAME!
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (echo ERROR - could not configure kubectl for the cluster & exit /b 1)
kubectl cluster-info
if !ERRORLEVEL! neq 0 (echo ERROR - the cluster is not reachable & exit /b 1)

echo Filling in the placeholders
powershell -NoProfile -Command "(Get-Content kubernetes/deployment.yaml -Raw).Replace('{{IMAGE_URI}}', '!IMAGE_URI!').Replace('{{NAMESPACE}}', '!NAMESPACE!') | Set-Content -NoNewline kubernetes/deployment.yaml"
if !ERRORLEVEL! neq 0 (echo ERROR - could not fill in the placeholders & exit /b 1)

echo Applying the namespace
kubectl apply -f kubernetes/namespace.yaml
if !ERRORLEVEL! neq 0 goto :failed

echo Creating the secret !APP_NAME!-secrets
kubectl create secret generic !APP_NAME!-secrets -n !NAMESPACE! --from-literal=DB_CONNECTION_STRING="!DB_CONNECTION_STRING!" --dry-run=client -o yaml > "%TEMP%\!APP_NAME!-secret.yaml"
if !ERRORLEVEL! neq 0 goto :failed
kubectl apply -f "%TEMP%\!APP_NAME!-secret.yaml"
set "SECRET_APPLY_RESULT=!ERRORLEVEL!"
del "%TEMP%\!APP_NAME!-secret.yaml" >nul 2>&1
if !SECRET_APPLY_RESULT! neq 0 goto :failed

echo Applying the deployment, service and ingress
kubectl apply -f kubernetes/deployment.yaml
if !ERRORLEVEL! neq 0 goto :failed
kubectl apply -f kubernetes/service.yaml
if !ERRORLEVEL! neq 0 goto :failed
kubectl apply -f kubernetes/ingress.yaml
if !ERRORLEVEL! neq 0 goto :failed

echo Waiting for the rollout, Windows images are large and this can take several minutes
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=900s
if !ERRORLEVEL! neq 0 goto :failed

kubectl get pods,svc,ingress -n !NAMESPACE!
echo The application URL is the load balancer address of the ingress shown above, with the path /health for the health check
echo === Deployment finished ===
echo To roll back, run kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
endlocal
exit /b 0

:failed
echo Deployment failed. To inspect and roll back
echo   kubectl describe pods -n !NAMESPACE!
echo   kubectl logs deployment/!APP_NAME! -n !NAMESPACE!
echo   kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
exit /b 1
