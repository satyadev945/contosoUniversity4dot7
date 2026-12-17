@echo off
setlocal enabledelayedexpansion
rem Despliega la imagen de mssql-mono-cs en AWS EKS con kubectl.
rem Ejecutar desde la raiz del repositorio con scripts\deploy-image.bat
rem Requiere AWS CLI y kubectl. La aplicacion es un contenedor Windows, el cluster necesita nodos Windows.
rem La aplicacion no lee variables de entorno ni credenciales, por eso solo se sustituye IMAGE_URI y NAMESPACE.

set "APP_NAME=mssql-mono-cs"
set "NAMESPACE=mssql-mono-cs"
set "BACKUP_FILE=%TEMP%\mssql-mono-cs-deployment.yaml.orig"
set "OUT_FILE=%TEMP%\mssql-mono-cs-deploy-out.txt"

echo === Despliegue de !APP_NAME! en AWS EKS ===

where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo Falta la AWS CLI. Instalela y vuelva a intentarlo
    exit /b 1
)
where kubectl >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo Falta kubectl. Instalelo y vuelva a intentarlo
    exit /b 1
)

set /p AWS_REGION="Region de AWS (por ejemplo us-east-1) "
set /p CLUSTER_NAME="Nombre del cluster EKS "
set /p IMAGE_URI="URI completo de la imagen (registro/repositorio y etiqueta) "

if "!AWS_REGION!"=="" (
    echo La region, el cluster y el URI de la imagen son obligatorios
    exit /b 1
)
if "!CLUSTER_NAME!"=="" (
    echo La region, el cluster y el URI de la imagen son obligatorios
    exit /b 1
)
if "!IMAGE_URI!"=="" (
    echo La region, el cluster y el URI de la imagen son obligatorios
    exit /b 1
)

echo [1/6] Configurando kubectl para el cluster !CLUSTER_NAME!...
aws eks update-kubeconfig --region !AWS_REGION! --name !CLUSTER_NAME!
if !ERRORLEVEL! neq 0 (
    echo No se pudo configurar kubectl con aws eks update-kubeconfig
    call :rollback_help
    exit /b 1
)
kubectl cluster-info
if !ERRORLEVEL! neq 0 (
    echo kubectl no puede conectar con el cluster
    exit /b 1
)

echo [2/6] Creando el namespace...
kubectl apply -f kubernetes\namespace.yaml
if !ERRORLEVEL! neq 0 (
    echo Fallo al aplicar kubernetes\namespace.yaml
    call :rollback_help
    exit /b 1
)

echo [3/6] La aplicacion no define credenciales, no se crea ningun Secret

echo [4/6] Sustituyendo los marcadores en kubernetes\deployment.yaml...
copy /y kubernetes\deployment.yaml "!BACKUP_FILE!" >nul
if !ERRORLEVEL! neq 0 (
    echo No se pudo guardar una copia de deployment.yaml
    exit /b 1
)
powershell -NoProfile -Command "$p = 'kubernetes\deployment.yaml'; $c = [System.IO.File]::ReadAllText($p); $c = $c.Replace('{{IMAGE_URI}}', $env:IMAGE_URI).Replace('{{NAMESPACE}}', $env:NAMESPACE); [System.IO.File]::WriteAllText($p, $c)"
if !ERRORLEVEL! neq 0 (
    echo Fallo la sustitucion de marcadores
    copy /y "!BACKUP_FILE!" kubernetes\deployment.yaml >nul
    exit /b 1
)

echo [5/6] Aplicando los manifiestos...
kubectl apply -f kubernetes\deployment.yaml
if !ERRORLEVEL! neq 0 (
    echo Fallo al aplicar kubernetes\deployment.yaml
    copy /y "!BACKUP_FILE!" kubernetes\deployment.yaml >nul
    call :rollback_help
    exit /b 1
)
copy /y "!BACKUP_FILE!" kubernetes\deployment.yaml >nul
del "!BACKUP_FILE!" >nul 2>&1

kubectl apply -f kubernetes\service.yaml
if !ERRORLEVEL! neq 0 (
    echo Fallo al aplicar kubernetes\service.yaml
    call :rollback_help
    exit /b 1
)
kubectl apply -f kubernetes\ingress.yaml
if !ERRORLEVEL! neq 0 (
    echo Fallo al aplicar kubernetes\ingress.yaml
    call :rollback_help
    exit /b 1
)

echo [6/6] Esperando el despliegue, los contenedores Windows tardan en arrancar...
kubectl rollout status deployment/!APP_NAME! -n !NAMESPACE! --timeout=600s
if !ERRORLEVEL! neq 0 (
    echo El despliegue no termino correctamente
    call :rollback_help
    exit /b 1
)

kubectl get pods,svc,ingress -n !NAMESPACE!

kubectl get ingress !APP_NAME!-ingress -n !NAMESPACE! -o jsonpath="{.status.loadBalancer.ingress[0].hostname}" > "!OUT_FILE!" 2>nul
set "INGRESS_HOST="
set /p INGRESS_HOST=<"!OUT_FILE!"
del "!OUT_FILE!" >nul 2>&1
if defined INGRESS_HOST (
    echo URL de la aplicacion, direccion del ALB !INGRESS_HOST! con el host de la regla !APP_NAME!.example.com
) else (
    echo El ALB aun no tiene direccion. Consulte despues con kubectl get ingress -n !NAMESPACE!
)
echo Despliegue completado
endlocal
exit /b 0

:rollback_help
echo.
echo El despliegue fallo. Para volver a la version anterior ejecute
echo   kubectl rollout undo deployment/%APP_NAME% -n %NAMESPACE%
echo   kubectl rollout status deployment/%APP_NAME% -n %NAMESPACE%
echo Para diagnosticar
echo   kubectl describe pods -n %NAMESPACE%
echo   kubectl logs -n %NAMESPACE% deployment/%APP_NAME%
exit /b 0
