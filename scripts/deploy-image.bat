@echo off & setlocal enabledelayedexpansion
rem Despliega la imagen de mssqll-mono en un cluster de AWS EKS.
rem Ejecutar desde la raiz del repositorio con scripts\deploy-image.bat

set "APP_NAME=mssqll-mono"
set "NAMESPACE=mssqll-mono"
set "TMP_FILE=%TEMP%\mssqll-mono-deploy.tmp"
set "MANIFEST_COPY=%TEMP%\mssqll-mono-deployment.orig"

echo === Despliegue de !APP_NAME! en AWS EKS ===

where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (echo AWS CLI no esta instalado & exit /b 1)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (echo kubectl no esta instalado & exit /b 1)

set /p AWS_REGION="Region de AWS (por ejemplo us-east-1) "
set /p CLUSTER_NAME="Nombre del cluster EKS "
set /p IMAGE_URI="URI completa de la imagen (registro/repositorio y tag) "

if "!AWS_REGION!"=="" (echo La region es obligatoria & exit /b 1)
if "!CLUSTER_NAME!"=="" (echo El nombre del cluster es obligatorio & exit /b 1)
if "!IMAGE_URI!"=="" (echo La URI de la imagen es obligatoria & exit /b 1)

rem Credenciales sin eco en pantalla, se guardan en un Secret de Kubernetes
set "APPINSIGHTS_INSTRUMENTATIONKEY="
powershell -NoProfile -Command "$s = Read-Host 'Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip)' -AsSecureString; [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))" > "!TMP_FILE!"
set /p APPINSIGHTS_INSTRUMENTATIONKEY=<"!TMP_FILE!"
set "DB_CONNECTION_STRING="
powershell -NoProfile -Command "$s = Read-Host 'Enter value for DB_CONNECTION_STRING (or press Enter to skip)' -AsSecureString; [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))" > "!TMP_FILE!"
set /p DB_CONNECTION_STRING=<"!TMP_FILE!"
del "!TMP_FILE!" >nul 2>&1

echo Configurando kubectl para el cluster !CLUSTER_NAME!...
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (echo No se pudo configurar kubectl. Revise la region, el cluster y los permisos de IAM & exit /b 1)

kubectl cluster-info
if !ERRORLEVEL! neq 0 (echo No se pudo conectar con el cluster & exit /b 1)

echo Aplicando el namespace...
kubectl apply -f kubernetes\namespace.yaml
if !ERRORLEVEL! neq 0 (echo Error al aplicar namespace.yaml & exit /b 1)

echo Creando el Secret !APP_NAME!-secrets...
kubectl create secret generic !APP_NAME!-secrets -n !NAMESPACE! --from-literal=APPINSIGHTS_INSTRUMENTATIONKEY="!APPINSIGHTS_INSTRUMENTATIONKEY!" --from-literal=DB_CONNECTION_STRING="!DB_CONNECTION_STRING!" --dry-run=client -o yaml | kubectl apply -f -
if !ERRORLEVEL! neq 0 (echo Error al crear el Secret & exit /b 1)

echo Sustituyendo los marcadores del deployment...
copy /y kubernetes\deployment.yaml "!MANIFEST_COPY!" >nul
powershell -NoProfile -Command "$p='kubernetes\deployment.yaml'; (Get-Content -Raw $p).Replace('{{IMAGE_URI}}', $env:IMAGE_URI).Replace('{{NAMESPACE}}', $env:NAMESPACE) | Set-Content -NoNewline $p"
if !ERRORLEVEL! neq 0 (echo Error al sustituir los marcadores & copy /y "!MANIFEST_COPY!" kubernetes\deployment.yaml >nul & exit /b 1)

echo Aplicando deployment, service e ingress...
kubectl apply -f kubernetes\deployment.yaml
set "APPLY_RESULT=!ERRORLEVEL!"
copy /y "!MANIFEST_COPY!" kubernetes\deployment.yaml >nul
del "!MANIFEST_COPY!" >nul 2>&1
if !APPLY_RESULT! neq 0 (echo Error al aplicar deployment.yaml & exit /b 1)
kubectl apply -f kubernetes\service.yaml
if !ERRORLEVEL! neq 0 (echo Error al aplicar service.yaml & exit /b 1)
kubectl apply -f kubernetes\ingress.yaml
if !ERRORLEVEL! neq 0 (echo Error al aplicar ingress.yaml & exit /b 1)

echo Esperando el despliegue, los nodos Windows pueden tardar varios minutos en descargar la imagen...
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=900s
if !ERRORLEVEL! neq 0 (
  echo El despliegue fallo. Para revertir y diagnosticar
  echo   kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
  echo   kubectl describe pods -n !NAMESPACE!
  echo   kubectl logs deployment/!APP_NAME! -n !NAMESPACE!
  exit /b 1
)

kubectl get pods,svc,ingress -n !NAMESPACE!

echo Esperando la direccion del balanceador...
set "INGRESS_HOST="
for /l %%i in (1,1,10) do (
  if "!INGRESS_HOST!"=="" (
    kubectl get ingress !APP_NAME!-ingress -n !NAMESPACE! -o jsonpath="{.status.loadBalancer.ingress[0].hostname}" > "!TMP_FILE!" 2>nul
    set /p INGRESS_HOST=<"!TMP_FILE!"
    if "!INGRESS_HOST!"=="" timeout /t 15 /nobreak >nul
  )
)
del "!TMP_FILE!" >nul 2>&1

if "!INGRESS_HOST!"=="" (
  echo El ingress aun no tiene direccion. Consulte con kubectl get ingress -n !NAMESPACE!
) else (
  echo URL de la aplicacion, protocolo HTTP, host !INGRESS_HOST!
  echo El host de la regla es !APP_NAME!.example.com, use un registro DNS o la cabecera Host
)

echo Despliegue terminado.
echo Rollback si algo falla, kubectl rollout undo deployment/!APP_NAME! -n !NAMESPACE!
endlocal
