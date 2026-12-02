@echo off & setlocal enabledelayedexpansion
rem Deploys the pushed image of Retest-Msql-M-Mono-Cs -2 to an AWS EKS cluster with kubectl.
rem Run from the repository root. The cluster needs a Windows node group (Windows containers).

set "APP_NAME=retest-msql-m-mono-cs-2"
set "NAMESPACE=retest-msql-m-mono-cs-2"

where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (
  echo ERROR the AWS CLI is not installed
  exit /b 1
)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (
  echo ERROR kubectl is not installed
  exit /b 1
)

set /p AWS_REGION="Enter the AWS region, for example us-east-1: "
set /p CLUSTER_NAME="Enter the EKS cluster name: "
set /p IMAGE_URI="Enter the image URI, with registry, repository and tag: "
if "!AWS_REGION!"=="" (
  echo ERROR the region is required
  exit /b 1
)
if "!CLUSTER_NAME!"=="" (
  echo ERROR the cluster name is required
  exit /b 1
)
if "!IMAGE_URI!"=="" (
  echo ERROR the image URI is required
  exit /b 1
)

set /p ASPNETCORE_ENVIRONMENT="Enter value for ASPNETCORE_ENVIRONMENT (or press Enter to skip): "
if "!ASPNETCORE_ENVIRONMENT!"=="" set "ASPNETCORE_ENVIRONMENT=Production"

echo Configuring kubectl for the EKS cluster !CLUSTER_NAME!
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (echo aws eks update-kubeconfig failed & exit /b 1)
kubectl cluster-info
if !ERRORLEVEL! neq 0 (echo kubectl cannot reach the cluster & exit /b 1)

echo Applying the namespace
kubectl apply -f kubernetes\namespace.yaml
if !ERRORLEVEL! neq 0 (echo kubectl apply of the namespace failed & exit /b 1)

echo Creating the secret !APP_NAME!-secrets, the value is not shown while you type
powershell -NoProfile -Command "$s = Read-Host 'Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip)' -AsSecureString; $p = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)); kubectl create secret generic '!APP_NAME!-secrets' -n '!NAMESPACE!' --from-literal=APPINSIGHTS_INSTRUMENTATIONKEY=$p --dry-run=client -o yaml | kubectl apply -f -; exit $LASTEXITCODE"
if !ERRORLEVEL! neq 0 (echo The secret could not be created & exit /b 1)

rem Keep the placeholders in the tracked manifest, a copy is restored at the end
copy /y kubernetes\deployment.yaml "%TEMP%\deployment.yaml.orig" >nul
powershell -NoProfile -Command "$f = 'kubernetes\deployment.yaml'; (Get-Content $f -Raw).Replace('{{IMAGE_URI}}', '!IMAGE_URI!').Replace('{{NAMESPACE}}', '!NAMESPACE!').Replace('{{ASPNETCORE_ENVIRONMENT}}', '!ASPNETCORE_ENVIRONMENT!') | Set-Content -NoNewline $f"
if !ERRORLEVEL! neq 0 (
  echo Filling in the placeholders failed
  copy /y "%TEMP%\deployment.yaml.orig" kubernetes\deployment.yaml >nul
  exit /b 1
)

echo Applying the deployment, the service and the ingress
kubectl apply -f kubernetes\deployment.yaml
set DEPLOY_RESULT=!ERRORLEVEL!
copy /y "%TEMP%\deployment.yaml.orig" kubernetes\deployment.yaml >nul
del "%TEMP%\deployment.yaml.orig" >nul 2>&1
if !DEPLOY_RESULT! neq 0 (echo kubectl apply of the deployment failed & exit /b 1)
kubectl apply -f kubernetes\service.yaml
if !ERRORLEVEL! neq 0 (echo kubectl apply of the service failed & exit /b 1)
kubectl apply -f kubernetes\ingress.yaml
if !ERRORLEVEL! neq 0 (echo kubectl apply of the ingress failed & exit /b 1)

echo Waiting for the rollout, Windows images are large and the first pull can take several minutes
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=900s
if !ERRORLEVEL! neq 0 (
  echo The rollout failed
  echo Rollback with kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
  echo Inspect with kubectl describe pods -n !NAMESPACE!
  exit /b 1
)

kubectl get pods,svc,ingress -n !NAMESPACE!

kubectl get ingress !APP_NAME!-ingress -n !NAMESPACE! -o jsonpath="{.status.loadBalancer.ingress[0].hostname}" > "%TEMP%\ingress-host.txt" 2>nul
set "INGRESS_HOST="
set /p INGRESS_HOST=<"%TEMP%\ingress-host.txt"
del "%TEMP%\ingress-host.txt" >nul 2>&1
if not "!INGRESS_HOST!"=="" (
  echo The application is served over http at the address !INGRESS_HOST!
) else (
  echo The load balancer address is not ready yet. Run kubectl get ingress -n !NAMESPACE!
)
echo Rollback if needed with kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
endlocal
