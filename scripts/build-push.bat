@echo off
setlocal enabledelayedexpansion
rem Builds the Defender-1 Windows container image and pushes it to AWS ECR or Docker Hub.
rem Run from the repository root, scripts\build-push.bat
rem Windows container images must be built on a Windows host with Docker in Windows containers mode.

set "IMAGE_NAME=defender-1"

echo === Build and push for !IMAGE_NAME! ===
echo Select the registry
echo   1. AWS ECR (target platform registry)
echo   2. Docker Hub
set /p REGISTRY_CHOICE="Enter 1 or 2: "

if "!REGISTRY_CHOICE!"=="1" (
  where aws >nul 2>&1
  if !ERRORLEVEL! neq 0 (
    echo The AWS CLI is required
    exit /b 1
  )
  set /p AWS_REGION="Enter the AWS region (for example us-east-1): "
  set /p AWS_ACCOUNT_ID="Enter the AWS account ID: "
  set "ECR_REPO="
  set /p ECR_REPO="Enter the ECR repository name (press Enter for defender-1): "
  if "!ECR_REPO!"=="" set "ECR_REPO=!IMAGE_NAME!"
) else if "!REGISTRY_CHOICE!"=="2" (
  set /p DOCKER_USERNAME="Enter the Docker Hub username: "
  set /p DOCKER_PASSWORD="Enter the Docker Hub password or access token: "
) else (
  echo Choose 1 or 2
  exit /b 1
)

set "IMAGE_TAG="
set /p IMAGE_TAG="Enter IMAGE_TAG (press Enter for latest): "
set "RAW_TAG=!IMAGE_TAG!"
set "TAG_FILE=%TEMP%\defender-1-tag.txt"
powershell -NoProfile -Command "$t = ($env:RAW_TAG).ToLower() -replace '[^a-z0-9._-]+','-'; $t = $t.Trim('-'); if ([string]::IsNullOrEmpty($t)) { $t = 'latest' }; [System.IO.File]::WriteAllText($env:TAG_FILE, ':' + $t)"
if !ERRORLEVEL! neq 0 (
  echo Could not sanitize the image tag
  exit /b 1
)
set /p TAG_PART=<"!TAG_FILE!"
del "!TAG_FILE!" >nul 2>&1

if "!REGISTRY_CHOICE!"=="1" (
  set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
  set "FULL_IMAGE_NAME=!REGISTRY_URL!/!ECR_REPO!!TAG_PART!"
) else (
  set "RAW_USER=!DOCKER_USERNAME!"
  set "USER_FILE=%TEMP%\defender-1-user.txt"
  powershell -NoProfile -Command "[System.IO.File]::WriteAllText($env:USER_FILE, $env:RAW_USER.ToLower())"
  set /p DOCKER_USER_LC=<"!USER_FILE!"
  del "!USER_FILE!" >nul 2>&1
  set "FULL_IMAGE_NAME=!DOCKER_USER_LC!/!IMAGE_NAME!!TAG_PART!"
)

echo Building image !FULL_IMAGE_NAME!
docker build -f Dockerfile -t !FULL_IMAGE_NAME! .
if !ERRORLEVEL! neq 0 (
  echo Docker build failed
  exit /b 1
)
echo Build finished

if "!REGISTRY_CHOICE!"=="1" (
  echo Logging in to AWS ECR
  aws ecr get-login-password --region !AWS_REGION! | docker login --username AWS --password-stdin !REGISTRY_URL!
  if !ERRORLEVEL! neq 0 (echo ECR login failed & exit /b 1)
  aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
  if !ERRORLEVEL! neq 0 (
    echo Creating ECR repository...
    aws ecr create-repository --repository-name !ECR_REPO! --region !AWS_REGION!
    if !ERRORLEVEL! neq 0 (echo ECR repository creation failed & exit /b 1)
  )
) else (
  echo Logging in to Docker Hub
  echo !DOCKER_PASSWORD! | docker login --username !DOCKER_USERNAME! --password-stdin
  if !ERRORLEVEL! neq 0 (echo Docker Hub login failed & exit /b 1)
)

echo Pushing !FULL_IMAGE_NAME!
docker push !FULL_IMAGE_NAME!
if !ERRORLEVEL! neq 0 (
  echo Docker push failed
  exit /b 1
)
echo Push finished. Image URI is !FULL_IMAGE_NAME!
echo Use this image URI when running scripts\deploy-image.bat
endlocal
