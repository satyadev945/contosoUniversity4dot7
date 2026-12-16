#!/bin/bash
# Despliega la imagen de mssqll-mono en un cluster de AWS EKS.
# Ejecutar desde la raiz del repositorio: ./scripts/deploy-image.sh
set -e
set -o pipefail

APP_NAME="mssqll-mono"
NAMESPACE="mssqll-mono"

echo "=== Despliegue de $APP_NAME en AWS EKS ==="

command -v aws >/dev/null 2>&1 || { echo "Error: AWS CLI no esta instalado"; exit 1; }
command -v kubectl >/dev/null 2>&1 || { echo "Error: kubectl no esta instalado"; exit 1; }

read -r -p "Region de AWS (por ejemplo us-east-1): " AWS_REGION
read -r -p "Nombre del cluster EKS: " CLUSTER_NAME
read -r -p "URI completa de la imagen (registro/repositorio:tag): " IMAGE_URI

if [ -z "$AWS_REGION" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "Error: la region, el cluster y la URI de la imagen son obligatorios"
  exit 1
fi

# Variables de entorno de la aplicacion (todas son credenciales y van a un Secret de Kubernetes)
read -r -s -p "Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip): " APPINSIGHTS_INSTRUMENTATIONKEY
echo
read -r -s -p "Enter value for DB_CONNECTION_STRING (or press Enter to skip): " DB_CONNECTION_STRING
echo

# El deployment.yaml se restaura al terminar para conservar los marcadores
WORK_DIR=$(mktemp -d)
cp kubernetes/deployment.yaml "$WORK_DIR/deployment.yaml.orig"
restore_manifest() {
  cp "$WORK_DIR/deployment.yaml.orig" kubernetes/deployment.yaml
  rm -rf "$WORK_DIR"
}
trap restore_manifest EXIT

echo "Configurando kubectl para el cluster $CLUSTER_NAME..."
if ! aws eks update-kubeconfig --region $AWS_REGION --name $CLUSTER_NAME; then
  echo "Error: no se pudo configurar kubectl. Revise la region, el nombre del cluster y los permisos de IAM"
  exit 1
fi

kubectl cluster-info || exit 1

echo "Aplicando el namespace..."
kubectl apply -f kubernetes/namespace.yaml || { echo "Error al aplicar namespace.yaml"; exit 1; }

echo "Creando el Secret $APP_NAME-secrets..."
kubectl create secret generic $APP_NAME-secrets -n $NAMESPACE \
  --from-literal=APPINSIGHTS_INSTRUMENTATIONKEY="$APPINSIGHTS_INSTRUMENTATIONKEY" \
  --from-literal=DB_CONNECTION_STRING="$DB_CONNECTION_STRING" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "Sustituyendo los marcadores del deployment..."
sed -i.bak 's|{{IMAGE_URI}}|'$IMAGE_URI'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{NAMESPACE}}|'$NAMESPACE'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

echo "Aplicando deployment, service e ingress..."
kubectl apply -f kubernetes/deployment.yaml || { echo "Error al aplicar deployment.yaml"; exit 1; }
kubectl apply -f kubernetes/service.yaml || { echo "Error al aplicar service.yaml"; exit 1; }
kubectl apply -f kubernetes/ingress.yaml || { echo "Error al aplicar ingress.yaml"; exit 1; }

echo "Esperando el despliegue (los nodos Windows pueden tardar varios minutos en descargar la imagen)..."
if ! kubectl rollout status deployment/$APP_NAME -n $NAMESPACE --timeout=900s; then
  echo "El despliegue fallo. Para revertir y diagnosticar"
  echo "  kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
  echo "  kubectl describe pods -n $NAMESPACE"
  echo "  kubectl logs deployment/$APP_NAME -n $NAMESPACE"
  exit 1
fi

kubectl get pods,svc,ingress -n $NAMESPACE

echo "Esperando la direccion del balanceador (puede tardar unos minutos)..."
INGRESS_HOST=""
for i in 1 2 3 4 5 6 7 8 9 10; do
  INGRESS_HOST=$(kubectl get ingress $APP_NAME-ingress -n $NAMESPACE -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
  [ -n "$INGRESS_HOST" ] && break
  sleep 15
done

if [ -n "$INGRESS_HOST" ]; then
  echo "URL de la aplicacion: http://$INGRESS_HOST (el host de la regla es $APP_NAME.example.com; use un registro DNS o la cabecera Host)"
else
  echo "El ingress aun no tiene direccion. Consulte con kubectl get ingress -n $NAMESPACE"
fi

echo "Despliegue terminado."
echo "Rollback si algo falla: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
