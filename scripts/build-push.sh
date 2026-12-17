#!/bin/bash
# Construye y sube la imagen de mssql-mono-cs a AWS ECR o a Docker Hub.
# Ejecutar desde la raiz del repositorio: ./scripts/build-push.sh
# Requiere Docker (en modo contenedores Windows) y, para ECR, la AWS CLI.
set -e
set -o pipefail

PROJECT_NAME="mssql-mono-cs"
IMAGE_NAME=$(echo "$PROJECT_NAME" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//')

echo "=== Construccion y publicacion de la imagen $IMAGE_NAME ==="
echo "Seleccione el registro de destino:"
echo "  1. AWS ECR"
echo "  2. Docker Hub"
read -r -p "Opcion (1 o 2): " REGISTRY_CHOICE

if [ "$REGISTRY_CHOICE" = "1" ]; then
  read -r -p "Region de AWS (por ejemplo us-east-1): " AWS_REGION
  read -r -p "ID de la cuenta de AWS (12 digitos): " AWS_ACCOUNT_ID
  if [ -z "$AWS_REGION" ] || [ -z "$AWS_ACCOUNT_ID" ]; then
    echo "La region y el ID de cuenta son obligatorios."
    exit 1
  fi
  REGISTRY_URL="$AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"
  ECR_REPO="$IMAGE_NAME"
  REGISTRY_PATH="$REGISTRY_URL/$ECR_REPO"
elif [ "$REGISTRY_CHOICE" = "2" ]; then
  read -r -p "Usuario de Docker Hub: " DOCKER_USERNAME
  read -r -s -p "Contrasena o token de Docker Hub: " DOCKER_PASSWORD
  echo ""
  if [ -z "$DOCKER_USERNAME" ] || [ -z "$DOCKER_PASSWORD" ]; then
    echo "El usuario y la contrasena son obligatorios."
    exit 1
  fi
  DOCKER_USERNAME=$(echo "$DOCKER_USERNAME" | tr '[:upper:]' '[:lower:]')
  REGISTRY_PATH="$DOCKER_USERNAME/$IMAGE_NAME"
else
  echo "Opcion no valida: $REGISTRY_CHOICE"
  exit 1
fi

read -r -p "IMAGE_TAG (Enter para latest): " IMAGE_TAG
IMAGE_TAG=$(echo "$IMAGE_TAG" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9._-' '-' | sed 's/^-*//;s/-*$//')
if [ -z "$IMAGE_TAG" ]; then
  IMAGE_TAG="latest"
fi

FULL_IMAGE_NAME="$REGISTRY_PATH:$IMAGE_TAG"
echo "Imagen a construir: $FULL_IMAGE_NAME"

echo "[1/3] Construyendo la imagen..."
docker build -f Dockerfile -t "$FULL_IMAGE_NAME" .
echo "Construccion completada."

echo "[2/3] Iniciando sesion en el registro..."
if [ "$REGISTRY_CHOICE" = "1" ]; then
  aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $REGISTRY_URL
  echo "Comprobando el repositorio ECR $ECR_REPO..."
  aws ecr describe-repositories --repository-names $ECR_REPO --region $AWS_REGION >/dev/null 2>&1 || aws ecr create-repository --repository-name $ECR_REPO --region $AWS_REGION
else
  echo "$DOCKER_PASSWORD" | docker login --username "$DOCKER_USERNAME" --password-stdin
fi

echo "[3/3] Subiendo la imagen..."
docker push "$FULL_IMAGE_NAME"

echo "Imagen publicada: $FULL_IMAGE_NAME"
echo "Use este URI completo en scripts/deploy-image.sh."
