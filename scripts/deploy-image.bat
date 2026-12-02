@echo off & setlocal enabledelayedexpansion
rem Deploy the pushed ContosoUniversity image to AWS EKS (Windows node group required).
rem Run from the repository root: scripts\deploy-image.bat
rem Requires the AWS CLI and kubectl.

set "APP_NAME=contosouniversity"
set "NAMESPACE=contosouniversity"

echo === Deploy !APP_NAME! to AWS EKS ===

where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (echo The AWS CLI is not installed & exit /b 1)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (echo kubectl is not installed & exit /b 1)

set /p AWS_REGION="Enter the AWS region (for example us-east-1): "
set /p CLUSTER_NAME="Enter the EKS cluster name: "
set /p IMAGE_URI="Enter the image URI (registry/repository and tag, as printed by build-push.bat): "

if "!AWS_REGION!"=="" (echo The region is required & exit /b 1)
if "!CLUSTER_NAME!"=="" (echo The cluster name is required & exit /b 1)
if "!IMAGE_URI!"=="" (echo The image URI is required & exit /b 1)

rem Credential: stored only in the Kubernetes Secret. cmd cannot hide typed input, so use a private terminal.
set /p APPINSIGHTS_INSTRUMENTATIONKEY="Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip): "

echo [1/6] Configuring kubectl for the cluster !CLUSTER_NAME!
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (echo aws eks update-kubeconfig failed. Check the region, the cluster name and your IAM permissions & exit /b 1)
kubectl cluster-info
if !ERRORLEVEL! neq 0 (echo kubectl cannot reach the cluster & exit /b 1)

echo [2/6] Creating the namespace
kubectl apply -f kubernetes\namespace.yaml
if !ERRORLEVEL! neq 0 (echo Applying namespace.yaml failed & exit /b 1)

echo [3/6] Creating the Secret !APP_NAME!-secrets
kubectl create secret generic !APP_NAME!-secrets -n !NAMESPACE! --from-literal=APPINSIGHTS_INSTRUMENTATIONKEY="!APPINSIGHTS_INSTRUMENTATIONKEY!" --dry-run=client -o yaml > "%TEMP%\cu-secret.yaml"
if !ERRORLEVEL! neq 0 (echo Creating the Secret manifest failed & exit /b 1)
kubectl apply -f "%TEMP%\cu-secret.yaml"
set "SECRET_STATUS=!ERRORLEVEL!"
del "%TEMP%\cu-secret.yaml"
if !SECRET_STATUS! neq 0 (echo Applying the Secret failed & exit /b 1)

echo [4/6] Filling in the placeholders
copy /y kubernetes\deployment.yaml "%TEMP%\cu-deployment.template.yaml" >nul
powershell -NoProfile -Command "(Get-Content -Raw 'kubernetes\deployment.yaml').Replace('{{IMAGE_URI}}','!IMAGE_URI!').Replace('{{NAMESPACE}}','!NAMESPACE!') | Set-Content -NoNewline 'kubernetes\deployment.yaml'"
if !ERRORLEVEL! neq 0 (
  copy /y "%TEMP%\cu-deployment.template.yaml" kubernetes\deployment.yaml >nul
  echo Replacing the placeholders failed
  exit /b 1
)

echo [5/6] Applying the manifests
kubectl apply -f kubernetes\deployment.yaml
set "DEPLOY_STATUS=!ERRORLEVEL!"
copy /y "%TEMP%\cu-deployment.template.yaml" kubernetes\deployment.yaml >nul
del "%TEMP%\cu-deployment.template.yaml"
if !DEPLOY_STATUS! neq 0 (echo Applying deployment.yaml failed & exit /b 1)
kubectl apply -f kubernetes\service.yaml
if !ERRORLEVEL! neq 0 (echo Applying service.yaml failed & exit /b 1)
kubectl apply -f kubernetes\ingress.yaml
if !ERRORLEVEL! neq 0 (echo Applying ingress.yaml failed & exit /b 1)

echo [6/6] Waiting for the rollout (Windows images can take several minutes to pull)
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=900s
if !ERRORLEVEL! neq 0 (
  echo The rollout failed or timed out
  echo Inspect with kubectl describe pods -n !NAMESPACE! and kubectl logs deployment/!APP_NAME! -n !NAMESPACE!
  echo Roll back with kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
  exit /b 1
)

kubectl get pods,svc,ingress -n !NAMESPACE!
kubectl get ingress !APP_NAME!-ingress -n !NAMESPACE! -o jsonpath="{.status.loadBalancer.ingress[0].hostname}"
echo.
echo The application URL is http, then the load balancer host printed above, then a slash. Health check path is /health
echo Rollback if needed with kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
endlocal
