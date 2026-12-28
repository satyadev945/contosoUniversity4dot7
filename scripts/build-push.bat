@echo off & setlocal enabledelayedexpansion
rem Build the res-dotnet Windows container image and push it to AWS ECR or Docker Hub.
rem Run from the repository root with scripts\build-push.bat
rem Docker must run in Windows containers mode.

set "PROJECT_NAME=res-dotnet"
set "IMAGE_NAME=res-dotnet"
set "TMP_OUT=%TEMP%\res-dotnet-build-push.txt"

echo === Build and push for !IMAGE_NAME! ===

where docker >nul 2>&1
if !ERRORLEVEL! neq 0 (
  echo Error - docker is not installed or not on the PATH
  exit /b 1
)

echo Select the registry
echo   1. AWS ECR
echo   2. Docker Hub
set "REGISTRY_CHOICE="
set /p REGISTRY_CHOICE="Enter 1 or 2: "

if "!REGISTRY_CHOICE!"=="1" goto ecr_details
if "!REGISTRY_CHOICE!"=="2" goto hub_details
echo Error - enter 1 or 2
exit /b 1

:ecr_details
where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (
  echo Error - the AWS CLI is not installed or not on the PATH
  exit /b 1
)
set "AWS_REGION="
set "AWS_ACCOUNT_ID="
set "ECR_REPO="
set /p AWS_REGION="Enter the AWS region, for example us-east-1: "
set /p AWS_ACCOUNT_ID="Enter the AWS account ID: "
set /p ECR_REPO="Enter the ECR repository name, or press Enter for !IMAGE_NAME!: "
if "!ECR_REPO!"=="" set "ECR_REPO=!IMAGE_NAME!"
if "!AWS_REGION!"=="" (
  echo Error - the AWS region is required
  exit /b 1
)
if "!AWS_ACCOUNT_ID!"=="" (
  echo Error - the AWS account ID is required
  exit /b 1
)
set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
powershell -NoProfile -Command "$r = ([string]$env:ECR_REPO).ToLower() -replace '[^a-z0-9]+','-'; $r = $r.Trim('-'); Write-Output $r" > "!TMP_OUT!"
set /p ECR_REPO=<"!TMP_OUT!"
set "REPO_PATH=!ECR_REPO!"
goto tag_step

:hub_details
set "DOCKER_USERNAME="
set "DOCKER_PASSWORD="
set /p DOCKER_USERNAME="Enter the Docker Hub username: "
set /p DOCKER_PASSWORD="Enter the Docker Hub password or access token: "
if "!DOCKER_USERNAME!"=="" (
  echo Error - the Docker Hub username is required
  exit /b 1
)
if "!DOCKER_PASSWORD!"=="" (
  echo Error - the Docker Hub password is required
  exit /b 1
)
set "REGISTRY_URL=docker.io"
set "REPO_PATH=!DOCKER_USERNAME!/!IMAGE_NAME!"
goto tag_step

:tag_step
set "IMAGE_TAG="
set /p IMAGE_TAG="Enter IMAGE_TAG, or press Enter for latest: "
powershell -NoProfile -Command "$t = ([string]$env:IMAGE_TAG).ToLower() -replace '[^a-z0-9._-]+','-'; $t = $t.Trim('-','.'); if (-not $t) { $t = 'latest' }; Write-Output $t" > "!TMP_OUT!"
set "IMAGE_TAG=latest"
set /p IMAGE_TAG=<"!TMP_OUT!"
powershell -NoProfile -Command "Write-Output ($env:REGISTRY_URL + '/' + $env:REPO_PATH.ToLower() + [char]58 + $env:IMAGE_TAG)" > "!TMP_OUT!"
set "FULL_IMAGE_NAME="
set /p FULL_IMAGE_NAME=<"!TMP_OUT!"
del "!TMP_OUT!" >nul 2>&1
if "!FULL_IMAGE_NAME!"=="" (
  echo Error - could not build the image name
  exit /b 1
)
echo Image to build is !FULL_IMAGE_NAME!

echo Step 1 of 3 - building the Docker image...
docker build -f Dockerfile -t "!FULL_IMAGE_NAME!" .
if !ERRORLEVEL! neq 0 (
  echo Docker build failed
  exit /b 1
)
echo Build completed

if "!REGISTRY_CHOICE!"=="2" goto hub_login

echo Step 2 of 3 - logging in to AWS ECR...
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
    echo Creating the ECR repository failed
    exit /b 1
  )
)
goto push_step

:hub_login
echo Step 2 of 3 - logging in to Docker Hub...
echo !DOCKER_PASSWORD! | docker login --username !DOCKER_USERNAME! --password-stdin
if !ERRORLEVEL! neq 0 (
  echo Docker Hub login failed
  exit /b 1
)

:push_step
echo Step 3 of 3 - pushing the image...
docker push "!FULL_IMAGE_NAME!"
if !ERRORLEVEL! neq 0 (
  echo Docker push failed
  exit /b 1
)

echo Push completed
echo FULL_IMAGE_NAME is !FULL_IMAGE_NAME!
echo Use this image URI when deploy-image.bat asks for it.
endlocal
