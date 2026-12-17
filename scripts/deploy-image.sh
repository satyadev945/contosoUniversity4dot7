#!/bin/bash
# Despliega la imagen de mssql-mono-cs en AWS EKS con kubectl.
# Ejecutar desde la raiz del repositorio: ./scripts/deploy-image.sh
# Requiere AWS CLI y kubectl. La aplicacion es un contenedor Windows: el cluster necesita nodos Windows.
set -e
set -o pipefail

APP_NAME="mssql-mono-cs"
NAMESPACE="mssql-mono-cs"
DEPLOYMENT_FILE="kubernetes/deployment.yaml"
BACKUP_DIR=$(mktemp -d)

# Variables de entorno que la aplicacion necesita (cada una es un marcador "{{VARIABLE}}" en deployment.yaml).
# La aplicacion no lee variables de entorno, por eso la lista esta vacia.
ENV_VARS=()
# Credenciales (cada una se guarda en el Secret mssql-mono-cs-secrets). La aplicacion no tiene credenciales por variable.
SECRET_VARS=()

restore_manifest() {
  if [ -f "$BACKUP_DIR/deployment.yaml" ]; then
    cp "$BACKUP_DIR/deployment.yaml" "$DEPLOYMENT_FILE"
  fi
  rm -f "$DEPLOYMENT_FILE.bak"
  rm -rf "$BACKUP_DIR"
}
trap restore_manifest EXIT

rollback_help() {
  echo ""
  echo "El despliegue fallo. Para volver a la version anterior ejecute"
  echo "  kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
  echo "  kubectl rollout status deployment/$APP_NAME -n $NAMESPACE"
  echo "Para diagnosticar"
  echo "  kubectl describe pods -n $NAMESPACE"
  echo "  kubectl logs -n $NAMESPACE deployment/$APP_NAME"
}

echo "=== Despliegue de $APP_NAME en AWS EKS ==="

for tool in aws kubectl; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "Falta la herramienta requerida $tool. Instalela y vuelva a intentarlo."
    exit 1
  fi
done

read -r -p "Region de AWS (por ejemplo us-east-1): " AWS_REGION
read -r -p "Nombre del cluster EKS: " CLUSTER_NAME
read -r -p "URI completo de la imagen (registro/repositorio:etiqueta): " IMAGE_URI

if [ -z "$AWS_REGION" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "La region, el cluster y el URI de la imagen son obligatorios."
  exit 1
fi

# Valores de las variables de entorno
for VAR in "${ENV_VARS[@]}"; do
  read -r -p "Enter value for $VAR (or press Enter to skip): " VALUE
  eval "VALUE_$VAR=\$VALUE"
done

# Valores de las credenciales, sin eco
for VAR in "${SECRET_VARS[@]}"; do
  read -r -s -p "Enter value for $VAR (or press Enter to skip): " VALUE
  echo ""
  eval "SECRET_$VAR=\$VALUE"
done

echo "[1/6] Configurando kubectl para el cluster $CLUSTER_NAME..."
if ! aws eks update-kubeconfig --region $AWS_REGION --name $CLUSTER_NAME; then
  echo "No se pudo configurar kubectl con aws eks update-kubeconfig."
  rollback_help
  exit 1
fi
kubectl cluster-info || exit 1

echo "[2/6] Creando el namespace..."
if ! kubectl apply -f kubernetes/namespace.yaml; then
  echo "Fallo al aplicar kubernetes/namespace.yaml."
  rollback_help
  exit 1
fi

echo "[3/6] Secret $APP_NAME-secrets..."
if [ ${#SECRET_VARS[@]} -gt 0 ]; then
  SECRET_ARGS=()
  for VAR in "${SECRET_VARS[@]}"; do
    eval "SECRET_VALUE=\$SECRET_$VAR"
    if [ -n "$SECRET_VALUE" ]; then
      SECRET_ARGS+=("--from-literal=$VAR=$SECRET_VALUE")
    fi
  done
  if [ ${#SECRET_ARGS[@]} -gt 0 ]; then
    kubectl create secret generic $APP_NAME-secrets -n $NAMESPACE "${SECRET_ARGS[@]}" --dry-run=client -o yaml | kubectl apply -f -
  fi
else
  echo "La aplicacion no define credenciales: no se crea ningun Secret."
fi

echo "[4/6] Sustituyendo los marcadores en $DEPLOYMENT_FILE..."
cp "$DEPLOYMENT_FILE" "$BACKUP_DIR/deployment.yaml"
sed -i.bak 's|{{IMAGE_URI}}|'$IMAGE_URI'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{NAMESPACE}}|'$NAMESPACE'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
for VAR in "${ENV_VARS[@]}"; do
  eval "VALUE=\$VALUE_$VAR"
  sed -i.bak 's|{{'$VAR'}}|'$VALUE'|g' kubernetes/deployment.yaml
  rm -f kubernetes/deployment.yaml.bak
done

echo "[5/6] Aplicando los manifiestos..."
for MANIFEST in deployment service ingress; do
  if ! kubectl apply -f kubernetes/$MANIFEST.yaml; then
    echo "Fallo al aplicar kubernetes/$MANIFEST.yaml."
    rollback_help
    exit 1
  fi
done

echo "[6/6] Esperando el despliegue (los contenedores Windows tardan en arrancar)..."
if ! kubectl rollout status deployment/$APP_NAME -n $NAMESPACE --timeout=600s; then
  echo "El despliegue no termino correctamente."
  rollback_help
  exit 1
fi

kubectl get pods,svc,ingress -n $NAMESPACE

INGRESS_HOST=$(kubectl get ingress $APP_NAME-ingress -n $NAMESPACE -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
if [ -n "$INGRESS_HOST" ]; then
  echo "URL de la aplicacion: http://$INGRESS_HOST (host de la regla $APP_NAME.example.com)"
else
  echo "El ALB aun no tiene direccion. Consulte despues con kubectl get ingress -n $NAMESPACE"
fi
echo "Despliegue completado."
