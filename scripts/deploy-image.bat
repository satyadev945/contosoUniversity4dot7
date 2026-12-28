@echo off & setlocal enabledelayedexpansion
rem Deploy the pushed dotnet-mssql-mono image to AWS EKS.
rem Run from the repository root: scripts\deploy-image.bat
rem Needs the AWS CLI and kubectl, and an EKS cluster with a Windows node group
rem and the AWS Load Balancer Controller installed.

set "APP_NAME=dotnet-mssql-mono"
set "NAMESPACE=dotnet-mssql-mono"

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

echo === Deploy !APP_NAME! to AWS EKS ===
set /p AWS_REGION="Enter the AWS region, for example us-east-1: "
set /p CLUSTER_NAME="Enter the EKS cluster name: "
set /p IMAGE_URI="Enter the image URI, with registry and tag: "
if "!AWS_REGION!"=="" (echo The region is required & exit /b 1)
if "!CLUSTER_NAME!"=="" (echo The cluster name is required & exit /b 1)
if "!IMAGE_URI!"=="" (echo The image URI is required & exit /b 1)

set "DB_SERVER="
set "DB_NAME="
set "DB_USER="
set "DB_PASSWORD="
set /p DB_SERVER="Enter value for DB_SERVER (or press Enter to skip): "
set /p DB_NAME="Enter value for DB_NAME (or press Enter to skip): "
set /p DB_USER="Enter value for DB_USER (or press Enter to skip): "
echo The next value is the SQL Server password and is not echoed back by this script, but cmd shows what you type
set /p DB_PASSWORD="Enter value for DB_PASSWORD (or press Enter to skip): "

echo Configuring kubectl for cluster !CLUSTER_NAME! in !AWS_REGION!
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (
  echo Could not configure kubectl. Check the region, the cluster name and your IAM permissions
  exit /b 1
)

kubectl cluster-info
if !ERRORLEVEL! neq 0 (
  echo kubectl cannot reach the cluster
  exit /b 1
)

echo Applying the namespace
kubectl apply -f kubernetes\namespace.yaml
if !ERRORLEVEL! neq 0 goto :failed

echo Creating the Secret !APP_NAME!-secrets
kubectl create secret generic !APP_NAME!-secrets -n !NAMESPACE! --from-literal=DB_PASSWORD="!DB_PASSWORD!" --dry-run=client -o yaml | kubectl apply -f -
if !ERRORLEVEL! neq 0 goto :failed

echo Filling in the placeholders in kubernetes\deployment.yaml
powershell -NoProfile -Command "$f='kubernetes\deployment.yaml'; $t=[IO.File]::ReadAllText($f); $t=$t.Replace('{{IMAGE_URI}}',$env:IMAGE_URI).Replace('{{NAMESPACE}}',$env:NAMESPACE).Replace('{{DB_SERVER}}',$env:DB_SERVER).Replace('{{DB_NAME}}',$env:DB_NAME).Replace('{{DB_USER}}',$env:DB_USER); [IO.File]::WriteAllText($f,$t)"
if !ERRORLEVEL! neq 0 goto :failed

echo Applying the deployment, the service and the ingress
kubectl apply -f kubernetes\deployment.yaml
if !ERRORLEVEL! neq 0 goto :failed
kubectl apply -f kubernetes\service.yaml
if !ERRORLEVEL! neq 0 goto :failed
kubectl apply -f kubernetes\ingress.yaml
if !ERRORLEVEL! neq 0 goto :failed

echo Waiting for the rollout. Windows pods can take several minutes to pull the image
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=900s
if !ERRORLEVEL! neq 0 goto :failed

echo.
kubectl get pods,svc,ingress -n !NAMESPACE!

set "TRIES=0"
set "TMP_HOST=%TEMP%\dotnet-mssql-mono-ingress.txt"
:waitingress
set "INGRESS_HOST="
kubectl get ingress !APP_NAME!-ingress -n !NAMESPACE! -o jsonpath="{.status.loadBalancer.ingress[0].hostname}" > "!TMP_HOST!" 2>nul
set /p INGRESS_HOST=<"!TMP_HOST!"
if not "!INGRESS_HOST!"=="" goto :showurl
set /a TRIES+=1
if !TRIES! geq 10 goto :nourl
echo Waiting for the load balancer address
timeout /t 15 /nobreak >nul
goto :waitingress

:showurl
echo Application URL is http://!INGRESS_HOST!
echo The ingress rule matches the host !APP_NAME!.example.com, so send that Host header or point your DNS name at the address above
goto :done

:nourl
echo The load balancer address is not ready yet. Check with kubectl get ingress -n !NAMESPACE!

:done
echo Deployment finished. To roll back run kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
endlocal
exit /b 0

:failed
echo Deployment failed. To roll back or inspect run these commands
echo   kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
echo   kubectl describe pods -n !NAMESPACE!
echo   kubectl logs deployment/!APP_NAME! -n !NAMESPACE!
exit /b 1
