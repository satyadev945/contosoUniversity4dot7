@echo off
setlocal enabledelayedexpansion
rem Deploys the ContosoUniversity image to AWS EKS (Windows node group) with kubectl.
rem Run from the repository root with scripts\deploy-image.bat

set "APP_NAME=contosouniversity"
set "NAMESPACE=contosouniversity"

echo === Deploy !APP_NAME! to AWS EKS ===

where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (
  echo The AWS CLI is required but not installed
  exit /b 1
)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (
  echo kubectl is required but not installed
  exit /b 1
)

set /p AWS_REGION="Enter the AWS region, for example us-east-1 "
set /p CLUSTER_NAME="Enter the EKS cluster name "
set /p IMAGE_URI="Enter the image URI, registry/repository and tag, as pushed by build-push.bat "
if "!AWS_REGION!"=="" (
  echo The region, the cluster name and the image URI are required
  exit /b 1
)
if "!CLUSTER_NAME!"=="" (
  echo The region, the cluster name and the image URI are required
  exit /b 1
)
if "!IMAGE_URI!"=="" (
  echo The region, the cluster name and the image URI are required
  exit /b 1
)

set "APPINSIGHTS_INSTRUMENTATIONKEY="
set /p APPINSIGHTS_INSTRUMENTATIONKEY="Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip) "
set "SCHOOLCONTEXT_CONNECTION_STRING="
echo The SQL Server connection string is typed visibly in a batch file. Use scripts\deploy-image.sh where you can hide it.
set /p SCHOOLCONTEXT_CONNECTION_STRING="Enter value for SCHOOLCONTEXT_CONNECTION_STRING "
if "!SCHOOLCONTEXT_CONNECTION_STRING!"=="" (
  echo SCHOOLCONTEXT_CONNECTION_STRING is required
  exit /b 1
)

echo --- Configuring kubectl for the cluster ---
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (
  echo Could not configure kubectl, check the region, the cluster name and your AWS credentials
  exit /b 1
)
kubectl cluster-info
if !ERRORLEVEL! neq 0 (
  echo The cluster does not answer
  exit /b 1
)

echo --- Filling the placeholders ---
powershell -NoProfile -Command "(Get-Content kubernetes\deployment.yaml -Raw).Replace('{{IMAGE_URI}}', $env:IMAGE_URI).Replace('{{NAMESPACE}}', $env:NAMESPACE).Replace('{{APPINSIGHTS_INSTRUMENTATIONKEY}}', $env:APPINSIGHTS_INSTRUMENTATIONKEY) | Set-Content kubernetes\deployment.yaml -NoNewline"
if !ERRORLEVEL! neq 0 (
  echo Filling the placeholders failed
  exit /b 1
)

echo --- Applying the namespace ---
kubectl apply -f kubernetes\namespace.yaml
if !ERRORLEVEL! neq 0 (
  echo Applying the namespace failed
  exit /b 1
)

echo --- Creating the Secret !APP_NAME!-secrets ---
kubectl create secret generic !APP_NAME!-secrets -n !NAMESPACE! --from-literal=SCHOOLCONTEXT_CONNECTION_STRING="!SCHOOLCONTEXT_CONNECTION_STRING!" --dry-run=client -o yaml > "%TEMP%\!APP_NAME!-secret.yaml"
if !ERRORLEVEL! neq 0 (
  echo Creating the Secret failed
  exit /b 1
)
kubectl apply -f "%TEMP%\!APP_NAME!-secret.yaml"
set "SECRET_STATUS=!ERRORLEVEL!"
del "%TEMP%\!APP_NAME!-secret.yaml"
if !SECRET_STATUS! neq 0 (
  echo Applying the Secret failed
  exit /b 1
)

echo --- Applying the deployment, the service and the ingress ---
kubectl apply -f kubernetes\deployment.yaml
if !ERRORLEVEL! neq 0 (
  echo Applying the deployment failed
  exit /b 1
)
kubectl apply -f kubernetes\service.yaml
if !ERRORLEVEL! neq 0 (
  echo Applying the service failed
  exit /b 1
)
kubectl apply -f kubernetes\ingress.yaml
if !ERRORLEVEL! neq 0 (
  echo Applying the ingress failed
  exit /b 1
)

echo --- Waiting for the rollout, Windows images can take several minutes to pull ---
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=900s
if !ERRORLEVEL! neq 0 (
  echo The rollout failed. To go back to the previous version run
  echo   kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
  echo To look at the cause run
  echo   kubectl describe pods -n !NAMESPACE!
  exit /b 1
)

kubectl get pods,svc,ingress -n !NAMESPACE!
echo Application URL, the hostname of the load balancer shown by the next command
kubectl get ingress !APP_NAME!-ingress -n !NAMESPACE! -o jsonpath="{.status.loadBalancer.ingress[0].hostname}"
echo.
echo The ingress rule matches the host !APP_NAME!.example.com, send that Host header or point a DNS record at the load balancer.
echo The placeholders in kubernetes\deployment.yaml are now filled, restore the file with your version control before the next deployment.
echo To roll back later run kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
endlocal
