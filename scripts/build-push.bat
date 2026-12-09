@echo off
setlocal enabledelayedexpansion

REM Build and push script for ContosoUniversity
REM Builds a Windows container image and pushes it to AWS ECR

set "PROJECT_NAME=ContosoUniversity"
REM Sanitize image name: lowercase, replace non-alphanumeric with hyphens
for /f "delims=" %%i in ('powershell -Command "$p = '%PROJECT_NAME%' | ForEach-Object { $_.ToString().ToLower() }; $n = $p -replace '[^a-z0-9]', '-'; $n.Trim('-'); $n"') do set "IMAGE_NAME=%%i"

echo === ContosoUniversity Build and Push ===
echo Image name - !IMAGE_NAME!

set /p AWS_REGION="Enter AWS region (e.g., us-east-1): "
if "!AWS_REGION!"=="" (
    echo Error: AWS region is required
    exit /b 1
)

set /p ECR_REPO="Enter ECR repository name (default: !IMAGE_NAME!): "
if "!ECR_REPO!"=="" (
    set "ECR_REPO=!IMAGE_NAME!"
)

set /p IMAGE_TAG="Enter image tag (default: latest): "
if "!IMAGE_TAG!"=="" (
    set "IMAGE_TAG=latest"
)

for /f "delims=" %%i in ('aws sts get-caller-identity --query Account --output text --region !AWS_REGION!') do set "AWS_ACCOUNT_ID=%%i"
set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
for /f "delims=" %%i in ('powershell -Command "$r='!REGISTRY_URL!'; $e='!ECR_REPO!'; $t='!IMAGE_TAG!'; Write-Output ($r + '/' + $e + ':' + $t)"') do set "FULL_IMAGE_NAME=%%i"

echo Registry - !REGISTRY_URL!
echo Repository - !ECR_REPO!
echo Full image name - !FULL_IMAGE_NAME!

echo === Logging in to Amazon ECR ===
aws ecr get-login-password --region !AWS_REGION! | docker login --username AWS --password-stdin !REGISTRY_URL!
if !ERRORLEVEL! neq 0 (
    echo ECR login failed
    exit /b 1
)

echo === Checking ECR repository ===
aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo Creating ECR repository...
    aws ecr create-repository --repository-name !ECR_REPO! --region !AWS_REGION!
)

echo === Building Docker image ===
docker build -f Dockerfile -t "!FULL_IMAGE_NAME!" .
if !ERRORLEVEL! neq 0 (
    echo Docker build failed
    exit /b 1
)

echo === Pushing Docker image ===
docker push "!FULL_IMAGE_NAME!"
if !ERRORLEVEL! neq 0 (
    echo Docker push failed
    exit /b 1
)

echo === Build and push complete ===
echo Image - !FULL_IMAGE_NAME!

endlocal
