@echo off & setlocal enabledelayedexpansion
rem Deploy the pushed res-dotnet image to AWS EKS.
rem Run from the repository root with scripts\deploy-image.bat
rem Needs the AWS CLI and kubectl, and a cluster with a Windows node group.

set "APP_NAME=res-dotnet"
set "NAMESPACE=res-dotnet"

echo === Deploying !APP_NAME! to AWS EKS ===

where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (
  echo Error - the AWS CLI is not installed or not on the PATH
  exit /b 1
)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (
  echo Error - kubectl is not installed or not on the PATH
  exit /b 1
)

set "AWS_REGION="
set "CLUSTER_NAME="
set "IMAGE_URI="
set "APPINSIGHTS_INSTRUMENTATIONKEY="
set /p AWS_REGION="Enter the AWS region, for example us-east-1: "
set /p CLUSTER_NAME="Enter the EKS cluster name: "
set /p IMAGE_URI="Enter the full image URI with registry and tag: "
if "!AWS_REGION!"=="" (
  echo Error - the AWS region is required
  exit /b 1
)
if "!CLUSTER_NAME!"=="" (
  echo Error - the cluster name is required
  exit /b 1
)
if "!IMAGE_URI!"=="" (
  echo Error - the image URI is required
  exit /b 1
)

rem Environment variables of the application's configuration, each a placeholder in deployment.yaml
set /p APPINSIGHTS_INSTRUMENTATIONKEY="Enter value for APPINSIGHTS_INSTRUMENTATIONKEY, or press Enter to skip: "

rem The application reads no credentials from its environment, so no Secret values are asked for.
rem If you add credentials, create the Secret after the namespace and before the deployment with
rem kubectl create secret generic res-dotnet-secrets -n res-dotnet --from-literal=KEY=VALUE --dry-run=client -o yaml, piped to kubectl apply -f -

echo Step 1 of 6 - configuring kubectl for the EKS cluster...
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (
  echo Could not configure kubectl, check the region, the cluster name and your AWS credentials
  exit /b 1
)
kubectl cluster-info
if !ERRORLEVEL! neq 0 (
  echo Cannot reach the cluster
  exit /b 1
)

echo Step 2 of 6 - replacing the placeholders in kubernetes\deployment.yaml...
set "PS_FILE=kubernetes\deployment.yaml"
powershell -NoProfile -Command "$f = $env:PS_FILE; $c = Get-Content -Raw $f; $c = $c.Replace('{{IMAGE_URI}}', $env:IMAGE_URI).Replace('{{NAMESPACE}}', $env:NAMESPACE).Replace('{{APPINSIGHTS_INSTRUMENTATIONKEY}}', [string]$env:APPINSIGHTS_INSTRUMENTATIONKEY); [System.IO.File]::WriteAllText((Resolve-Path $f).Path, $c)"
if !ERRORLEVEL! neq 0 (
  echo Replacing the placeholders failed
  exit /b 1
)

echo Step 3 of 6 - applying the namespace...
kubectl apply -f kubernetes\namespace.yaml
if !ERRORLEVEL! neq 0 goto failed

echo Step 4 of 6 - applying the deployment...
kubectl apply -f kubernetes\deployment.yaml
if !ERRORLEVEL! neq 0 goto failed

echo Step 5 of 6 - applying the service and the ingress...
kubectl apply -f kubernetes\service.yaml
if !ERRORLEVEL! neq 0 goto failed
kubectl apply -f kubernetes\ingress.yaml
if !ERRORLEVEL! neq 0 goto failed

echo Step 6 of 6 - waiting for the rollout, Windows images are large and this can take several minutes...
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=900s
if !ERRORLEVEL! neq 0 goto failed

echo.
kubectl get pods,svc,ingress -n !NAMESPACE!

echo.
echo Reading the load balancer address of the ingress...
set "INGRESS_HOST="
set "TMP_OUT=%TEMP%\res-dotnet-ingress.txt"
set /a TRIES=0
:wait_ingress
kubectl get ingress !APP_NAME!-ingress -n !NAMESPACE! -o jsonpath="{.status.loadBalancer.ingress[0].hostname}" > "!TMP_OUT!" 2>nul
set "INGRESS_HOST="
set /p INGRESS_HOST=<"!TMP_OUT!"
if not "!INGRESS_HOST!"=="" goto ingress_ready
set /a TRIES+=1
if !TRIES! geq 12 goto ingress_pending
timeout /t 10 /nobreak >nul
goto wait_ingress

:ingress_ready
del "!TMP_OUT!" >nul 2>&1
echo Application address is !INGRESS_HOST! over plain HTTP on port 80
echo The ingress rule matches the host !APP_NAME!.example.com, send that Host header or point DNS at the load balancer.
goto done

:ingress_pending
del "!TMP_OUT!" >nul 2>&1
echo The load balancer address is not ready yet. Check later with kubectl get ingress -n !NAMESPACE!

:done
echo Deployment completed
echo To roll back, run kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
endlocal
exit /b 0

:failed
echo.
echo Deployment failed. To roll back
echo   kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
echo   kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE!
echo To inspect the failure
echo   kubectl describe pods -n !NAMESPACE!
echo   kubectl logs deployment/!APP_NAME! -n !NAMESPACE!
exit /b 1
