#!/bin/bash
# Deploy the pushed ContosoUniversity image to Azure AKS with kubectl.
# Run from the repository root:  ./scripts/deploy-image.sh
# Needs the Azure CLI (az) and kubectl, and an AKS cluster with a Windows node pool.
set -e
set -o pipefail

APP_NAME="contosouniversity"
NAMESPACE="contosouniversity"
SECRET_NAME="${APP_NAME}-secrets"

for tool in az kubectl; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "ERROR: $tool is not installed or not on PATH"
    exit 1
  fi
done

echo "=== Deploy $APP_NAME to Azure AKS ==="

read -r -p "Enter the Azure resource group: " RESOURCE_GROUP
read -r -p "Enter the AKS cluster name: " CLUSTER_NAME
read -r -p "Enter the image URI (registry/repository:tag, for example myacr.azurecr.io/$APP_NAME:latest): " IMAGE_URI

if [ -z "$RESOURCE_GROUP" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "ERROR: the resource group, the cluster name and the image URI are required"
  exit 1
fi

read -r -p "Enter value for DB_SERVER (or press Enter to skip): " DB_SERVER
read -r -p "Enter value for DB_NAME (or press Enter to skip): " DB_NAME
read -r -p "Enter value for DB_USER (or press Enter to skip): " DB_USER
read -r -s -p "Enter value for DB_PASSWORD (input is hidden, or press Enter to skip): " DB_PASSWORD
echo ""

# Keep the manifest template so the placeholders are back after the run
TEMPLATE_COPY=$(mktemp)
cp kubernetes/deployment.yaml "$TEMPLATE_COPY"
restore_template() {
  cp "$TEMPLATE_COPY" kubernetes/deployment.yaml
  rm -f "$TEMPLATE_COPY" kubernetes/deployment.yaml.bak
}
trap restore_template EXIT

echo "Configuring kubectl for the AKS cluster..."
if ! az aks get-credentials --resource-group $RESOURCE_GROUP --name $CLUSTER_NAME --overwrite-existing; then
  echo "ERROR: az aks get-credentials failed. Check az login, the subscription, the resource group and the cluster name."
  exit 1
fi

kubectl cluster-info || exit 1

if ! kubectl get nodes -l kubernetes.io/os=windows --no-headers 2>/dev/null | grep -q .; then
  echo "WARNING: the cluster has no Windows nodes. The pods stay Pending until a Windows node pool exists."
fi

echo "Applying the namespace..."
if ! kubectl apply -f kubernetes/namespace.yaml; then
  echo "ERROR: could not apply kubernetes/namespace.yaml"
  exit 1
fi

echo "Creating the Secret $SECRET_NAME..."
if ! kubectl create secret generic $SECRET_NAME -n $NAMESPACE --from-literal=DB_PASSWORD="$DB_PASSWORD" --dry-run=client -o yaml | kubectl apply -f -; then
  echo "ERROR: could not create the Secret $SECRET_NAME"
  exit 1
fi

echo "Filling in the placeholders in kubernetes/deployment.yaml..."
sed -i.bak 's|{{IMAGE_URI}}|'$IMAGE_URI'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{NAMESPACE}}|'$NAMESPACE'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{DB_SERVER}}|'"$DB_SERVER"'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{DB_NAME}}|'"$DB_NAME"'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{DB_USER}}|'"$DB_USER"'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

echo "Applying the deployment, the service and the ingress..."
for manifest in deployment service ingress; do
  if ! kubectl apply -f kubernetes/$manifest.yaml; then
    echo "ERROR: could not apply kubernetes/$manifest.yaml"
    echo "Rollback: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
    exit 1
  fi
done

echo "Waiting for the rollout (Windows images are large, the first pull can take several minutes)..."
if ! kubectl rollout status deployment/$APP_NAME -n $NAMESPACE --timeout=1200s; then
  echo "ERROR: the rollout did not finish."
  echo "Inspect:  kubectl describe pods -n $NAMESPACE   and   kubectl logs deployment/$APP_NAME -n $NAMESPACE"
  echo "Rollback: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
  echo "Remove:   kubectl delete namespace $NAMESPACE"
  exit 1
fi

kubectl get pods,svc,ingress -n $NAMESPACE

INGRESS_ADDRESS=$(kubectl get ingress ${APP_NAME}-ingress -n $NAMESPACE -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || true)
INGRESS_HOST=$(kubectl get ingress ${APP_NAME}-ingress -n $NAMESPACE -o jsonpath='{.spec.rules[0].host}' 2>/dev/null || true)
echo ""
echo "Deployment finished."
if [ -n "$INGRESS_ADDRESS" ]; then
  echo "Application gateway address: http://$INGRESS_ADDRESS (send the Host header $INGRESS_HOST, or point DNS for $INGRESS_HOST to $INGRESS_ADDRESS)"
else
  echo "The ingress has no address yet. Run: kubectl get ingress -n $NAMESPACE"
fi
echo "Application URL: http://$INGRESS_HOST"
echo "Rollback if needed: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
