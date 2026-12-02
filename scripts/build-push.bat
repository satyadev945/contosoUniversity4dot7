@echo off & setlocal enabledelayedexpansion
rem Build the ContosoUniversity Windows container image and push it to AWS ECR or Docker Hub.
rem Run from the repository root: scripts\build-push.bat
rem Requires docker (Windows containers mode) and, for ECR, the AWS CLI.

set "PROJECT_NAME=ContosoUniversity"
powershell -NoProfile -Command "('!PROJECT_NAME!'.ToLower() -replace '[^a-z0-9]+','-').Trim('-')" > "%TEMP%\cu-image-name.txt"
set /p IMAGE_NAME=<"%TEMP%\cu-image-name.txt"
del "%TEMP%\cu-image-name.txt"

echo === Build and push !IMAGE_NAME! ===
echo Select the registry
echo   1. AWS ECR
echo   2. Docker Hub
set /p REGISTRY_CHOICE="Enter 1 or 2: "

if "!REGISTRY_CHOICE!"=="1" (
  set /p AWS_REGION="Enter the AWS region (for example us-east-1): "
  set /p AWS_ACCOUNT_ID="Enter the AWS account ID: "
  set /p ECR_REPO="Enter the ECR repository name (Enter for !IMAGE_NAME!): "
  if "!ECR_REPO!"=="" set "ECR_REPO=!IMAGE_NAME!"
  set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
  set "REPO_PATH=!ECR_REPO!"
) else if "!REGISTRY_CHOICE!"=="2" (
  set /p DOCKER_USERNAME="Enter your Docker Hub username: "
  set /p DOCKER_PASSWORD="Enter your Docker Hub password or access token: "
  set /p DOCKER_REPO="Enter the repository name (Enter for !IMAGE_NAME!): "
  if "!DOCKER_REPO!"=="" set "DOCKER_REPO=!IMAGE_NAME!"
  set "REGISTRY_URL=docker.io"
  set "REPO_PATH=!DOCKER_USERNAME!/!DOCKER_REPO!"
) else (
  echo Invalid choice. Enter 1 or 2.
  exit /b 1
)

set /p IMAGE_TAG="Enter the image tag (Enter for latest): "
if "!IMAGE_TAG!"=="" set "IMAGE_TAG=latest"
set "RAW_TAG=!IMAGE_TAG!"
powershell -NoProfile -Command "$t=('!RAW_TAG!' -replace '[^A-Za-z0-9_.-]+','-').Trim('-'); if ($t -eq '') { $t='latest' }; $t" > "%TEMP%\cu-image-tag.txt"
set /p IMAGE_TAG=<"%TEMP%\cu-image-tag.txt"
del "%TEMP%\cu-image-tag.txt"

set "FULL_IMAGE_NAME=!REGISTRY_URL!/!REPO_PATH!:!IMAGE_TAG!"
echo Image to build !FULL_IMAGE_NAME!

echo [1/3] Building the image...
docker build -f Dockerfile -t !FULL_IMAGE_NAME! .
if !ERRORLEVEL! neq 0 (echo Docker build failed & exit /b 1)

echo [2/3] Logging in to the registry...
if "!REGISTRY_CHOICE!"=="1" (
  aws ecr get-login-password --region !AWS_REGION! | docker login --username AWS --password-stdin !REGISTRY_URL!
  if !ERRORLEVEL! neq 0 (echo ECR login failed & exit /b 1)
  aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
  if !ERRORLEVEL! neq 0 (echo Creating ECR repository... & aws ecr create-repository --repository-name !ECR_REPO! --region !AWS_REGION!)
) else (
  echo !DOCKER_PASSWORD! | docker login --username !DOCKER_USERNAME! --password-stdin
  if !ERRORLEVEL! neq 0 (echo Docker Hub login failed & exit /b 1)
)

echo [3/3] Pushing the image...
docker push !FULL_IMAGE_NAME!
if !ERRORLEVEL! neq 0 (echo Docker push failed & exit /b 1)

echo Done. Image pushed !FULL_IMAGE_NAME!
echo Use this image URI with scripts\deploy-image.bat
endlocal
