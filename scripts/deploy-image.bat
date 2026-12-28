@echo off & setlocal enabledelayedexpansion
rem Deploy the pushed image to AWS EKS with kubectl.
rem Run from the repository root with scripts\deploy-image.bat

set "APP_NAME=retest-dotnet-with-mssql-db"
set "NAMESPACE=retest-dotnet-with-mssql-db"
set "SECRET_NAME=retest-dotnet-with-mssql-db-secrets"
set "TEMPLATE_COPY=%TEMP%\retest-dotnet-with-mssql-db-deployment-template.yaml"

echo === Deploy !APP_NAME! to AWS EKS ===

where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (echo The AWS CLI is not installed or not on the PATH & exit /b 1)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (echo kubectl is not installed or not on the PATH & exit /b 1)
where powershell >nul 2>&1
if !ERRORLEVEL! neq 0 (echo PowerShell is required & exit /b 1)

if not exist kubernetes\namespace.yaml (echo kubernetes\namespace.yaml not found. Run this script from the repository root & exit /b 1)
if not exist kubernetes\deployment.yaml (echo kubernetes\deployment.yaml not found & exit /b 1)
if not exist kubernetes\service.yaml (echo kubernetes\service.yaml not found & exit /b 1)
if not exist kubernetes\ingress.yaml (echo kubernetes\ingress.yaml not found & exit /b 1)

set AWS_REGION=
set CLUSTER_NAME=
set IMAGE_URI=
set /p AWS_REGION="Enter the AWS region (for example us-east-1): "
set /p CLUSTER_NAME="Enter the EKS cluster name: "
set /p IMAGE_URI="Enter the full image URI with registry and tag: "
if "!AWS_REGION!"=="" (echo The AWS region is required & exit /b 1)
if "!CLUSTER_NAME!"=="" (echo The cluster name is required & exit /b 1)
if "!IMAGE_URI!"=="" (echo The image URI is required & exit /b 1)

set DB_SERVER=
set DB_NAME=
set DB_USER=
set /p DB_SERVER="Enter value for DB_SERVER (or press Enter to skip): "
set /p DB_NAME="Enter value for DB_NAME (or press Enter to skip): "
set /p DB_USER="Enter value for DB_USER (or press Enter to skip): "

rem Keep the template, the placeholders are filled in place and put back at the end
copy /y kubernetes\deployment.yaml "!TEMPLATE_COPY!" >nul
if !ERRORLEVEL! neq 0 (echo Could not copy the deployment template & exit /b 1)

echo Step 1 configuring kubectl for the cluster !CLUSTER_NAME!...
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (echo Could not configure kubectl. Check the AWS credentials, the region and the cluster name & exit /b 1)
kubectl cluster-info || exit /b 1

echo Step 2 creating the namespace...
kubectl apply -f kubernetes\namespace.yaml
if !ERRORLEVEL! neq 0 (echo Could not apply namespace.yaml & exit /b 1)

echo Step 3 creating the Secret !SECRET_NAME!...
powershell -NoProfile -Command "$s = Read-Host 'Enter value for DB_PASSWORD (input is hidden, or press Enter to skip)' -AsSecureString; $p = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)); kubectl create secret generic $env:SECRET_NAME -n $env:NAMESPACE ('--from-literal=DB_USER=' + $env:DB_USER) ('--from-literal=DB_PASSWORD=' + $p) --dry-run=client -o yaml | kubectl apply -f -; if ($LASTEXITCODE -ne 0) { exit 1 }"
if !ERRORLEVEL! neq 0 (echo Could not create the Secret & exit /b 1)

echo Step 4 filling in the placeholders of kubernetes\deployment.yaml...
powershell -NoProfile -Command "$c = Get-Content -Raw kubernetes/deployment.yaml; $c = $c.Replace('{{IMAGE_URI}}', $env:IMAGE_URI).Replace('{{NAMESPACE}}', $env:NAMESPACE).Replace('{{DB_SERVER}}', $env:DB_SERVER).Replace('{{DB_NAME}}', $env:DB_NAME); Set-Content -Path kubernetes/deployment.yaml -Value $c -NoNewline -Encoding ascii"
if !ERRORLEVEL! neq 0 (echo Could not fill in the placeholders & copy /y "!TEMPLATE_COPY!" kubernetes\deployment.yaml >nul & exit /b 1)

echo Step 5 applying the manifests...
kubectl apply -f kubernetes\deployment.yaml
if !ERRORLEVEL! neq 0 (echo Could not apply deployment.yaml & copy /y "!TEMPLATE_COPY!" kubernetes\deployment.yaml >nul & exit /b 1)
copy /y "!TEMPLATE_COPY!" kubernetes\deployment.yaml >nul
del "!TEMPLATE_COPY!" >nul 2>&1
kubectl apply -f kubernetes\service.yaml
if !ERRORLEVEL! neq 0 (echo Could not apply service.yaml & exit /b 1)
kubectl apply -f kubernetes\ingress.yaml
if !ERRORLEVEL! neq 0 (echo Could not apply ingress.yaml & exit /b 1)

echo Step 6 waiting for the rollout. Windows pods can take several minutes to start...
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=900s
if !ERRORLEVEL! neq 0 (
  echo The rollout did not finish
  echo Rollback instructions
  echo   kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
  echo   kubectl describe pods -n !NAMESPACE!
  echo   kubectl logs deployment/!APP_NAME! -n !NAMESPACE!
  echo   To remove everything run kubectl delete namespace !NAMESPACE!
  exit /b 1
)

echo Step 7 the deployed resources
kubectl get pods,svc,ingress -n !NAMESPACE!

set ALB_HOST=
kubectl get ingress !APP_NAME!-ingress -n !NAMESPACE! -o jsonpath="{.status.loadBalancer.ingress[0].hostname}" > "%TEMP%\retest-alb-host.txt" 2>nul
set /p ALB_HOST=<"%TEMP%\retest-alb-host.txt"
del "%TEMP%\retest-alb-host.txt" >nul 2>&1
if "!ALB_HOST!"=="" (
  echo The load balancer address is not ready yet. Run kubectl get ingress -n !NAMESPACE!
) else (
  echo Application URL, with http in front, is !ALB_HOST!
)
echo The ingress host rule is !APP_NAME!.example.com. Point your DNS name at the load balancer address
echo === Done ===
endlocal
