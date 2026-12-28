@echo off
setlocal enabledelayedexpansion
rem Build the Docker image and push it to Azure Container Registry (ACR) or Docker Hub.
rem Run from the repository root: scripts\build-push.bat
rem The image is a Windows container, build it with Docker in Windows containers mode.

set "PROJECT_NAME=Check dotnet with mssql db"
set "TMP_FILE=%TEMP%\build-push-value.tmp"

set "RAW_VALUE=!PROJECT_NAME!"
powershell -NoProfile -Command "$v = $env:RAW_VALUE.ToLower() -replace '[^a-z0-9]+','-'; $v.Trim('-') | Set-Content -NoNewline -Path $env:TMP_FILE"
set /p IMAGE_NAME=<"!TMP_FILE!"
del "!TMP_FILE!" >nul 2>&1

echo === Build and push for !IMAGE_NAME! ===
echo Select the container registry
echo   1. Azure Container Registry (ACR)
echo   2. Docker Hub
set /p REGISTRY_CHOICE="Enter 1 or 2: "

if "!REGISTRY_CHOICE!"=="1" (
    set /p ACR_NAME="Enter the ACR name (without .azurecr.io): "
    if "!ACR_NAME!"=="" (
        echo ACR name is required
        exit /b 1
    )
) else if "!REGISTRY_CHOICE!"=="2" (
    set /p DOCKER_USERNAME="Enter the Docker Hub username: "
    if "!DOCKER_USERNAME!"=="" (
        echo Docker Hub username is required
        exit /b 1
    )
    set /p DOCKER_PASSWORD="Enter the Docker Hub password or access token: "
    if "!DOCKER_PASSWORD!"=="" (
        echo Docker Hub password is required
        exit /b 1
    )
) else (
    echo Invalid choice
    exit /b 1
)

set /p IMAGE_TAG="Enter IMAGE_TAG (press Enter for latest): "
set "RAW_VALUE=!IMAGE_TAG!"
powershell -NoProfile -Command "$v = $env:RAW_VALUE.ToLower() -replace '[^a-z0-9._-]+','-'; $v = $v.Trim('-','.'); if ($v -eq '') { $v = 'latest' }; Set-Content -NoNewline -Path $env:TMP_FILE -Value $v"
set /p IMAGE_TAG=<"!TMP_FILE!"
del "!TMP_FILE!" >nul 2>&1
if "!IMAGE_TAG!"=="" set "IMAGE_TAG=latest"

if "!REGISTRY_CHOICE!"=="1" (
    set "RAW_VALUE=!ACR_NAME!"
    powershell -NoProfile -Command "Set-Content -NoNewline -Path $env:TMP_FILE -Value $env:RAW_VALUE.ToLower()"
    set /p ACR_NAME=<"!TMP_FILE!"
    del "!TMP_FILE!" >nul 2>&1
    set "FULL_IMAGE_NAME=!ACR_NAME!.azurecr.io/!IMAGE_NAME!"
) else (
    set "RAW_VALUE=!DOCKER_USERNAME!"
    powershell -NoProfile -Command "Set-Content -NoNewline -Path $env:TMP_FILE -Value $env:RAW_VALUE.ToLower()"
    set /p DOCKER_USERNAME=<"!TMP_FILE!"
    del "!TMP_FILE!" >nul 2>&1
    set "FULL_IMAGE_NAME=!DOCKER_USERNAME!/!IMAGE_NAME!"
)
set "FULL_IMAGE_NAME=!FULL_IMAGE_NAME!:!IMAGE_TAG!"

echo Image to build is !FULL_IMAGE_NAME!

echo Step 1 of 3 - logging in to the registry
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
echo Login succeeded

echo Step 2 of 3 - building the image
docker build -f Dockerfile -t !FULL_IMAGE_NAME! .
if !ERRORLEVEL! neq 0 (
    echo Docker build failed
    exit /b 1
)
echo Build succeeded

echo Step 3 of 3 - pushing the image
docker push !FULL_IMAGE_NAME!
if !ERRORLEVEL! neq 0 (
    echo Docker push failed
    exit /b 1
)
echo Push succeeded

echo Done. Image pushed as !FULL_IMAGE_NAME!
echo Deploy it with scripts\deploy-image.bat
endlocal
