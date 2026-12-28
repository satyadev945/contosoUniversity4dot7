@echo off & setlocal enabledelayedexpansion
rem Build the ContosoUniversity Windows container image and push it to Azure ACR or Docker Hub.
rem Run from the repository root with scripts\build-push.bat
rem The build needs Docker switched to Windows containers.

set "PROJECT_NAME=contosouniversity"
set "TMP_FILE=%TEMP%\cu-build-push.txt"

powershell -NoProfile -Command "$n='!PROJECT_NAME!'.ToLower() -replace '[^a-z0-9]+','-'; $n.Trim('-')" > "!TMP_FILE!"
set "IMAGE_NAME="
set /p IMAGE_NAME=<"!TMP_FILE!"
if "!IMAGE_NAME!"=="" (
    echo Could not compute the image name
    exit /b 1
)

echo === Build and push !IMAGE_NAME! ===

where docker >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo Docker is not installed or not on PATH
    exit /b 1
)

echo Select the container registry
echo   1. Azure Container Registry - ACR
echo   2. Docker Hub
set "REGISTRY_CHOICE="
set /p REGISTRY_CHOICE="Enter 1 or 2: "

if "!REGISTRY_CHOICE!"=="1" goto acr
if "!REGISTRY_CHOICE!"=="2" goto dockerhub
echo Choose 1 or 2
exit /b 1

:acr
where az >nul 2>&1
if !ERRORLEVEL! neq 0 (
    echo The Azure CLI az is not installed or not on PATH
    exit /b 1
)
set "ACR_NAME="
set /p ACR_NAME="Enter the ACR name without .azurecr.io: "
if "!ACR_NAME!"=="" (
    echo The ACR name is required
    exit /b 1
)
powershell -NoProfile -Command "'!ACR_NAME!'.ToLower()" > "!TMP_FILE!"
set /p ACR_NAME=<"!TMP_FILE!"
set "REGISTRY=!ACR_NAME!.azurecr.io"
goto tag

:dockerhub
set "DOCKER_USERNAME="
set "DOCKER_PASSWORD="
set /p DOCKER_USERNAME="Enter your Docker Hub username: "
if "!DOCKER_USERNAME!"=="" (
    echo The Docker Hub username is required
    exit /b 1
)
set /p DOCKER_PASSWORD="Enter your Docker Hub password or access token: "
if "!DOCKER_PASSWORD!"=="" (
    echo The Docker Hub password is required
    exit /b 1
)
powershell -NoProfile -Command "'!DOCKER_USERNAME!'.ToLower()" > "!TMP_FILE!"
set /p REGISTRY=<"!TMP_FILE!"
goto tag

:tag
set "IMAGE_TAG="
set /p IMAGE_TAG="Enter IMAGE_TAG - press Enter for latest: "
if not "!IMAGE_TAG!"=="" (
    powershell -NoProfile -Command "$t='!IMAGE_TAG!'.ToLower() -replace '[^a-z0-9._-]+','-'; $t.Trim('-','.')" > "!TMP_FILE!"
    set "IMAGE_TAG="
    set /p IMAGE_TAG=<"!TMP_FILE!"
)
if "!IMAGE_TAG!"=="" set "IMAGE_TAG=latest"
del "!TMP_FILE!" >nul 2>&1

set "FULL_IMAGE_NAME=!REGISTRY!/!IMAGE_NAME!"
set "FULL_IMAGE_NAME=!FULL_IMAGE_NAME!:!IMAGE_TAG!"
echo Image to build !FULL_IMAGE_NAME!

echo Step 1 of 3 - building the image
docker build -f Dockerfile -t !FULL_IMAGE_NAME! .
if !ERRORLEVEL! neq 0 (
    echo Docker build failed
    exit /b 1
)

echo Step 2 of 3 - logging in to the registry
if "!REGISTRY_CHOICE!"=="1" (
    az acr login --name !ACR_NAME!
    if !ERRORLEVEL! neq 0 (
        echo ACR login failed
        exit /b 1
    )
) else (
    echo !DOCKER_PASSWORD! | docker login --username !DOCKER_USERNAME! --password-stdin
    if !ERRORLEVEL! neq 0 (
        echo Docker login failed
        exit /b 1
    )
)

echo Step 3 of 3 - pushing the image
docker push !FULL_IMAGE_NAME!
if !ERRORLEVEL! neq 0 (
    echo Docker push failed
    exit /b 1
)

echo === Done. Pushed !FULL_IMAGE_NAME! ===
echo Use this image URI when running scripts\deploy-image.bat
endlocal
