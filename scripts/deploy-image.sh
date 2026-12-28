#!/bin/bash
# Deploy the pushed image to AWS EKS with kubectl.
# Run from the repository root: ./scripts/deploy-image.sh
set -e
set -o pipefail

APP_NAME="retest-dotnet-with-mssql-db"
NAMESPACE="retest-dotnet-with-mssql-db"
SECRET_NAME="retest-dotnet-with-mssql-db-secrets"
DEPLOYMENT_FILE="kubernetes/deployment.yaml"

echo "=== Deploy $APP_NAME to AWS EKS ==="

for tool in aws kubectl; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "Error: $tool is not installed or not on the PATH."
    exit 1
  fi
done

for f in kubernetes/namespace.yaml kubernetes/deployment.yaml kubernetes/service.yaml kubernetes/ingress.yaml; do
  if [ ! -f "$f" ]; then
    echo "Error: $f not found. Run this script from the repository root."
    exit 1
  fi
done

read -r -p "Enter the AWS region (for example us-east-1): " AWS_REGION
read -r -p "Enter the EKS cluster name: " CLUSTER_NAME
read -r -p "Enter the full image URI with registry and tag: " IMAGE_URI
if [ -z "$AWS_REGION" ] || [ -z "$CLUSTER_NAME" ] || [ -z "$IMAGE_URI" ]; then
  echo "Error: the AWS region, the cluster name and the image URI are required."
  exit 1
fi

read -r -p "Enter value for DB_SERVER (or press Enter to skip): " DB_SERVER
read -r -p "Enter value for DB_NAME (or press Enter to skip): " DB_NAME
read -r -p "Enter value for DB_USER (or press Enter to skip): " DB_USER
read -r -s -p "Enter value for DB_PASSWORD (input is hidden, or press Enter to skip): " DB_PASSWORD
echo

# The manifest is changed in place by sed, so keep the template and put it back when the script ends.
TEMPLATE_COPY=$(mktemp)
cp "$DEPLOYMENT_FILE" "$TEMPLATE_COPY"
restore_template() {
  cp "$TEMPLATE_COPY" "$DEPLOYMENT_FILE"
  rm -f "$TEMPLATE_COPY" "$DEPLOYMENT_FILE.bak"
}
trap restore_template EXIT

echo "Step 1: configuring kubectl for the cluster $CLUSTER_NAME..."
if ! aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"; then
  echo "Error: could not configure kubectl. Check the AWS credentials, the region and the cluster name."
  exit 1
fi
kubectl cluster-info || exit 1

echo "Step 2: creating the namespace..."
if ! kubectl apply -f kubernetes/namespace.yaml; then
  echo "Error: could not apply kubernetes/namespace.yaml."
  exit 1
fi

echo "Step 3: creating the Secret $SECRET_NAME..."
if ! kubectl create secret generic "$SECRET_NAME" -n "$NAMESPACE" \
  --from-literal=DB_USER="$DB_USER" \
  --from-literal=DB_PASSWORD="$DB_PASSWORD" \
  --dry-run=client -o yaml | kubectl apply -f -; then
  echo "Error: could not create the Secret."
  exit 1
fi

echo "Step 4: filling in the placeholders of $DEPLOYMENT_FILE..."
sed -i.bak 's|{{IMAGE_URI}}|'"$IMAGE_URI"'|g' kubernetes/deployment.yaml
sed -i.bak 's|{{NAMESPACE}}|'"$NAMESPACE"'|g' kubernetes/deployment.yaml
sed -i.bak 's|{{DB_SERVER}}|'"$DB_SERVER"'|g' kubernetes/deployment.yaml
sed -i.bak 's|{{DB_NAME}}|'"$DB_NAME"'|g' kubernetes/deployment.yaml
rm -f kubernetes/deployment.yaml.bak

echo "Step 5: applying the manifests..."
for f in deployment service ingress; do
  if ! kubectl apply -f "kubernetes/$f.yaml"; then
    echo "Error: could not apply kubernetes/$f.yaml."
    echo "Rollback: kubectl delete -f kubernetes/$f.yaml  (or kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE)"
    exit 1
  fi
done

echo "Step 6: waiting for the rollout (Windows pods can take several minutes to start)..."
if ! kubectl rollout status deployment/$APP_NAME -n $NAMESPACE --timeout=900s; then
  echo "Error: the rollout did not finish."
  echo "Rollback instructions:"
  echo "  kubectl rollout undo deployment/$APP_NAME -n $NAMESPACE"
  echo "  kubectl describe pods -n $NAMESPACE"
  echo "  kubectl logs deployment/$APP_NAME -n $NAMESPACE"
  echo "  To remove everything: kubectl delete namespace $NAMESPACE"
  exit 1
fi

echo "Step 7: the deployed resources"
kubectl get pods,svc,ingress -n "$NAMESPACE"

ALB_HOST=$(kubectl get ingress "$APP_NAME-ingress" -n "$NAMESPACE" -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)
if [ -n "$ALB_HOST" ]; then
  echo "Application URL: http://$ALB_HOST"
else
  echo "The load balancer address is not ready yet. Run: kubectl get ingress -n $NAMESPACE"
fi
echo "The ingress host rule is $APP_NAME.example.com: point your DNS name at the load balancer address."
echo "=== Done ==="
