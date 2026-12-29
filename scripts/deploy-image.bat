@echo off & setlocal enabledelayedexpansion
rem Deploy the pushed image to AWS EKS - a Windows node pool is required.
rem Run from the repository root with scripts\deploy-image.bat

set "PROJECT_NAME=dotnet10-upgrade-mssql-db"
set "NAME=%PROJECT_NAME%"
set "NAMESPACE=%PROJECT_NAME%"
set "TMP_OUT=%TEMP%\deploy-image-out.txt"

where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (echo The AWS CLI is not installed or not on the PATH & exit /b 1)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (echo kubectl is not installed or not on the PATH & exit /b 1)

echo === Deploy !NAME! to AWS EKS ===
set /p AWS_REGION="Enter the AWS region, for example us-east-1: "
set /p CLUSTER_NAME="Enter the EKS cluster name: "
set /p IMAGE_URI="Enter the image URI with registry, repository and tag: "

if "!AWS_REGION!"=="" (echo The AWS region is required & exit /b 1)
if "!CLUSTER_NAME!"=="" (echo The cluster name is required & exit /b 1)
if "!IMAGE_URI!"=="" (echo The image URI is required & exit /b 1)

set "DB_SERVER="
set "DB_NAME="
set "APPINSIGHTS_INSTRUMENTATIONKEY="
set /p DB_SERVER="Enter value for DB_SERVER (or press Enter to skip): "
set /p DB_NAME="Enter value for DB_NAME (or press Enter to skip): "
set /p APPINSIGHTS_INSTRUMENTATIONKEY="Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip): "

rem The credentials are read without echo through PowerShell.
set "DB_USER="
set "DB_PASSWORD="
powershell -NoProfile -Command "$s=Read-Host 'Enter value for DB_USER (hidden, or press Enter to skip)' -AsSecureString; [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))" > "!TMP_OUT!"
set /p DB_USER=<"!TMP_OUT!"
powershell -NoProfile -Command "$s=Read-Host 'Enter value for DB_PASSWORD (hidden, or press Enter to skip)' -AsSecureString; [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))" > "!TMP_OUT!"
set /p DB_PASSWORD=<"!TMP_OUT!"
del "!TMP_OUT!" >nul 2>&1

echo Step 1 of 7 - configuring kubectl for the EKS cluster
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (echo aws eks update-kubeconfig failed - check the region, the cluster name and your IAM permissions & goto failed)
kubectl cluster-info
if !ERRORLEVEL! neq 0 (echo kubectl cannot reach the cluster & goto failed)

echo Checking for Windows nodes
kubectl get nodes -l kubernetes.io/os=windows --no-headers 2>nul | findstr /r "." >nul
if !ERRORLEVEL! neq 0 (echo WARNING - no Windows node found in the cluster. The pods stay Pending until a Windows node group exists.)

echo Step 2 of 7 - replacing the placeholders in kubernetes\deployment.yaml
call :replace_placeholder "{{IMAGE_URI}}" "!IMAGE_URI!"
if !ERRORLEVEL! neq 0 goto failed
call :replace_placeholder "{{NAMESPACE}}" "!NAMESPACE!"
if !ERRORLEVEL! neq 0 goto failed
call :replace_placeholder "{{DB_SERVER}}" "!DB_SERVER!"
if !ERRORLEVEL! neq 0 goto failed
call :replace_placeholder "{{DB_NAME}}" "!DB_NAME!"
if !ERRORLEVEL! neq 0 goto failed
call :replace_placeholder "{{APPINSIGHTS_INSTRUMENTATIONKEY}}" "!APPINSIGHTS_INSTRUMENTATIONKEY!"
if !ERRORLEVEL! neq 0 goto failed

echo Step 3 of 7 - applying the namespace
kubectl apply -f kubernetes\namespace.yaml
if !ERRORLEVEL! neq 0 (echo Could not apply namespace.yaml & goto failed)

echo Step 4 of 7 - creating the Secret !NAME!-secrets
kubectl create secret generic !NAME!-secrets -n !NAMESPACE! --from-literal=DB_USER="!DB_USER!" --from-literal=DB_PASSWORD="!DB_PASSWORD!" --dry-run=client -o yaml | kubectl apply -f -
if !ERRORLEVEL! neq 0 (echo Could not create the Secret & goto failed)

echo Step 5 of 7 - applying the deployment, the service and the ingress
kubectl apply -f kubernetes\deployment.yaml
if !ERRORLEVEL! neq 0 (echo Could not apply deployment.yaml & goto failed)
kubectl apply -f kubernetes\service.yaml
if !ERRORLEVEL! neq 0 (echo Could not apply service.yaml & goto failed)
kubectl apply -f kubernetes\ingress.yaml
if !ERRORLEVEL! neq 0 (echo Could not apply ingress.yaml - is the AWS Load Balancer Controller installed & goto failed)

echo Step 6 of 7 - waiting for the rollout, Windows pods can take several minutes to start
kubectl rollout status deployment/!NAME! -n !NAMESPACE! --timeout=600s
if !ERRORLEVEL! neq 0 (echo The rollout did not finish & goto failed)

echo Step 7 of 7 - deployment status
kubectl get pods,svc,ingress -n !NAMESPACE!

kubectl get ingress !NAME!-ingress -n !NAMESPACE! -o jsonpath="{.status.loadBalancer.ingress[0].hostname}" > "!TMP_OUT!" 2>nul
set "INGRESS_HOST="
set /p INGRESS_HOST=<"!TMP_OUT!"
del "!TMP_OUT!" >nul 2>&1
if defined INGRESS_HOST (
  echo Application URL host is !INGRESS_HOST! - open it over HTTP on port 80
  echo The ingress rule matches the host !NAME!.example.com - send that Host header or point your DNS name at the load balancer.
) else (
  echo The load balancer address is not ready yet. Run kubectl get ingress -n !NAMESPACE!
)

echo Deployment finished.
echo To roll back, run kubectl rollout undo deployment/!NAME! -n !NAMESPACE!
endlocal
exit /b 0

:replace_placeholder
set "PH=%~1"
set "PHVAL=%~2"
powershell -NoProfile -Command "$f=(Resolve-Path 'kubernetes\deployment.yaml').Path; $t=[IO.File]::ReadAllText($f); $t=$t.Replace($env:PH,$env:PHVAL); [IO.File]::WriteAllText($f,$t,(New-Object Text.UTF8Encoding($false)))"
if !ERRORLEVEL! neq 0 (echo Could not replace the placeholder & exit /b 1)
exit /b 0

:failed
echo.
echo === Deployment failed ===
echo Rollback instructions
echo   kubectl rollout undo deployment/!NAME! -n !NAMESPACE!
echo   kubectl rollout status deployment/!NAME! -n !NAMESPACE!
echo   kubectl describe pods -n !NAMESPACE!
echo   kubectl logs deployment/!NAME! -n !NAMESPACE!
echo To remove everything, run kubectl delete namespace !NAMESPACE!
endlocal
exit /b 1
