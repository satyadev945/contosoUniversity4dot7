@echo off
setlocal enabledelayedexpansion
rem Construye y sube la imagen de mssql-mono-cs a AWS ECR o a Docker Hub.
rem Ejecutar desde la raiz del repositorio con scripts\build-push.bat
rem Requiere Docker en modo contenedores Windows y, para ECR, la AWS CLI.

set "PROJECT_NAME=mssql-mono-cs"
set "IMAGE_NAME=mssql-mono-cs"
set "TMP_FILE=%TEMP%\mssql-mono-cs-build.txt"

echo === Construccion y publicacion de la imagen !IMAGE_NAME! ===
echo Seleccione el registro de destino
echo   1. AWS ECR
echo   2. Docker Hub
set /p REGISTRY_CHOICE="Opcion (1 o 2) "

if "!REGISTRY_CHOICE!"=="1" (
    set /p AWS_REGION="Region de AWS (por ejemplo us-east-1) "
    set /p AWS_ACCOUNT_ID="ID de la cuenta de AWS (12 digitos) "
    if "!AWS_REGION!"=="" (
        echo La region y el ID de cuenta son obligatorios
        exit /b 1
    )
    if "!AWS_ACCOUNT_ID!"=="" (
        echo La region y el ID de cuenta son obligatorios
        exit /b 1
    )
    set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
    set "ECR_REPO=!IMAGE_NAME!"
    set "REGISTRY_PATH=!REGISTRY_URL!/!ECR_REPO!"
) else if "!REGISTRY_CHOICE!"=="2" (
    set /p DOCKER_USERNAME="Usuario de Docker Hub "
    set /p DOCKER_PASSWORD="Contrasena o token de Docker Hub "
    if "!DOCKER_USERNAME!"=="" (
        echo El usuario y la contrasena son obligatorios
        exit /b 1
    )
    if "!DOCKER_PASSWORD!"=="" (
        echo El usuario y la contrasena son obligatorios
        exit /b 1
    )
    set "REGISTRY_PATH=!DOCKER_USERNAME!/!IMAGE_NAME!"
) else (
    echo Opcion no valida
    exit /b 1
)

set /p IMAGE_TAG="IMAGE_TAG (Enter para latest) "
rem Se sanea la etiqueta con PowerShell, sin bucles for /f
set "RAW_TAG=!IMAGE_TAG!"
powershell -NoProfile -Command "$t = $env:RAW_TAG.ToLower() -replace '[^a-z0-9._-]+','-'; $t = $t.Trim('-'); if ([string]::IsNullOrEmpty($t)) { $t = 'latest' }; Write-Output $t" > "!TMP_FILE!"
set /p IMAGE_TAG=<"!TMP_FILE!"

rem El nombre completo se arma con PowerShell, el separador es el caracter 58
set "REGISTRY_PATH_LC=!REGISTRY_PATH!"
powershell -NoProfile -Command "Write-Output ($env:REGISTRY_PATH_LC.ToLower() + [char]58 + $env:IMAGE_TAG)" > "!TMP_FILE!"
set /p FULL_IMAGE_NAME=<"!TMP_FILE!"
del "!TMP_FILE!" >nul 2>&1

echo Imagen a construir !FULL_IMAGE_NAME!

echo [1/3] Construyendo la imagen...
docker build -f Dockerfile -t !FULL_IMAGE_NAME! .
if !ERRORLEVEL! neq 0 (
    echo Docker build failed
    exit /b 1
)
echo Construccion completada

echo [2/3] Iniciando sesion en el registro...
if "!REGISTRY_CHOICE!"=="1" (
    aws ecr get-login-password --region !AWS_REGION! | docker login --username AWS --password-stdin !REGISTRY_URL!
    if !ERRORLEVEL! neq 0 (
        echo ECR login failed
        exit /b 1
    )
    aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
    if !ERRORLEVEL! neq 0 (
        echo Creating ECR repository...
        aws ecr create-repository --repository-name !ECR_REPO! --region !AWS_REGION!
        if !ERRORLEVEL! neq 0 (
            echo ECR repository creation failed
            exit /b 1
        )
    )
) else (
    echo !DOCKER_PASSWORD! | docker login --username !DOCKER_USERNAME! --password-stdin
    if !ERRORLEVEL! neq 0 (
        echo Docker login failed
        exit /b 1
    )
)

echo [3/3] Subiendo la imagen...
docker push !FULL_IMAGE_NAME!
if !ERRORLEVEL! neq 0 (
    echo Docker push failed
    exit /b 1
)

echo Imagen publicada !FULL_IMAGE_NAME!
echo Use este URI completo en scripts\deploy-image.bat
endlocal
