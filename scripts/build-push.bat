@echo off & setlocal enabledelayedexpansion
rem Builds the Windows container image of Retest-Msql-M-Mono-Cs -2 and pushes it to AWS ECR or Docker Hub.
rem Run from the repository root. Docker must run in Windows containers mode.

set "PROJECT_NAME=Retest-Msql-M-Mono-Cs -2"
powershell -NoProfile -Command "('!PROJECT_NAME!').ToLower() -replace '[^a-z0-9]+','-' -replace '^-+','' -replace '-+$',''" > "%TEMP%\image-name.txt"
set /p IMAGE_NAME=<"%TEMP%\image-name.txt"
del "%TEMP%\image-name.txt" >nul 2>&1

where docker >nul 2>&1
if !ERRORLEVEL! neq 0 (
  echo ERROR docker is not installed
  exit /b 1
)

echo Select the registry
echo 1. AWS ECR - the target platform's registry
echo 2. Docker Hub
set /p REGISTRY_CHOICE="Enter 1 or 2: "

if "!REGISTRY_CHOICE!"=="1" (
  where aws >nul 2>&1
  if !ERRORLEVEL! neq 0 (
    echo ERROR the AWS CLI is not installed
    exit /b 1
  )
  set /p AWS_REGION="Enter the AWS region, for example us-east-1: "
  set /p AWS_ACCOUNT_ID="Enter the AWS account ID: "
  set /p ECR_REPO="Enter the ECR repository name, or press Enter for the default: "
  if "!ECR_REPO!"=="" set "ECR_REPO=!IMAGE_NAME!"
  set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
  set "REPO_PATH=!REGISTRY_URL!/!ECR_REPO!"
) else if "!REGISTRY_CHOICE!"=="2" (
  set /p DOCKER_USERNAME="Enter the Docker Hub username: "
  set /p DOCKER_PASSWORD="Enter the Docker Hub password or access token: "
  set /p DOCKER_REPO="Enter the repository name, or press Enter for the default: "
  if "!DOCKER_REPO!"=="" set "DOCKER_REPO=!IMAGE_NAME!"
  set "REPO_PATH=!DOCKER_USERNAME!/!DOCKER_REPO!"
) else (
  echo ERROR choose 1 or 2
  exit /b 1
)

set /p IMAGE_TAG="Enter IMAGE_TAG, or press Enter for latest: "
if "!IMAGE_TAG!"=="" set "IMAGE_TAG=latest"
powershell -NoProfile -Command "$t = ('!IMAGE_TAG!').ToLower() -replace '[^a-z0-9._-]+','-' -replace '^-+','' -replace '-+$',''; if ($t -eq '') { $t = 'latest' }; $t" > "%TEMP%\image-tag.txt"
set /p IMAGE_TAG=<"%TEMP%\image-tag.txt"
del "%TEMP%\image-tag.txt" >nul 2>&1

echo Step 1 of 3 building the image !REPO_PATH! with tag !IMAGE_TAG!
docker build -f Dockerfile -t "!REPO_PATH!:!IMAGE_TAG!" .
if !ERRORLEVEL! neq 0 (echo Docker build failed & exit /b 1)

echo Step 2 of 3 logging in to the registry
if "!REGISTRY_CHOICE!"=="1" (
  aws ecr get-login-password --region !AWS_REGION! | docker login --username AWS --password-stdin !REGISTRY_URL!
  if !ERRORLEVEL! neq 0 (echo ECR login failed & exit /b 1)
  aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
  if !ERRORLEVEL! neq 0 (echo Creating ECR repository... & aws ecr create-repository --repository-name !ECR_REPO! --region !AWS_REGION!)
) else (
  echo !DOCKER_PASSWORD! | docker login --username !DOCKER_USERNAME! --password-stdin
  if !ERRORLEVEL! neq 0 (echo Docker Hub login failed & exit /b 1)
)

echo Step 3 of 3 pushing the image
docker push "!REPO_PATH!:!IMAGE_TAG!"
if !ERRORLEVEL! neq 0 (echo Docker push failed & exit /b 1)

echo Done. The image !REPO_PATH! with tag !IMAGE_TAG! is pushed.
echo Use this image URI with scripts\deploy-image.bat
endlocal
