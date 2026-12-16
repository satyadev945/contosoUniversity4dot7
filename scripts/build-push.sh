#!/bin/bash
# Construye la imagen de mssqll-mono y la sube a AWS ECR o a Docker Hub.
# Ejecutar desde la raiz del repositorio: ./scripts/build-push.sh
set -e
set -o pipefail

PROJECT_NAME="mssqll-mono"
IMAGE_NAME=$(echo "$PROJECT_NAME" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//')

echo "=== Construccion y publicacion de la imagen $IMAGE_NAME ==="

command -v docker >/dev/null 2>&1 || { echo "Error: docker no esta instalado"; exit 1; }

echo "Seleccione el registro:"
echo "  1. AWS ECR"
echo "  2. Docker Hub"
read -r -p "Opcion (1 o 2): " REGISTRY_CHOICE

case "$REGISTRY_CHOICE" in
  1)
    command -v aws >/dev/null 2>&1 || { echo "Error: AWS CLI no esta instalado"; exit 1; }
    read -r -p "Region de AWS (por ejemplo us-east-1): " AWS_REGION
    read -r -p "ID de la cuenta de AWS: " AWS_ACCOUNT_ID
    read -r -p "Nombre del repositorio ECR [$IMAGE_NAME]: " ECR_REPO
    ECR_REPO=${ECR_REPO:-$IMAGE_NAME}
    ECR_REPO=$(echo "$ECR_REPO" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//')
    REGISTRY_URL="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
    REPO_PATH="$ECR_REPO"
    ;;
  2)
    read -r -p "Usuario de Docker Hub: " DOCKER_USERNAME
    read -r -s -p "Contrasena o token de Docker Hub: " DOCKER_PASSWORD
    echo
    DOCKER_USERNAME=$(echo "$DOCKER_USERNAME" | tr '[:upper:]' '[:lower:]')
    REGISTRY_URL="docker.io"
    REPO_PATH="${DOCKER_USERNAME}/${IMAGE_NAME}"
    ;;
  *)
    echo "Opcion no valida: $REGISTRY_CHOICE"
    exit 1
    ;;
esac

read -r -p "IMAGE_TAG (vacio = latest): " IMAGE_TAG
IMAGE_TAG=$(echo "$IMAGE_TAG" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9._-' '-' | sed 's/^-*//;s/-*$//')
IMAGE_TAG=${IMAGE_TAG:-latest}

FULL_IMAGE_NAME="${REGISTRY_URL}/${REPO_PATH}:${IMAGE_TAG}"
echo "Imagen a construir: $FULL_IMAGE_NAME"

echo "Construyendo la imagen (se necesita Docker en modo de contenedores Windows)..."
docker build -f Dockerfile -t "$FULL_IMAGE_NAME" .
echo "Construccion terminada."

if [ "$REGISTRY_CHOICE" = "1" ]; then
  echo "Iniciando sesion en AWS ECR..."
  aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $REGISTRY_URL
  echo "Comprobando el repositorio ECR..."
  aws ecr describe-repositories --repository-names $ECR_REPO --region $AWS_REGION >/dev/null 2>&1 || aws ecr create-repository --repository-name $ECR_REPO --region $AWS_REGION
else
  echo "Iniciando sesion en Docker Hub..."
  echo "$DOCKER_PASSWORD" | docker login --username "$DOCKER_USERNAME" --password-stdin
fi

echo "Subiendo la imagen $FULL_IMAGE_NAME ..."
docker push "$FULL_IMAGE_NAME"

echo "Imagen publicada: $FULL_IMAGE_NAME"
echo "Use esta URI en scripts/deploy-image.sh"
