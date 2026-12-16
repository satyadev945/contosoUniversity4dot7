#!/bin/bash
# Construye la imagen de mono-op-msql y la publica en AWS ECR o en Docker Hub.
# Ejecutar desde la raiz del repositorio: ./scripts/build-push.sh
# Nota: la imagen es de contenedores de Windows; hay que ejecutarlo con Docker en modo de contenedores de Windows.
set -e
set -o pipefail

PROJECT_NAME="mono-op-msql"
IMAGE_NAME=$(echo "$PROJECT_NAME" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//')

echo "=== Construccion y publicacion de la imagen $IMAGE_NAME ==="

if ! command -v docker >/dev/null 2>&1; then
  echo "Error: docker no esta instalado o no esta en el PATH"
  exit 1
fi

echo "Seleccione el registro de imagenes:"
echo "  1) AWS ECR"
echo "  2) Docker Hub"
read -r -p "Opcion (1 o 2): " REGISTRY_CHOICE

if [ "$REGISTRY_CHOICE" = "1" ]; then
  if ! command -v aws >/dev/null 2>&1; then
    echo "Error: AWS CLI no esta instalado o no esta en el PATH"
    exit 1
  fi
  read -r -p "Region de AWS (por ejemplo us-east-1): " AWS_REGION
  read -r -p "ID de la cuenta de AWS: " AWS_ACCOUNT_ID
  read -r -p "Nombre del repositorio ECR [$IMAGE_NAME]: " ECR_REPO
  ECR_REPO=${ECR_REPO:-$IMAGE_NAME}
  if [ -z "$AWS_REGION" ] || [ -z "$AWS_ACCOUNT_ID" ]; then
    echo "Error: la region y el ID de la cuenta son obligatorios"
    exit 1
  fi
  REGISTRY_URL="$AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"
  REPO_PATH="$ECR_REPO"
elif [ "$REGISTRY_CHOICE" = "2" ]; then
  read -r -p "Usuario de Docker Hub: " DOCKER_USERNAME
  read -r -s -p "Contrasena o token de Docker Hub: " DOCKER_PASSWORD
  echo
  if [ -z "$DOCKER_USERNAME" ] || [ -z "$DOCKER_PASSWORD" ]; then
    echo "Error: el usuario y la contrasena son obligatorios"
    exit 1
  fi
  DOCKER_USERNAME=$(echo "$DOCKER_USERNAME" | tr '[:upper:]' '[:lower:]')
  REGISTRY_URL="docker.io"
  REPO_PATH="$DOCKER_USERNAME/$IMAGE_NAME"
else
  echo "Error: opcion de registro no valida"
  exit 1
fi

read -r -p "IMAGE_TAG (vacio = latest): " IMAGE_TAG
IMAGE_TAG=$(echo "$IMAGE_TAG" | tr -cs 'A-Za-z0-9._-' '-' | sed 's/^[-.]*//;s/-*$//')
IMAGE_TAG=${IMAGE_TAG:-latest}

FULL_IMAGE_NAME="$REGISTRY_URL/$REPO_PATH:$IMAGE_TAG"
if [ "$REGISTRY_CHOICE" = "2" ]; then
  FULL_IMAGE_NAME="$REPO_PATH:$IMAGE_TAG"
fi

echo "Construyendo la imagen $FULL_IMAGE_NAME ..."
docker build -f Dockerfile -t "$FULL_IMAGE_NAME" .
echo "Imagen construida correctamente"

if [ "$REGISTRY_CHOICE" = "1" ]; then
  echo "Iniciando sesion en AWS ECR ($REGISTRY_URL) ..."
  aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$REGISTRY_URL"
  echo "Comprobando el repositorio ECR $ECR_REPO ..."
  aws ecr describe-repositories --repository-names "$ECR_REPO" --region "$AWS_REGION" >/dev/null 2>&1 || aws ecr create-repository --repository-name "$ECR_REPO" --region "$AWS_REGION"
else
  echo "Iniciando sesion en Docker Hub ..."
  echo "$DOCKER_PASSWORD" | docker login --username "$DOCKER_USERNAME" --password-stdin
fi

echo "Publicando $FULL_IMAGE_NAME ..."
docker push "$FULL_IMAGE_NAME"

echo "=== Imagen publicada correctamente ==="
echo "URI de la imagen: $FULL_IMAGE_NAME"
