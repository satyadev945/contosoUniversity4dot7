#!/bin/bash
# Build the Docker image and push it to Azure Container Registry (ACR) or Docker Hub.
# Run from the repository root: ./scripts/build-push.sh
# The image is a Windows container: build it on a Windows host with Docker in Windows containers mode.
set -e
set -o pipefail

PROJECT_NAME="Check dotnet with mssql db"
IMAGE_NAME=$(echo "$PROJECT_NAME" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//')

echo "=== Build and push: $IMAGE_NAME ==="
echo "Select the container registry:"
echo "  1. Azure Container Registry (ACR)"
echo "  2. Docker Hub"
read -r -p "Enter 1 or 2: " REGISTRY_CHOICE

case "$REGISTRY_CHOICE" in
  1)
    read -r -p "Enter the ACR name (without .azurecr.io): " ACR_NAME
    if [ -z "$ACR_NAME" ]; then
      echo "ACR name is required"
      exit 1
    fi
    ;;
  2)
    read -r -p "Enter the Docker Hub username: " DOCKER_USERNAME
    if [ -z "$DOCKER_USERNAME" ]; then
      echo "Docker Hub username is required"
      exit 1
    fi
    read -r -s -p "Enter the Docker Hub password or access token: " DOCKER_PASSWORD
    echo ""
    if [ -z "$DOCKER_PASSWORD" ]; then
      echo "Docker Hub password is required"
      exit 1
    fi
    ;;
  *)
    echo "Invalid choice: $REGISTRY_CHOICE"
    exit 1
    ;;
esac

read -r -p "Enter IMAGE_TAG (press Enter for latest): " IMAGE_TAG
IMAGE_TAG=$(echo "$IMAGE_TAG" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9._-' '-' | sed 's/^[-.]*//;s/[-.]*$//')
if [ -z "$IMAGE_TAG" ]; then
  IMAGE_TAG="latest"
fi

if [ "$REGISTRY_CHOICE" = "1" ]; then
  ACR_NAME=$(echo "$ACR_NAME" | tr '[:upper:]' '[:lower:]')
  FULL_IMAGE_NAME="${ACR_NAME}.azurecr.io/${IMAGE_NAME}:${IMAGE_TAG}"
else
  DOCKER_USERNAME=$(echo "$DOCKER_USERNAME" | tr '[:upper:]' '[:lower:]')
  FULL_IMAGE_NAME="${DOCKER_USERNAME}/${IMAGE_NAME}:${IMAGE_TAG}"
fi

echo "Image to build: $FULL_IMAGE_NAME"

echo "Step 1/3: Logging in to the registry..."
if [ "$REGISTRY_CHOICE" = "1" ]; then
  az acr login --name "$ACR_NAME"
else
  echo "$DOCKER_PASSWORD" | docker login --username "$DOCKER_USERNAME" --password-stdin
fi
echo "Login succeeded"

echo "Step 2/3: Building the image..."
docker build -f Dockerfile -t "$FULL_IMAGE_NAME" .
echo "Build succeeded"

echo "Step 3/3: Pushing the image..."
docker push "$FULL_IMAGE_NAME"
echo "Push succeeded"

echo "Done. Image pushed: $FULL_IMAGE_NAME"
echo "Deploy it with: ./scripts/deploy-image.sh"
