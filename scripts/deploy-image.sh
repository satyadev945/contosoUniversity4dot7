#!/bin/bash
# Deploy the pushed image to Azure AKS with kubectl.
# Run from the repository root: ./scripts/deploy-image.sh
set -e
set -o pipefail

APP_NAME="check-dotnet-with-mssql-db"
NAMESPACE="check-dotnet-with-mssql-db"
BACKUP_DIR=$(mktemp -d)

# The manifest is filled in place; the original (with its placeholders) is restored on exit
cp kubernetes/deployment.yaml "$BACKUP_DIR/deployment.yaml"
restore_manifest() {
  cp "$BACKUP_DIR/deployment.yaml" kubernetes/deployment.yaml
  rm -f kubernetes/deployment.yaml.bak
  rm -rf "$BACKUP_DIR"
}
trap restore_manifest EXIT

echo "=== Deploying $APP_NAME to Azure AKS ==="

for TOOL in az kubectl; do
  if ! command -v "$TOOL" >/dev/null 2>&1; then
    echo "$TOOL is not installed. Install the Azure CLI and kubectl first."
    exit 1
  fi
done

read -r -p "Enter the Azure resource group: " RESOURCE_GROUP
read -r -p "Enter the AKS cluster name: " CLUSTER_NAME
read -r -p "Enter the image URI (registry/repository:tag, for example myacr.azurecr.io/$APP_NAME:latest): " IMAGE_URI
if [ -z "$RESOURCE_GROUP" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "Resource group, cluster name and image URI are required"
  exit 1
fi

read -r -p "Enter value for DB_SERVER (or press Enter to skip): " DB_SERVER
read -r -p "Enter value for DB_NAME (or press Enter to skip): " DB_NAME
read -r -p "Enter value for DB_USER (or press Enter to skip): " DB_USER
read -r -s -p "Enter value for DB_PASSWORD (input hidden, press Enter to skip): " DB_PASSWORD
echo ""

echo "Step 1/7: Configuring kubectl for the AKS cluster..."
if ! az aks get-credentials --resource-group "$RESOURCE_GROUP" --name "$CLUSTER_NAME" --overwrite-existing; then
  echo "az aks get-credentials failed. Check the resource group, cluster name and az login."
  exit 1
fi
kubectl cluster-info || exit 1

echo "Step 2/7: Checking for a Windows node pool..."
if ! kubectl get nodes -l kubernetes.io/os=windows --no-headers 2>/dev/null | grep -q .; then
  echo "WARNING: no Windows nodes found. Pods will stay Pending until a Windows node pool exists."
fi

echo "Step 3/7: Creating the namespace..."
if ! kubectl apply -f kubernetes/namespace.yaml; then
  echo "Applying namespace.yaml failed"
  exit 1
fi

echo "Step 4/7: Creating the Secret ${APP_NAME}-secrets..."
if ! kubectl create secret generic "${APP_NAME}-secrets" -n "$NAMESPACE" \
  --from-literal=DB_PASSWORD="$DB_PASSWORD" \
  --dry-run=client -o yaml | kubectl apply -f -; then
  echo "Creating the Secret failed"
  exit 1
fi

echo "Step 5/7: Filling in the placeholders..."
sed -i.bak 's|{{IMAGE_URI}}|'$IMAGE_URI'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{NAMESPACE}}|'$NAMESPACE'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{DB_SERVER}}|'$DB_SERVER'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{DB_NAME}}|'$DB_NAME'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak
sed -i.bak 's|{{DB_USER}}|'$DB_USER'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

echo "Step 6/7: Applying the manifests..."
for MANIFEST in deployment service ingress; do
  if ! kubectl apply -f "kubernetes/${MANIFEST}.yaml"; then
    echo "Applying ${MANIFEST}.yaml failed"
    echo "Rollback: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
    exit 1
  fi
done

echo "Step 7/7: Waiting for the rollout (Windows images are large, this can take several minutes)..."
if ! kubectl rollout status deployment/"$APP_NAME" -n "$NAMESPACE" --timeout=900s; then
  echo "The rollout failed or timed out."
  echo "Inspect with: kubectl describe pods -n $NAMESPACE and kubectl logs -n $NAMESPACE deployment/$APP_NAME"
  echo "Roll back with: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
  exit 1
fi

kubectl get pods,svc,ingress -n "$NAMESPACE"

INGRESS_ADDRESS=$(kubectl get ingress "${APP_NAME}-ingress" -n "$NAMESPACE" -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || true)
if [ -n "$INGRESS_ADDRESS" ]; then
  echo "Application URL: http://$INGRESS_ADDRESS/ (host header ${APP_NAME}.example.com)"
else
  echo "The ingress has no address yet. Check again with: kubectl get ingress -n $NAMESPACE"
fi
echo "Host name in ingress.yaml: http://${APP_NAME}.example.com/"
echo "Rollback if needed: kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
