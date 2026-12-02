#!/bin/bash
# Builds the Windows container image of Retest-Msql-M-Mono-Cs -2 and pushes it to AWS ECR or Docker Hub.
# Run from the repository root. Docker must run in Windows containers mode (Windows host).
set -e
set -o pipefail

PROJECT_NAME="Retest-Msql-M-Mono-Cs -2"
IMAGE_NAME=$(echo "$PROJECT_NAME" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//')

command -v docker >/dev/null 2>&1 || { echo "ERROR: docker is not installed"; exit 1; }

echo "Select the registry"
echo "1. AWS ECR (the target platform's registry)"
echo "2. Docker Hub"
read -r -p "Enter 1 or 2: " REGISTRY_CHOICE

if [ "$REGISTRY_CHOICE" = "1" ]; then
  command -v aws >/dev/null 2>&1 || { echo "ERROR: the AWS CLI is not installed"; exit 1; }
  read -r -p "Enter the AWS region (for example us-east-1): " AWS_REGION
  read -r -p "Enter the AWS account ID: " AWS_ACCOUNT_ID
  read -r -p "Enter the ECR repository name (press Enter for $IMAGE_NAME): " ECR_REPO
  ECR_REPO=${ECR_REPO:-$IMAGE_NAME}
  REGISTRY_URL="$AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"
  REPO_PATH="$REGISTRY_URL/$ECR_REPO"
elif [ "$REGISTRY_CHOICE" = "2" ]; then
  read -r -p "Enter the Docker Hub username: " DOCKER_USERNAME
  read -r -s -p "Enter the Docker Hub password or access token: " DOCKER_PASSWORD
  echo
  read -r -p "Enter the repository name (press Enter for $IMAGE_NAME): " DOCKER_REPO
  DOCKER_REPO=${DOCKER_REPO:-$IMAGE_NAME}
  REPO_PATH="$DOCKER_USERNAME/$DOCKER_REPO"
else
  echo "ERROR: choose 1 or 2"
  exit 1
fi

read -r -p "Enter IMAGE_TAG (press Enter for latest): " IMAGE_TAG
IMAGE_TAG=$(echo "$IMAGE_TAG" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9._-' '-' | sed 's/^-*//;s/-*$//')
IMAGE_TAG=${IMAGE_TAG:-latest}

REPO_PATH=$(echo "$REPO_PATH" | tr '[:upper:]' '[:lower:]')
FULL_IMAGE_NAME="$REPO_PATH:$IMAGE_TAG"

echo "Step 1 of 3: building $FULL_IMAGE_NAME"
docker build -f Dockerfile -t "$FULL_IMAGE_NAME" .

echo "Step 2 of 3: logging in to the registry"
if [ "$REGISTRY_CHOICE" = "1" ]; then
  aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$REGISTRY_URL"
  echo "Checking the ECR repository"
  aws ecr describe-repositories --repository-names "$ECR_REPO" --region "$AWS_REGION" >/dev/null 2>&1 || aws ecr create-repository --repository-name "$ECR_REPO" --region "$AWS_REGION"
else
  echo "$DOCKER_PASSWORD" | docker login --username "$DOCKER_USERNAME" --password-stdin
fi

echo "Step 3 of 3: pushing $FULL_IMAGE_NAME"
docker push "$FULL_IMAGE_NAME"

echo "Done. Image pushed: $FULL_IMAGE_NAME"
echo "Use this image URI with scripts/deploy-image.sh"
