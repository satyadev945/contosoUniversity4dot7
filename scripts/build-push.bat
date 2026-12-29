@echo off & setlocal enabledelayedexpansion
rem Build the Docker image and push it to AWS ECR or Docker Hub.
rem Run from the repository root with scripts\build-push.bat
rem The image is a Windows container, so run this on a Docker host in Windows containers mode.

set "PROJECT_NAME=dotnet10-upgrade-mssql-db"
set "TMP_OUT=%TEMP%\build-push-out.txt"

where docker >nul 2>&1
if !ERRORLEVEL! neq 0 (echo Docker is not installed or not on the PATH & exit /b 1)

set "IMAGE_NAME=%PROJECT_NAME%"
powershell -NoProfile -Command "$n=$env:IMAGE_NAME.ToLower(); $n=[regex]::Replace($n,'[^a-z0-9]+','-').Trim('-'); Write-Output $n" > "%TMP_OUT%"
set /p IMAGE_NAME=<"%TMP_OUT%"

echo === Build and push !IMAGE_NAME! ===
echo Select the registry
echo   1. AWS ECR - Amazon Elastic Container Registry
echo   2. Docker Hub
set /p REGISTRY_CHOICE="Enter 1 or 2: "

if "!REGISTRY_CHOICE!"=="1" goto ecr_details
if "!REGISTRY_CHOICE!"=="2" goto hub_details
echo Enter 1 or 2
exit /b 1

:ecr_details
where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (echo The AWS CLI is not installed or not on the PATH & exit /b 1)
set /p AWS_REGION="Enter the AWS region, for example us-east-1: "
set /p AWS_ACCOUNT_ID="Enter the AWS account ID: "
set /p ECR_REPO="Enter the ECR repository name, or press Enter for the default: "
if "!ECR_REPO!"=="" set "ECR_REPO=!IMAGE_NAME!"
if "!AWS_REGION!"=="" (echo The AWS region is required & exit /b 1)
if "!AWS_ACCOUNT_ID!"=="" (echo The AWS account ID is required & exit /b 1)
powershell -NoProfile -Command "$n=$env:ECR_REPO.ToLower(); $n=[regex]::Replace($n,'[^a-z0-9]+','-').Trim('-'); Write-Output $n" > "%TMP_OUT%"
set /p ECR_REPO=<"%TMP_OUT%"
set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
set "REPO_PATH=!ECR_REPO!"
goto ask_tag

:hub_details
set /p DOCKER_USERNAME="Enter the Docker Hub username: "
set /p DOCKER_PASSWORD="Enter the Docker Hub password or access token: "
set /p DOCKER_REPO="Enter the repository name, or press Enter for the default: "
if "!DOCKER_REPO!"=="" set "DOCKER_REPO=!IMAGE_NAME!"
if "!DOCKER_USERNAME!"=="" (echo The Docker Hub username is required & exit /b 1)
if "!DOCKER_PASSWORD!"=="" (echo The Docker Hub password is required & exit /b 1)
powershell -NoProfile -Command "$n=$env:DOCKER_REPO.ToLower(); $n=[regex]::Replace($n,'[^a-z0-9]+','-').Trim('-'); Write-Output $n" > "%TMP_OUT%"
set /p DOCKER_REPO=<"%TMP_OUT%"
set "REGISTRY_URL=docker.io"
set "REPO_PATH=!DOCKER_USERNAME!/!DOCKER_REPO!"
goto ask_tag

:ask_tag
set "IMAGE_TAG="
set /p IMAGE_TAG="Enter IMAGE_TAG, or press Enter for latest: "
powershell -NoProfile -Command "$t=[regex]::Replace([string]$env:IMAGE_TAG,'[^A-Za-z0-9_.-]+','-').Trim('-','.'); if(-not $t){$t='latest'}; Write-Output $t" > "%TMP_OUT%"
set /p IMAGE_TAG=<"%TMP_OUT%"
del "%TMP_OUT%" >nul 2>&1

set "FULL_IMAGE_NAME=!REGISTRY_URL!/!REPO_PATH!:!IMAGE_TAG!"
echo Image to build is !FULL_IMAGE_NAME!

echo Step 1 of 3 - building the image
docker build -f Dockerfile -t !FULL_IMAGE_NAME! .
if !ERRORLEVEL! neq 0 (echo Docker build failed & exit /b 1)

echo Step 2 of 3 - logging in to the registry
if "!REGISTRY_CHOICE!"=="1" goto login_ecr
echo !DOCKER_PASSWORD! | docker login --username !DOCKER_USERNAME! --password-stdin
if !ERRORLEVEL! neq 0 (echo Docker login failed & exit /b 1)
goto push_image

:login_ecr
aws ecr get-login-password --region !AWS_REGION! | docker login --username AWS --password-stdin !REGISTRY_URL!
if !ERRORLEVEL! neq 0 (echo ECR login failed & exit /b 1)
aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
if !ERRORLEVEL! neq 0 (echo Creating ECR repository... & aws ecr create-repository --repository-name !ECR_REPO! --region !AWS_REGION!)
if !ERRORLEVEL! neq 0 (echo Creating the ECR repository failed & exit /b 1)

:push_image
echo Step 3 of 3 - pushing the image
docker push !FULL_IMAGE_NAME!
if !ERRORLEVEL! neq 0 (echo Docker push failed & exit /b 1)

echo Done. The pushed image is !FULL_IMAGE_NAME!
echo Use this image URI with scripts\deploy-image.bat
endlocal
