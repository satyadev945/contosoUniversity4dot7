#!/bin/bash
# Build the ContosoUniversity Windows container image and push it to AWS ECR or Docker Hub.
# Run from the repository root: ./scripts/build-push.sh
# Requires docker (in Windows-containers mode, on a Windows host) and, for ECR, the AWS CLI.
set -e
set -o pipefail

PROJECT_NAME="ContosoUniversity"
IMAGE_NAME=$(echo "$PROJECT_NAME" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//')

echo "=== Build and push: $IMAGE_NAME ==="
echo "Select the registry:"
echo "  1. AWS ECR"
echo "  2. Docker Hub"
read -p "Enter 1 or 2: " REGISTRY_CHOICE

if [ "$REGISTRY_CHOICE" = "1" ]; then
  command -v aws >/dev/null 2>&1 || { echo "ERROR: the AWS CLI is required for ECR"; exit 1; }
  read -p "Enter the AWS region (for example us-east-1): " AWS_REGION
  read -p "Enter the AWS account ID: " AWS_ACCOUNT_ID
  read -p "Enter the ECR repository name [$IMAGE_NAME]: " ECR_REPO
  ECR_REPO=${ECR_REPO:-$IMAGE_NAME}
  ECR_REPO=$(echo "$ECR_REPO" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//')
  REGISTRY_URL="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
  REPO_PATH="$ECR_REPO"
elif [ "$REGISTRY_CHOICE" = "2" ]; then
  read -p "Enter your Docker Hub username: " DOCKER_USERNAME
  read -s -p "Enter your Docker Hub password or access token: " DOCKER_PASSWORD
  echo ""
  read -p "Enter the repository name [$IMAGE_NAME]: " DOCKER_REPO
  DOCKER_REPO=${DOCKER_REPO:-$IMAGE_NAME}
  DOCKER_REPO=$(echo "$DOCKER_REPO" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//')
  DOCKER_USERNAME_LC=$(echo "$DOCKER_USERNAME" | tr '[:upper:]' '[:lower:]')
  REGISTRY_URL="docker.io"
  REPO_PATH="${DOCKER_USERNAME_LC}/${DOCKER_REPO}"
else
  echo "ERROR: invalid choice '$REGISTRY_CHOICE'. Enter 1 or 2."
  exit 1
fi

read -p "Enter the image tag [latest]: " IMAGE_TAG
IMAGE_TAG=$(echo "${IMAGE_TAG:-latest}" | tr -cs 'A-Za-z0-9_.-' '-' | sed 's/^-*//;s/-*$//')
IMAGE_TAG=${IMAGE_TAG:-latest}

FULL_IMAGE_NAME="${REGISTRY_URL}/${REPO_PATH}:${IMAGE_TAG}"
echo "Image to build: $FULL_IMAGE_NAME"

echo "[1/3] Building the image..."
docker build -f Dockerfile -t "$FULL_IMAGE_NAME" .
echo "Build finished."

echo "[2/3] Logging in to the registry..."
if [ "$REGISTRY_CHOICE" = "1" ]; then
  aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $REGISTRY_URL
  echo "Checking the ECR repository $ECR_REPO..."
  aws ecr describe-repositories --repository-names $ECR_REPO --region $AWS_REGION >/dev/null 2>&1 || aws ecr create-repository --repository-name $ECR_REPO --region $AWS_REGION
else
  echo "$DOCKER_PASSWORD" | docker login --username "$DOCKER_USERNAME" --password-stdin
fi

echo "[3/3] Pushing the image..."
docker push "$FULL_IMAGE_NAME"

echo "Done. Image pushed: $FULL_IMAGE_NAME"
echo "Use this image URI with scripts/deploy-image.sh"
