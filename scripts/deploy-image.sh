#!/bin/bash
# Despliega la imagen de mono-op-msql en AWS EKS con kubectl.
# Ejecutar desde la raiz del repositorio: ./scripts/deploy-image.sh
# Requisitos: AWS CLI, kubectl y un cluster EKS con un grupo de nodos Windows.
set -e
set -o pipefail

APP_NAME="mono-op-msql"
NAMESPACE="mono-op-msql"
DEPLOYMENT_FILE="kubernetes/deployment.yaml"

echo "=== Despliegue de $APP_NAME en AWS EKS ==="

for tool in aws kubectl; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "Error: $tool no esta instalado o no esta en el PATH"
    exit 1
  fi
done

read -r -p "Region de AWS (por ejemplo us-east-1): " AWS_REGION
read -r -p "Nombre del cluster EKS: " CLUSTER_NAME
read -r -p "URI completa de la imagen (registro/repositorio:tag): " IMAGE_URI

if [ -z "$AWS_REGION" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "Error: la region, el cluster y la URI de la imagen son obligatorios"
  exit 1
fi

read -r -p "Enter value for APPINSIGHTS_INSTRUMENTATIONKEY (or press Enter to skip): " APPINSIGHTS_INSTRUMENTATIONKEY
read -r -s -p "Enter value for SCHOOLCONTEXT_CONNECTION_STRING (cadena de conexion de SQL Server, no se muestra): " SCHOOLCONTEXT_CONNECTION_STRING
echo
if [ -z "$SCHOOLCONTEXT_CONNECTION_STRING" ]; then
  echo "Error: la cadena de conexion de SQL Server es obligatoria"
  exit 1
fi

# Copia de la plantilla para restaurarla al terminar (los marcadores se sustituyen en el archivo)
TEMPLATE_COPY=$(mktemp)
cp "$DEPLOYMENT_FILE" "$TEMPLATE_COPY"
restore_template() {
  cp "$TEMPLATE_COPY" "$DEPLOYMENT_FILE"
  rm -f "$TEMPLATE_COPY" "$DEPLOYMENT_FILE.bak"
}
trap restore_template EXIT

echo "Configurando kubectl para el cluster $CLUSTER_NAME ..."
if ! aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"; then
  echo "Error: no se pudo configurar kubectl con aws eks update-kubeconfig"
  exit 1
fi

kubectl cluster-info || exit 1

if [ -z "$(kubectl get nodes -l kubernetes.io/os=windows -o name 2>/dev/null)" ]; then
  echo "Aviso: el cluster no tiene nodos Windows; los pods quedaran en Pending hasta que exista un grupo de nodos Windows"
fi

echo "Aplicando kubernetes/namespace.yaml ..."
kubectl apply -f kubernetes/namespace.yaml || { echo "Error al aplicar namespace.yaml"; exit 1; }

echo "Creando el Secret $APP_NAME-secrets ..."
kubectl create secret generic "$APP_NAME-secrets" -n "$NAMESPACE" \
  --from-literal=schoolcontext-connection-string="$SCHOOLCONTEXT_CONNECTION_STRING" \
  --dry-run=client -o yaml | kubectl apply -f - || { echo "Error al crear el Secret"; exit 1; }

echo "Sustituyendo marcadores en $DEPLOYMENT_FILE ..."
sed -i.bak 's|{{IMAGE_URI}}|'$IMAGE_URI'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{NAMESPACE}}|'$NAMESPACE'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{APPINSIGHTS_INSTRUMENTATIONKEY}}|'$APPINSIGHTS_INSTRUMENTATIONKEY'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

echo "Aplicando deployment, service e ingress ..."
kubectl apply -f kubernetes/deployment.yaml || { echo "Error al aplicar deployment.yaml"; exit 1; }
kubectl apply -f kubernetes/service.yaml || { echo "Error al aplicar service.yaml"; exit 1; }
kubectl apply -f kubernetes/ingress.yaml || { echo "Error al aplicar ingress.yaml"; exit 1; }

echo "Esperando a que termine el despliegue (los contenedores de Windows tardan en arrancar) ..."
if ! kubectl rollout status deployment/$APP_NAME -n $NAMESPACE --timeout=900s; then
  echo "Error: el despliegue no termino correctamente."
  echo "Para volver a la version anterior ejecute"
  echo "  kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
  echo "Para investigar ejecute"
  echo "  kubectl describe pods -n $NAMESPACE"
  echo "  kubectl logs -n $NAMESPACE deployment/$APP_NAME"
  exit 1
fi

kubectl get pods,svc,ingress -n "$NAMESPACE"

echo "Esperando la direccion del balanceador (ALB) ..."
ALB_HOST=""
for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
  ALB_HOST=$(kubectl get ingress "$APP_NAME-ingress" -n "$NAMESPACE" -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
  if [ -n "$ALB_HOST" ]; then
    break
  fi
  sleep 10
done

if [ -n "$ALB_HOST" ]; then
  echo "URL de la aplicacion: http://$ALB_HOST (host configurado en el ingress: $APP_NAME.example.com)"
else
  echo "El ALB aun no tiene direccion; compruebe con kubectl get ingress -n $NAMESPACE"
fi

echo "=== Despliegue completado ==="
echo "Rollback si algo falla: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
