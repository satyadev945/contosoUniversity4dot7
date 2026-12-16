@echo off & setlocal enabledelayedexpansion
rem Deploys the msql-mono-4 image to AWS EKS with kubectl.
rem Run from the repository root: scripts\deploy-image.bat
rem Needs the AWS CLI and kubectl, and an EKS cluster with a Windows node group.

set "APP_NAME=msql-mono-4"
set "NAMESPACE=msql-mono-4"

echo === Deploy !APP_NAME! to AWS EKS ===

where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (echo The AWS CLI is required but not installed & exit /b 1)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (echo kubectl is required but not installed & exit /b 1)

set /p AWS_REGION="Enter the AWS region, for example us-east-1: "
set /p CLUSTER_NAME="Enter the EKS cluster name: "
set /p IMAGE_URI="Enter the image URI, registry/repository and tag: "

if "!AWS_REGION!"=="" (
  echo The AWS region is required
  exit /b 1
)
if "!CLUSTER_NAME!"=="" (
  echo The EKS cluster name is required
  exit /b 1
)
if "!IMAGE_URI!"=="" (
  echo The image URI is required
  exit /b 1
)

rem The application reads no environment variables and holds no credential today.
rem When it needs one, add a prompt here, a "{{NAME}}" placeholder in kubernetes\deployment.yaml,
rem and create the Secret msql-mono-4-secrets with kubectl create secret generic before the deployment is applied.

echo Configuring kubectl for cluster !CLUSTER_NAME! in !AWS_REGION!
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (echo Could not configure kubectl. Check the region, the cluster name and your IAM permissions & exit /b 1)

kubectl cluster-info
if !ERRORLEVEL! neq 0 (echo The cluster is not reachable & exit /b 1)

set "NODE_FILE=%TEMP%\msql-mono-4-nodes.txt"
kubectl get nodes -l kubernetes.io/os=windows -o name > "!NODE_FILE!" 2>nul
set "WIN_NODE="
set /p WIN_NODE=<"!NODE_FILE!"
del "!NODE_FILE!" >nul 2>&1
if "!WIN_NODE!"=="" echo WARNING - the cluster has no Windows nodes. The pods stay Pending until a Windows node group is added

echo Replacing the placeholders
powershell -NoProfile -Command "(Get-Content -Raw 'kubernetes\deployment.yaml').Replace('{{IMAGE_URI}}', '!IMAGE_URI!').Replace('{{NAMESPACE}}', '!NAMESPACE!') | Set-Content -NoNewline 'kubernetes\deployment.yaml'"
if !ERRORLEVEL! neq 0 (echo Replacing the placeholders failed & exit /b 1)

echo Applying the manifests
kubectl apply -f kubernetes\namespace.yaml
if !ERRORLEVEL! neq 0 (echo Applying namespace.yaml failed & exit /b 1)
kubectl apply -f kubernetes\deployment.yaml
if !ERRORLEVEL! neq 0 (echo Applying deployment.yaml failed & exit /b 1)
kubectl apply -f kubernetes\service.yaml
if !ERRORLEVEL! neq 0 (echo Applying service.yaml failed & exit /b 1)
kubectl apply -f kubernetes\ingress.yaml
if !ERRORLEVEL! neq 0 (echo Applying ingress.yaml failed & exit /b 1)

echo Waiting for the rollout
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=900s
if !ERRORLEVEL! neq 0 (
  echo The rollout failed. To investigate and roll back
  echo   kubectl describe pods -n !NAMESPACE!
  echo   kubectl logs deployment/!APP_NAME! -n !NAMESPACE!
  echo   kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
  exit /b 1
)

kubectl get pods,svc,ingress -n !NAMESPACE!

set "HOST_FILE=%TEMP%\msql-mono-4-host.txt"
kubectl get ingress !APP_NAME!-ingress -n !NAMESPACE! -o jsonpath="{.status.loadBalancer.ingress[0].hostname}" > "!HOST_FILE!" 2>nul
set "INGRESS_HOST="
set /p INGRESS_HOST=<"!HOST_FILE!"
del "!HOST_FILE!" >nul 2>&1
if "!INGRESS_HOST!"=="" (
  echo The load balancer address is not ready yet. Run kubectl get ingress -n !NAMESPACE!
) else (
  echo Application URL - http://!INGRESS_HOST!
)
echo The ingress host rule is !APP_NAME!.example.com. Point your DNS at the load balancer or send that Host header
endlocal
