@echo off
setlocal enabledelayedexpansion
rem Deploys the Defender-1 image to an AWS EKS cluster (Windows node group required).
rem Run from the repository root, scripts\deploy-image.bat

set "APP_NAME=defender-1"
set "NAMESPACE=defender-1"

where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (
  echo The AWS CLI is required
  exit /b 1
)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (
  echo kubectl is required
  exit /b 1
)

set /p AWS_REGION="Enter the AWS region (for example us-east-1): "
set /p CLUSTER_NAME="Enter the EKS cluster name: "
set /p IMAGE_URI="Enter the image URI (registry/repository and tag): "
if "!AWS_REGION!"=="" (echo Region is required & exit /b 1)
if "!CLUSTER_NAME!"=="" (echo Cluster name is required & exit /b 1)
if "!IMAGE_URI!"=="" (echo Image URI is required & exit /b 1)

set "APPINSIGHTS_INSTRUMENTATIONKEY="
set /p APPINSIGHTS_INSTRUMENTATIONKEY="Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip): "

echo Configuring kubectl for cluster !CLUSTER_NAME! in !AWS_REGION!
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (
  echo Could not configure kubectl for the cluster
  exit /b 1
)
kubectl cluster-info
if !ERRORLEVEL! neq 0 (
  echo kubectl cannot reach the cluster
  exit /b 1
)

echo Applying the namespace
kubectl apply -f kubernetes\namespace.yaml
if !ERRORLEVEL! neq 0 (
  echo Namespace apply failed
  exit /b 1
)

echo Creating the secret !APP_NAME!-secrets
kubectl create secret generic !APP_NAME!-secrets -n !NAMESPACE! --from-literal=appinsights-instrumentation-key="!APPINSIGHTS_INSTRUMENTATIONKEY!" --dry-run=client -o yaml | kubectl apply -f -
if !ERRORLEVEL! neq 0 (
  echo Secret creation failed
  exit /b 1
)

echo Filling in the placeholders of kubernetes\deployment.yaml
powershell -NoProfile -Command "(Get-Content -Raw 'kubernetes\deployment.yaml').Replace('{{IMAGE_URI}}', $env:IMAGE_URI).Replace('{{NAMESPACE}}', $env:NAMESPACE) | Set-Content -NoNewline 'kubernetes\deployment.yaml'"
if !ERRORLEVEL! neq 0 (
  echo Placeholder replacement failed
  exit /b 1
)

echo Applying the deployment, service and ingress
kubectl apply -f kubernetes\deployment.yaml
if !ERRORLEVEL! neq 0 (
  echo Deployment apply failed
  exit /b 1
)
kubectl apply -f kubernetes\service.yaml
if !ERRORLEVEL! neq 0 (
  echo Service apply failed
  exit /b 1
)
kubectl apply -f kubernetes\ingress.yaml
if !ERRORLEVEL! neq 0 (
  echo Ingress apply failed
  exit /b 1
)

echo Waiting for the rollout (Windows images can take several minutes to pull)
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=900s
if !ERRORLEVEL! neq 0 (
  echo The rollout did not finish
  echo Roll back with kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
  echo Inspect with kubectl describe pods -n !NAMESPACE!
  exit /b 1
)

kubectl get pods,svc,ingress -n !NAMESPACE!
echo The application URL is the load balancer address of the ingress, shown in the ADDRESS column above
echo Check it later with kubectl get ingress !APP_NAME!-ingress -n !NAMESPACE!
echo To roll back later use kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
endlocal
