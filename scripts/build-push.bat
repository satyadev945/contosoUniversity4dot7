@echo off & setlocal enabledelayedexpansion
rem Construye la imagen de mssqll-mono y la sube a AWS ECR o a Docker Hub.
rem Ejecutar desde la raiz del repositorio con scripts\build-push.bat

set "PROJECT_NAME=mssqll-mono"
set "TAG_FILE=%TEMP%\mssqll-mono-sanitized.txt"

set "RAW_VALUE=%PROJECT_NAME%"
powershell -NoProfile -Command "$t=([string]$env:RAW_VALUE).ToLower(); $t=[regex]::Replace($t,'[^a-z0-9]+','-').Trim('-'); Write-Output $t" > "%TAG_FILE%"
set /p IMAGE_NAME=<"%TAG_FILE%"

echo === Construccion y publicacion de la imagen !IMAGE_NAME! ===

where docker >nul 2>&1
if !ERRORLEVEL! neq 0 (echo Docker no esta instalado & exit /b 1)

echo Seleccione el registro
echo   1. AWS ECR
echo   2. Docker Hub
set /p REGISTRY_CHOICE="Opcion (1 o 2) "

if "!REGISTRY_CHOICE!"=="1" goto ecr_details
if "!REGISTRY_CHOICE!"=="2" goto hub_details
echo Opcion no valida
exit /b 1

:ecr_details
where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (echo AWS CLI no esta instalado & exit /b 1)
set /p AWS_REGION="Region de AWS (por ejemplo us-east-1) "
set /p AWS_ACCOUNT_ID="ID de la cuenta de AWS "
set /p ECR_REPO="Nombre del repositorio ECR (Enter para !IMAGE_NAME!) "
if "!ECR_REPO!"=="" set "ECR_REPO=!IMAGE_NAME!"
set "RAW_VALUE=!ECR_REPO!"
powershell -NoProfile -Command "$t=([string]$env:RAW_VALUE).ToLower(); $t=[regex]::Replace($t,'[^a-z0-9]+','-').Trim('-'); Write-Output $t" > "%TAG_FILE%"
set /p ECR_REPO=<"%TAG_FILE%"
set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
set "REPO_PATH=!ECR_REPO!"
goto ask_tag

:hub_details
set /p DOCKER_USERNAME="Usuario de Docker Hub "
set /p DOCKER_PASSWORD="Contrasena o token de Docker Hub "
set "RAW_VALUE=!DOCKER_USERNAME!"
powershell -NoProfile -Command "$t=([string]$env:RAW_VALUE).ToLower(); Write-Output $t" > "%TAG_FILE%"
set /p DOCKER_USERNAME=<"%TAG_FILE%"
set "REGISTRY_URL=docker.io"
set "REPO_PATH=!DOCKER_USERNAME!/!IMAGE_NAME!"
goto ask_tag

:ask_tag
set "IMAGE_TAG="
set /p IMAGE_TAG="IMAGE_TAG (vacio = latest) "
set "TAG_IN=!IMAGE_TAG!"
powershell -NoProfile -Command "$t=([string]$env:TAG_IN).ToLower(); $t=[regex]::Replace($t,'[^a-z0-9._-]+','-').Trim('-'); if ($t -eq '') { $t='latest' }; Write-Output $t" > "%TAG_FILE%"
set /p IMAGE_TAG=<"%TAG_FILE%"
del "%TAG_FILE%" >nul 2>&1

set "FULL_IMAGE_NAME=!REGISTRY_URL!/!REPO_PATH!:!IMAGE_TAG!"
echo Imagen a construir !FULL_IMAGE_NAME!

echo Construyendo la imagen (Docker debe estar en modo de contenedores Windows)...
docker build -f Dockerfile -t !FULL_IMAGE_NAME! .
if !ERRORLEVEL! neq 0 (echo Docker build failed & exit /b 1)
echo Construccion terminada

if "!REGISTRY_CHOICE!"=="1" goto login_ecr

echo Iniciando sesion en Docker Hub...
echo !DOCKER_PASSWORD! | docker login --username !DOCKER_USERNAME! --password-stdin
if !ERRORLEVEL! neq 0 (echo Docker Hub login failed & exit /b 1)
goto push_image

:login_ecr
echo Iniciando sesion en AWS ECR...
aws ecr get-login-password --region !AWS_REGION! | docker login --username AWS --password-stdin !REGISTRY_URL!
if !ERRORLEVEL! neq 0 (echo ECR login failed & exit /b 1)
aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
if !ERRORLEVEL! neq 0 (echo Creating ECR repository... & aws ecr create-repository --repository-name !ECR_REPO! --region !AWS_REGION!)
if !ERRORLEVEL! neq 0 (echo ECR repository creation failed & exit /b 1)

:push_image
echo Subiendo la imagen !FULL_IMAGE_NAME! ...
docker push !FULL_IMAGE_NAME!
if !ERRORLEVEL! neq 0 (echo Docker push failed & exit /b 1)

echo Imagen publicada !FULL_IMAGE_NAME!
echo Use esta URI en scripts\deploy-image.bat
endlocal
