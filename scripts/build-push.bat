@echo off & setlocal enabledelayedexpansion
rem Builds the msql-mono-4 Windows container image and pushes it to AWS ECR or Docker Hub.
rem Run from the repository root: scripts\build-push.bat
rem Needs docker (Windows containers mode) and, for ECR, the AWS CLI.

set "PROJECT_NAME=msql-mono-4"
set "TMP_FILE=%TEMP%\msql-mono-4-name.txt"

powershell -NoProfile -Command "('!PROJECT_NAME!').ToLower() -replace '[^a-z0-9]+','-' | ForEach-Object { $_.Trim('-') }" > "!TMP_FILE!"
set "IMAGE_NAME="
set /p IMAGE_NAME=<"!TMP_FILE!"
del "!TMP_FILE!" >nul 2>&1

echo === Build and push !IMAGE_NAME! ===
echo Select the registry
echo   1. AWS ECR
echo   2. Docker Hub
set /p REGISTRY_CHOICE="Enter 1 or 2: "

if "!REGISTRY_CHOICE!"=="1" (
  set /p AWS_REGION="Enter the AWS region, for example us-east-1: "
  set /p AWS_ACCOUNT_ID="Enter the AWS account ID: "
  set /p ECR_REPO="Enter the ECR repository name, or press Enter for the default: "
  if "!ECR_REPO!"=="" set "ECR_REPO=!IMAGE_NAME!"
  if "!AWS_REGION!"=="" (
    echo The AWS region is required
    exit /b 1
  )
  if "!AWS_ACCOUNT_ID!"=="" (
    echo The AWS account ID is required
    exit /b 1
  )
  set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
  set "REPO_PATH=!ECR_REPO!"
) else if "!REGISTRY_CHOICE!"=="2" (
  set /p DOCKER_USERNAME="Enter the Docker Hub username: "
  set /p DOCKER_PASSWORD="Enter the Docker Hub password or access token: "
  set /p DOCKER_REPO="Enter the Docker Hub repository name, or press Enter for the default: "
  if "!DOCKER_REPO!"=="" set "DOCKER_REPO=!IMAGE_NAME!"
  if "!DOCKER_USERNAME!"=="" (
    echo The Docker Hub username is required
    exit /b 1
  )
  if "!DOCKER_PASSWORD!"=="" (
    echo The Docker Hub password is required
    exit /b 1
  )
  set "REGISTRY_URL=docker.io"
  set "REPO_PATH=!DOCKER_USERNAME!/!DOCKER_REPO!"
) else (
  echo Invalid choice. Enter 1 or 2
  exit /b 1
)

set "IMAGE_TAG="
set /p IMAGE_TAG="Enter the image tag, or press Enter for latest: "
if "!IMAGE_TAG!"=="" set "IMAGE_TAG=latest"

rem Sanitize the tag and the repository path with PowerShell string manipulation
set "TAG_FILE=%TEMP%\msql-mono-4-tag.txt"
powershell -NoProfile -Command "('!IMAGE_TAG!').ToLower() -replace '[^a-z0-9._-]+','-' | ForEach-Object { $_.Trim('-') }" > "!TAG_FILE!"
set "IMAGE_TAG="
set /p IMAGE_TAG=<"!TAG_FILE!"
del "!TAG_FILE!" >nul 2>&1
if "!IMAGE_TAG!"=="" set "IMAGE_TAG=latest"

set "REPO_FILE=%TEMP%\msql-mono-4-repo.txt"
powershell -NoProfile -Command "('!REPO_PATH!').ToLower()" > "!REPO_FILE!"
set "REPO_PATH="
set /p REPO_PATH=<"!REPO_FILE!"
del "!REPO_FILE!" >nul 2>&1

if "!REGISTRY_CHOICE!"=="1" (
  powershell -NoProfile -Command "('!ECR_REPO!').ToLower()" > "!REPO_FILE!"
  set /p ECR_REPO=<"!REPO_FILE!"
  del "!REPO_FILE!" >nul 2>&1
)

set "FULL_IMAGE_NAME=!REGISTRY_URL!/!REPO_PATH!:!IMAGE_TAG!"

echo Step 1 of 3 - building !FULL_IMAGE_NAME!
docker build -f Dockerfile -t !FULL_IMAGE_NAME! .
if !ERRORLEVEL! neq 0 (echo Docker build failed & exit /b 1)
echo Build finished

echo Step 2 of 3 - logging in to the registry
if "!REGISTRY_CHOICE!"=="1" (
  aws ecr get-login-password --region !AWS_REGION! | docker login --username AWS --password-stdin !REGISTRY_URL!
  if !ERRORLEVEL! neq 0 (echo ECR login failed & exit /b 1)
  aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
  if !ERRORLEVEL! neq 0 (echo Creating ECR repository... & aws ecr create-repository --repository-name !ECR_REPO! --region !AWS_REGION!)
  if !ERRORLEVEL! neq 0 (echo ECR repository creation failed & exit /b 1)
) else (
  echo !DOCKER_PASSWORD! | docker login --username !DOCKER_USERNAME! --password-stdin
  if !ERRORLEVEL! neq 0 (echo Docker Hub login failed & exit /b 1)
)
echo Login succeeded

echo Step 3 of 3 - pushing !FULL_IMAGE_NAME!
docker push !FULL_IMAGE_NAME!
if !ERRORLEVEL! neq 0 (echo Docker push failed & exit /b 1)

echo Done. Image pushed - !FULL_IMAGE_NAME!
echo Use this image URI with scripts\deploy-image.bat
endlocal
