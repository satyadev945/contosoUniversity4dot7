@echo off & setlocal enabledelayedexpansion
rem Despliega la imagen de mono-op-msql en AWS EKS con kubectl.
rem Ejecutar desde la raiz del repositorio con scripts\deploy-image.bat
rem Requisitos AWS CLI, kubectl y un cluster EKS con un grupo de nodos Windows.

set "APP_NAME=mono-op-msql"
set "NAMESPACE=mono-op-msql"
set "RENDERED_FILE=kubernetes\deployment.rendered.yaml"
set "URL_FILE=ingress-host.tmp"

echo === Despliegue de !APP_NAME! en AWS EKS ===

where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (echo AWS CLI no esta instalado o no esta en el PATH & exit /b 1)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (echo kubectl no esta instalado o no esta en el PATH & exit /b 1)

set /p AWS_REGION="Region de AWS (por ejemplo us-east-1) "
set /p CLUSTER_NAME="Nombre del cluster EKS "
set /p IMAGE_URI="URI completa de la imagen (registro/repositorio y tag) "
if "!AWS_REGION!"=="" (echo La region es obligatoria & exit /b 1)
if "!CLUSTER_NAME!"=="" (echo El nombre del cluster es obligatorio & exit /b 1)
if "!IMAGE_URI!"=="" (echo La URI de la imagen es obligatoria & exit /b 1)

set /p APPINSIGHTS_INSTRUMENTATIONKEY="Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip) "

echo Configurando kubectl para el cluster !CLUSTER_NAME! ...
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (echo No se pudo configurar kubectl con aws eks update-kubeconfig & exit /b 1)

kubectl cluster-info || exit /b 1

echo Aplicando kubernetes namespace.yaml ...
kubectl apply -f kubernetes/namespace.yaml
if !ERRORLEVEL! neq 0 (echo Error al aplicar namespace.yaml & exit /b 1)

echo Creando el Secret !APP_NAME!-secrets (la cadena de conexion no se muestra) ...
powershell -NoProfile -Command "$s = Read-Host 'Enter value for SCHOOLCONTEXT_CONNECTION_STRING' -AsSecureString; $v = [System.Net.NetworkCredential]::new('', $s).Password; if ([string]::IsNullOrEmpty($v)) { Write-Host 'La cadena de conexion es obligatoria'; exit 1 }; kubectl create secret generic mono-op-msql-secrets -n mono-op-msql --from-literal=schoolcontext-connection-string=$v --dry-run=client -o yaml | kubectl apply -f -; exit $LASTEXITCODE"
if !ERRORLEVEL! neq 0 (echo Error al crear el Secret & exit /b 1)

echo Sustituyendo marcadores del deployment ...
powershell -NoProfile -Command "(Get-Content -Raw 'kubernetes/deployment.yaml').Replace('{{IMAGE_URI}}', $env:IMAGE_URI).Replace('{{NAMESPACE}}', $env:NAMESPACE).Replace('{{APPINSIGHTS_INSTRUMENTATIONKEY}}', $env:APPINSIGHTS_INSTRUMENTATIONKEY) | Set-Content -Path 'kubernetes/deployment.rendered.yaml'"
if !ERRORLEVEL! neq 0 (echo Error al sustituir los marcadores & exit /b 1)

echo Aplicando deployment, service e ingress ...
kubectl apply -f kubernetes/deployment.rendered.yaml
set DEPLOY_RESULT=!ERRORLEVEL!
del !RENDERED_FILE! >nul 2>&1
if !DEPLOY_RESULT! neq 0 (echo Error al aplicar deployment.yaml & exit /b 1)
kubectl apply -f kubernetes/service.yaml
if !ERRORLEVEL! neq 0 (echo Error al aplicar service.yaml & exit /b 1)
kubectl apply -f kubernetes/ingress.yaml
if !ERRORLEVEL! neq 0 (echo Error al aplicar ingress.yaml & exit /b 1)

echo Esperando a que termine el despliegue (los contenedores de Windows tardan en arrancar) ...
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=900s
if !ERRORLEVEL! neq 0 (
  echo El despliegue no termino correctamente
  echo Para volver a la version anterior ejecute kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
  echo Para investigar ejecute kubectl describe pods -n !NAMESPACE!
  exit /b 1
)

kubectl get pods,svc,ingress -n !NAMESPACE!

echo Esperando la direccion del balanceador ALB ...
timeout /t 30 /nobreak >nul
kubectl get ingress !APP_NAME!-ingress -n !NAMESPACE! -o jsonpath={.status.loadBalancer.ingress[0].hostname} > !URL_FILE! 2>nul
set "ALB_HOST="
set /p ALB_HOST=<!URL_FILE!
del !URL_FILE! >nul 2>&1

if defined ALB_HOST (
  powershell -NoProfile -Command "Write-Host ('URL de la aplicacion ' + 'http' + [char]58 + '//' + $env:ALB_HOST)"
) else (
  echo El ALB aun no tiene direccion. Compruebe con kubectl get ingress -n !NAMESPACE!
)

echo === Despliegue completado ===
echo Rollback si algo falla con kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
endlocal
