#!/bin/bash
# Build the ContosoUniversity Windows container image and push it to Azure ACR or Docker Hub.
# Run from the repository root:  ./scripts/build-push.sh
# The build needs Docker switched to Windows containers (a Windows build host).
set -e
set -o pipefail

PROJECT_NAME="contosouniversity"
IMAGE_NAME=$(echo "$PROJECT_NAME" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//')

echo "=== Build and push: $IMAGE_NAME ==="

command -v docker >/dev/null 2>&1 || { echo "ERROR: docker is not installed or not on PATH"; exit 1; }

echo "Select the container registry:"
echo "  1. Azure Container Registry (ACR)"
echo "  2. Docker Hub"
read -r -p "Enter 1 or 2: " REGISTRY_CHOICE

case "$REGISTRY_CHOICE" in
  1)
    command -v az >/dev/null 2>&1 || { echo "ERROR: the Azure CLI (az) is not installed or not on PATH"; exit 1; }
    read -r -p "Enter the ACR name (without .azurecr.io): " ACR_NAME
    if [ -z "$ACR_NAME" ]; then
      echo "ERROR: the ACR name is required"
      exit 1
    fi
    ACR_NAME=$(echo "$ACR_NAME" | tr '[:upper:]' '[:lower:]')
    REGISTRY="${ACR_NAME}.azurecr.io"
    ;;
  2)
    read -r -p "Enter your Docker Hub username: " DOCKER_USERNAME
    if [ -z "$DOCKER_USERNAME" ]; then
      echo "ERROR: the Docker Hub username is required"
      exit 1
    fi
    read -r -s -p "Enter your Docker Hub password or access token: " DOCKER_PASSWORD
    echo ""
    if [ -z "$DOCKER_PASSWORD" ]; then
      echo "ERROR: the Docker Hub password is required"
      exit 1
    fi
    REGISTRY=$(echo "$DOCKER_USERNAME" | tr '[:upper:]' '[:lower:]')
    ;;
  *)
    echo "ERROR: choose 1 or 2"
    exit 1
    ;;
esac

read -r -p "Enter IMAGE_TAG (press Enter for latest): " IMAGE_TAG
IMAGE_TAG=$(echo "$IMAGE_TAG" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9._-' '-' | sed 's/^[-.]*//;s/[-.]*$//')
if [ -z "$IMAGE_TAG" ]; then
  IMAGE_TAG="latest"
fi

FULL_IMAGE_NAME="${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}"
echo "Image to build: $FULL_IMAGE_NAME"

echo "Step 1/3: building the image..."
docker build -f Dockerfile -t "$FULL_IMAGE_NAME" .
echo "Build finished."

echo "Step 2/3: logging in to the registry..."
if [ "$REGISTRY_CHOICE" = "1" ]; then
  az acr login --name $ACR_NAME
else
  echo "$DOCKER_PASSWORD" | docker login --username "$DOCKER_USERNAME" --password-stdin
fi
echo "Login succeeded."

echo "Step 3/3: pushing the image..."
docker push "$FULL_IMAGE_NAME"

echo "=== Done. Pushed $FULL_IMAGE_NAME ==="
echo "Use this image URI when running scripts/deploy-image.sh"
