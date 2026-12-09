#!/bin/bash
set -e
set -o pipefail

# Build and push script for ContosoUniversity
# Builds a Windows container image and pushes it to AWS ECR

# Project name (lowercase, alphanumeric and hyphens only)
PROJECT_NAME="ContosoUniversity"
IMAGE_NAME=$(echo "$PROJECT_NAME" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//')

echo "=== ContosoUniversity Build and Push ==="
echo "Image name: $IMAGE_NAME"

# Prompt for AWS region
read -p "Enter AWS region (e.g., us-east-1): " AWS_REGION
if [ -z "$AWS_REGION" ]; then
    echo "Error: AWS region is required"
    exit 1
fi

# Prompt for ECR repository name
read -p "Enter ECR repository name (default: $IMAGE_NAME): " ECR_REPO
if [ -z "$ECR_REPO" ]; then
    ECR_REPO="$IMAGE_NAME"
fi

# Prompt for image tag
read -p "Enter image tag (default: latest): " IMAGE_TAG
if [ -z "$IMAGE_TAG" ]; then
    IMAGE_TAG="latest"
fi

# AWS account ID
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text --region "$AWS_REGION")
REGISTRY_URL="$AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"
FULL_IMAGE_NAME="$REGISTRY_URL/$ECR_REPO:$IMAGE_TAG"

echo "Registry: $REGISTRY_URL"
echo "Repository: $ECR_REPO"
echo "Full image name: $FULL_IMAGE_NAME"

# Login to ECR
echo "=== Logging in to Amazon ECR ==="
aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$REGISTRY_URL"

# Create ECR repository if it doesn't exist
echo "=== Checking ECR repository ==="
aws ecr describe-repositories --repository-names "$ECR_REPO" --region "$AWS_REGION" >/dev/null 2>&1 || \
    aws ecr create-repository --repository-name "$ECR_REPO" --region "$AWS_REGION"

# Build the Docker image
echo "=== Building Docker image ==="
docker build -f Dockerfile -t "$FULL_IMAGE_NAME" .

# Push the Docker image
echo "=== Pushing Docker image ==="
docker push "$FULL_IMAGE_NAME"

echo "=== Build and push complete ==="
echo "Image: $FULL_IMAGE_NAME"
