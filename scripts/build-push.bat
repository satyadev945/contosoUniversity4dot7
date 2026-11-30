@echo off & setlocal enabledelayedexpansion
rem Builds the application image and pushes it to AWS ECR or Docker Hub.
rem Run from the repository root with scripts\build-push.bat

set "PROJECT_NAME=Mono-CS-Mqqsl-db-1"
set "IMAGE_NAME=mono-cs-mqqsl-db-1"

echo === Build and push - !IMAGE_NAME! ===
echo Select the registry
echo   1. AWS ECR
echo   2. Docker Hub
set /p REGISTRY_CHOICE="Enter 1 or 2: "

if "!REGISTRY_CHOICE!"=="1" (
    where aws >nul 2>&1
    if !ERRORLEVEL! neq 0 (
        echo ERROR - the AWS CLI is required
        exit /b 1
    )
    set /p AWS_REGION="Enter the AWS region, for example us-east-1: "
    set /p AWS_ACCOUNT_ID="Enter the AWS account ID: "
    set /p ECR_REPO="Enter the ECR repository name, or press Enter for !IMAGE_NAME!: "
    if "!ECR_REPO!"=="" set "ECR_REPO=!IMAGE_NAME!"
) else if "!REGISTRY_CHOICE!"=="2" (
    set /p DOCKER_USERNAME="Enter your Docker Hub username: "
    set /p DOCKER_PASSWORD="Enter your Docker Hub password or access token: "
) else (
    echo ERROR - invalid choice, enter 1 or 2
    exit /b 1
)

where docker >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo ERROR - docker is required
    exit /b 1
)

set "IMAGE_TAG="
set /p IMAGE_TAG="Enter IMAGE_TAG, or press Enter for latest: "
if "!IMAGE_TAG!"=="" set "IMAGE_TAG=latest"

rem Sanitize the tag with PowerShell string manipulation
set "TAG_FILE=%TEMP%\image_tag_%RANDOM%.txt"
powershell -NoProfile -Command "('!IMAGE_TAG!').ToLower() -replace '[^a-z0-9._-]+','-' -replace '^-+','' -replace '-+$','' | Set-Content -NoNewline -Path '!TAG_FILE!'"
set /p IMAGE_TAG=<"!TAG_FILE!"
del "!TAG_FILE!" >nul 2>&1
if "!IMAGE_TAG!"=="" set "IMAGE_TAG=latest"

if "!REGISTRY_CHOICE!"=="1" (
    set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
    set "FULL_IMAGE_NAME=!REGISTRY_URL!/!ECR_REPO!:!IMAGE_TAG!"
) else (
    set "USER_FILE=%TEMP%\docker_user_%RANDOM%.txt"
    powershell -NoProfile -Command "('!DOCKER_USERNAME!').ToLower() | Set-Content -NoNewline -Path '!USER_FILE!'"
    set /p DOCKER_USER_LC=<"!USER_FILE!"
    del "!USER_FILE!" >nul 2>&1
    set "FULL_IMAGE_NAME=!DOCKER_USER_LC!/!IMAGE_NAME!:!IMAGE_TAG!"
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
    echo Checking the ECR repository
    aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
    if !ERRORLEVEL! neq 0 (echo Creating ECR repository... & aws ecr create-repository --repository-name !ECR_REPO! --region !AWS_REGION!)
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

echo === Done. Image pushed - !FULL_IMAGE_NAME! ===
echo Use this image URI with scripts\deploy-image.bat
endlocal
