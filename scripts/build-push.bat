@echo off & setlocal enabledelayedexpansion
rem Build the dotnet-mssql-mono image and push it to AWS ECR or Docker Hub.
rem Run from the repository root: scripts\build-push.bat
rem Windows container image: use a Windows host with Docker in Windows-containers mode.

set "PROJECT_NAME=dotnet-mssql-mono"
set "TMP_OUT=%TEMP%\dotnet-mssql-mono-sanitize.txt"
set "IMAGE_NAME="
set "PROJECT_NAME_IN=!PROJECT_NAME!"
powershell -NoProfile -Command "($env:PROJECT_NAME_IN.ToLower() -replace '[^a-z0-9]+','-').Trim('-')" > "!TMP_OUT!"
set /p IMAGE_NAME=<"!TMP_OUT!"
if "!IMAGE_NAME!"=="" set "IMAGE_NAME=dotnet-mssql-mono"

echo === Build and push for !IMAGE_NAME! ===
echo Select the registry
echo   1. AWS ECR
echo   2. Docker Hub
set /p REGISTRY_CHOICE="Enter 1 or 2: "

if "!REGISTRY_CHOICE!"=="1" (
  where aws >nul 2>&1
  if !ERRORLEVEL! neq 0 (
    echo The AWS CLI is required
    exit /b 1
  )
  set /p AWS_REGION="Enter the AWS region, for example us-east-1: "
  set /p AWS_ACCOUNT_ID="Enter the AWS account ID: "
  set "ECR_REPO="
  set /p ECR_REPO="Enter the ECR repository name, or press Enter for the default: "
  if "!ECR_REPO!"=="" set "ECR_REPO=!IMAGE_NAME!"
) else if "!REGISTRY_CHOICE!"=="2" (
  set /p DOCKER_USERNAME="Enter the Docker Hub username: "
  set /p DOCKER_PASSWORD="Enter the Docker Hub password or access token: "
) else (
  echo Enter 1 or 2
  exit /b 1
)

set "IMAGE_TAG="
set /p IMAGE_TAG="Enter IMAGE_TAG, or press Enter for latest: "
set "TAG_OUT=%TEMP%\dotnet-mssql-mono-tag.txt"
if exist "!TAG_OUT!" del "!TAG_OUT!"
powershell -NoProfile -Command "($env:IMAGE_TAG.ToLower() -replace '[^a-z0-9._-]+','-').Trim('-')" > "!TAG_OUT!"
set "IMAGE_TAG="
set /p IMAGE_TAG=<"!TAG_OUT!"
if "!IMAGE_TAG!"=="" set "IMAGE_TAG=latest"

if "!REGISTRY_CHOICE!"=="1" (
  set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
  set "FULL_IMAGE_NAME=!REGISTRY_URL!/!ECR_REPO!:!IMAGE_TAG!"
) else (
  set "FULL_IMAGE_NAME=!DOCKER_USERNAME!/!IMAGE_NAME!:!IMAGE_TAG!"
)

echo Building image !FULL_IMAGE_NAME!
docker build -f Dockerfile -t !FULL_IMAGE_NAME! .
if !ERRORLEVEL! neq 0 (echo Docker build failed & exit /b 1)
echo Build complete

if "!REGISTRY_CHOICE!"=="1" (
  echo Logging in to AWS ECR
  aws ecr get-login-password --region !AWS_REGION! | docker login --username AWS --password-stdin !REGISTRY_URL!
  if !ERRORLEVEL! neq 0 (echo ECR login failed & exit /b 1)
  aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
  if !ERRORLEVEL! neq 0 (echo Creating ECR repository... & aws ecr create-repository --repository-name !ECR_REPO! --region !AWS_REGION!)
  if !ERRORLEVEL! neq 0 (echo Creating the ECR repository failed & exit /b 1)
) else (
  echo Logging in to Docker Hub
  echo !DOCKER_PASSWORD! | docker login --username !DOCKER_USERNAME! --password-stdin
  if !ERRORLEVEL! neq 0 (echo Docker Hub login failed & exit /b 1)
)

echo Pushing !FULL_IMAGE_NAME!
docker push !FULL_IMAGE_NAME!
if !ERRORLEVEL! neq 0 (echo Docker push failed & exit /b 1)
echo Push complete for !FULL_IMAGE_NAME!
echo Use this image URI with scripts\deploy-image.bat
endlocal
