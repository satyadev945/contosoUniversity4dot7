@echo off & setlocal enabledelayedexpansion
rem Build the application image and push it to AWS ECR or Docker Hub.
rem Run from the repository root with scripts\build-push.bat
rem The image is a Windows container (Windows Server 2019), so Docker must be in Windows-container mode.

set "PROJECT_NAME=retest-dotnet-with-mssql-db"
set "IMAGE_NAME=retest-dotnet-with-mssql-db"

echo === Build and push for !IMAGE_NAME! ===

where docker >nul 2>&1
if !ERRORLEVEL! neq 0 (echo docker is not installed or not on the PATH & exit /b 1)

rem A colon character built without typing it, for the image name and tag separator
powershell -NoProfile -Command "[Console]::Out.Write([char]58)" > "%TEMP%\bp_colon.txt"
set /p COLON=<"%TEMP%\bp_colon.txt"
del "%TEMP%\bp_colon.txt" >nul 2>&1

echo Select the registry
echo   1. AWS ECR
echo   2. Docker Hub
set REGISTRY_CHOICE=
set /p REGISTRY_CHOICE="Enter 1 or 2: "

if "!REGISTRY_CHOICE!"=="1" goto ecr_details
if "!REGISTRY_CHOICE!"=="2" goto hub_details
echo Enter 1 or 2
exit /b 1

:ecr_details
where aws >nul 2>&1
if !ERRORLEVEL! neq 0 (echo The AWS CLI is not installed or not on the PATH & exit /b 1)
set AWS_REGION=
set AWS_ACCOUNT_ID=
set /p AWS_REGION="Enter the AWS region (for example us-east-1): "
set /p AWS_ACCOUNT_ID="Enter the AWS account ID: "
if "!AWS_REGION!"=="" (echo The AWS region is required & exit /b 1)
if "!AWS_ACCOUNT_ID!"=="" (echo The AWS account ID is required & exit /b 1)
set "REGISTRY_URL=!AWS_ACCOUNT_ID!.dkr.ecr.!AWS_REGION!.amazonaws.com"
set "ECR_REPO=!IMAGE_NAME!"
set "REPO_PATH=!REGISTRY_URL!/!ECR_REPO!"
goto tag_step

:hub_details
set DOCKER_USERNAME=
set DOCKER_PASSWORD=
set /p DOCKER_USERNAME="Enter the Docker Hub username: "
set /p DOCKER_PASSWORD="Enter the Docker Hub password or access token: "
if "!DOCKER_USERNAME!"=="" (echo The Docker Hub username is required & exit /b 1)
if "!DOCKER_PASSWORD!"=="" (echo The Docker Hub password is required & exit /b 1)
powershell -NoProfile -Command "[Console]::Out.Write('!DOCKER_USERNAME!'.ToLower())" > "%TEMP%\bp_user.txt"
set /p DOCKER_USERNAME=<"%TEMP%\bp_user.txt"
del "%TEMP%\bp_user.txt" >nul 2>&1
set "REPO_PATH=!DOCKER_USERNAME!/!IMAGE_NAME!"
goto tag_step

:tag_step
set IMAGE_TAG=
set /p IMAGE_TAG="Enter IMAGE_TAG (press Enter for latest): "
powershell -NoProfile -Command "$t = ('!IMAGE_TAG!').ToLower() -replace '[^a-z0-9_.-]','-'; $t = $t.Trim('-','.'); if (-not $t) { $t = 'latest' }; [Console]::Out.Write($t)" > "%TEMP%\bp_tag.txt"
set IMAGE_TAG=
set /p IMAGE_TAG=<"%TEMP%\bp_tag.txt"
del "%TEMP%\bp_tag.txt" >nul 2>&1
if "!IMAGE_TAG!"=="" set "IMAGE_TAG=latest"

set "FULL_IMAGE_NAME=!REPO_PATH!!COLON!!IMAGE_TAG!"
echo Image to build is !FULL_IMAGE_NAME!

echo Step 1 building the image...
docker build -f Dockerfile -t !FULL_IMAGE_NAME! .
if !ERRORLEVEL! neq 0 (echo Docker build failed & exit /b 1)
echo Build finished

if "!REGISTRY_CHOICE!"=="2" goto hub_login

echo Step 2 logging in to AWS ECR...
aws ecr get-login-password --region !AWS_REGION! | docker login --username AWS --password-stdin !REGISTRY_URL!
if !ERRORLEVEL! neq 0 (echo ECR login failed & exit /b 1)

echo Step 3 checking the ECR repository !ECR_REPO!...
aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
if !ERRORLEVEL! neq 0 (echo Creating ECR repository... & aws ecr create-repository --repository-name !ECR_REPO! --region !AWS_REGION!)
aws ecr describe-repositories --repository-names !ECR_REPO! --region !AWS_REGION! >nul 2>&1
if !ERRORLEVEL! neq 0 (echo The ECR repository could not be created & exit /b 1)
goto push_step

:hub_login
echo Step 2 logging in to Docker Hub...
echo !DOCKER_PASSWORD! | docker login --username !DOCKER_USERNAME! --password-stdin
if !ERRORLEVEL! neq 0 (echo Docker Hub login failed & exit /b 1)

:push_step
echo Pushing !FULL_IMAGE_NAME! ...
docker push !FULL_IMAGE_NAME!
if !ERRORLEVEL! neq 0 (echo Docker push failed & exit /b 1)

echo === Done ===
echo Pushed image !FULL_IMAGE_NAME!
echo Use this image URI when scripts\deploy-image.bat asks for it
endlocal
