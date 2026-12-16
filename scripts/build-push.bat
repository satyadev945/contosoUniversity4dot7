@echo off & setlocal enabledelayedexpansion
rem Construye la imagen de mono-op-msql y la publica en AWS ECR o en Docker Hub.
rem Ejecutar desde la raiz del repositorio con scripts\build-push.bat
rem La imagen es de contenedores de Windows: Docker debe estar en modo de contenedores de Windows.

set "PROJECT_NAME=mono-op-msql"
set "TAG_FILE=image-tag.tmp"
set "NAME_FILE=image-name.tmp"

echo === Construccion y publicacion de la imagen !PROJECT_NAME! ===

where docker >nul 2>&1
if !ERRORLEVEL! neq 0 (echo Docker no esta instalado o no esta en el PATH & exit /b 1)

rem Nombre de imagen en minusculas, sin guiones al principio ni al final
powershell -NoProfile -Command "('!PROJECT_NAME!').ToLower() -replace '[^a-z0-9]+','-' -replace '^-+|-+$','' | Set-Content -NoNewline -Path '!NAME_FILE!'"
if !ERRORLEVEL! neq 0 (echo No se pudo calcular el nombre de la imagen & exit /b 1)
set /p IMAGE_NAME=<"!NAME_FILE!"
del "!NAME_FILE!" >nul 2>&1

echo Seleccione el registro de imagenes
echo   1 - AWS ECR
echo   2 - Docker Hub
set /p REGISTRY_CHOICE="Opcion (1 o 2): "

if "!REGISTRY_CHOICE!"=="1" (
  where aws >nul 2>&1
  if !ERRORLEVEL! neq 0 (echo AWS CLI no esta instalado o no esta en el PATH & exit /b 1)
  set /p AWS_REGION="Region de AWS (por ejemplo us-east-1) "
  set /p AWS_ACCOUNT_ID="ID de la cuenta de AWS "
  set /p ECR_REPO="Nombre del repositorio ECR (Enter para usar !IMAGE_NAME!) "
  if "!ECR_REPO!"=="" set "ECR_REPO=!IMAGE_NAME!"
  if "!AWS_REGION!"=="" (echo La region es obligatoria & exit /b 1)
  if "!AWS_ACCOUNT_ID!"=="" (echo El ID de la cuenta es obligatorio & exit /b 1)
  set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
  set "REPO_PATH=!REGISTRY_URL!/!ECR_REPO!"
) else if "!REGISTRY_CHOICE!"=="2" (
  set /p DOCKER_USERNAME="Usuario de Docker Hub "
  set /p DOCKER_PASSWORD="Contrasena o token de Docker Hub "
  if "!DOCKER_USERNAME!"=="" (echo El usuario es obligatorio & exit /b 1)
  if "!DOCKER_PASSWORD!"=="" (echo La contrasena es obligatoria & exit /b 1)
  set "REPO_PATH=!DOCKER_USERNAME!/!IMAGE_NAME!"
) else (
  echo Opcion de registro no valida
  exit /b 1
)

set /p IMAGE_TAG="IMAGE_TAG (vacio = latest) "
set "RAW_TAG=!IMAGE_TAG!"
powershell -NoProfile -Command "$t = $env:RAW_TAG; if ($null -eq $t) { $t = '' }; $t = ($t -replace '[^A-Za-z0-9._-]+','-') -replace '^[-.]+','' -replace '-+$',''; if ($t -eq '') { $t = 'latest' }; Set-Content -NoNewline -Path '!TAG_FILE!' -Value $t"
if !ERRORLEVEL! neq 0 (echo No se pudo normalizar el tag & exit /b 1)
set /p IMAGE_TAG=<"!TAG_FILE!"
del "!TAG_FILE!" >nul 2>&1

rem FULL_IMAGE_NAME se compone con PowerShell para no usar dos puntos en asignaciones
set "REPO_FOR_PS=!REPO_PATH!"
powershell -NoProfile -Command "Set-Content -NoNewline -Path '!NAME_FILE!' -Value ($env:REPO_FOR_PS.ToLower() + [char]58 + '!IMAGE_TAG!')"
if !ERRORLEVEL! neq 0 (echo No se pudo componer el nombre completo de la imagen & exit /b 1)
set /p FULL_IMAGE_NAME=<"!NAME_FILE!"
del "!NAME_FILE!" >nul 2>&1

echo Construyendo la imagen !FULL_IMAGE_NAME! ...
docker build -f Dockerfile -t !FULL_IMAGE_NAME! .
if !ERRORLEVEL! neq 0 (echo Docker build failed & exit /b 1)
echo Imagen construida correctamente

if "!REGISTRY_CHOICE!"=="1" (
  echo Iniciando sesion en AWS ECR ...
  aws ecr get-login-password --region !AWS_REGION! | docker login --username AWS --password-stdin !REGISTRY_URL!
  if !ERRORLEVEL! neq 0 (echo ECR login failed & exit /b 1)
  aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
  if !ERRORLEVEL! neq 0 (echo Creating ECR repository... & aws ecr create-repository --repository-name !ECR_REPO! --region !AWS_REGION!)
  if !ERRORLEVEL! neq 0 (echo No se pudo crear el repositorio ECR & exit /b 1)
) else (
  echo Iniciando sesion en Docker Hub ...
  echo !DOCKER_PASSWORD! | docker login --username !DOCKER_USERNAME! --password-stdin
  if !ERRORLEVEL! neq 0 (echo Docker login failed & exit /b 1)
)

echo Publicando !FULL_IMAGE_NAME! ...
docker push !FULL_IMAGE_NAME!
if !ERRORLEVEL! neq 0 (echo Docker push failed & exit /b 1)

echo === Imagen publicada correctamente ===
echo URI de la imagen !FULL_IMAGE_NAME!
endlocal
