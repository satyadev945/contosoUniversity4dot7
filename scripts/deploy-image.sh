#!/bin/bash
# =============================================================================
# deploy-image.sh – Deploy ContosoUniversity to Azure AKS
# =============================================================================
set -e
set -o pipefail

APP_NAME="contosouniversity"
NAMESPACE="contosouniversity"
KUBERNETES_DIR="kubernetes"

echo "=============================================="
echo "  ContosoUniversity – AKS Deployment Script"
echo "=============================================="
echo ""

# ── Prompt for Azure details ──────────────────────────────────────────────────
read -rp "Enter Azure Resource Group name: " RESOURCE_GROUP
if [ -z "$RESOURCE_GROUP" ]; then
  echo "ERROR: Resource group cannot be empty."
  exit 1
fi

read -rp "Enter AKS Cluster name: " CLUSTER_NAME
if [ -z "$CLUSTER_NAME" ]; then
  echo "ERROR: AKS cluster name cannot be empty."
  exit 1
fi

# ── Prompt for Docker image URI ───────────────────────────────────────────────
read -rp "Enter full Docker image URI (e.g. myregistry.azurecr.io/contosouniversity:latest): " IMAGE_URI
if [ -z "$IMAGE_URI" ]; then
  echo "ERROR: Docker image URI cannot be empty."
  exit 1
fi

# ── Prompt for application environment variables ──────────────────────────────
echo ""
echo "--- Application Configuration ---"
echo "Press Enter to skip any optional value."
echo ""

read -rp "Enter SQL Server connection string for SchoolContext (ConnectionStrings__SchoolContext): " DB_CONNECTION_STRING
if [ -z "$DB_CONNECTION_STRING" ]; then
  DB_CONNECTION_STRING="Server=<your-sql-server>;Database=ContosoUniversity;User Id=<user>;Password=<password>;TrustServerCertificate=True;"
  echo "  Using placeholder connection string. Update kubernetes/deployment.yaml before applying."
fi

echo ""
echo "=============================================="
echo "  Configuring kubectl for AKS cluster..."
echo "=============================================="
az aks get-credentials --resource-group "$RESOURCE_GROUP" --name "$CLUSTER_NAME" --overwrite-existing
if [ $? -ne 0 ]; then
  echo "ERROR: Failed to get AKS credentials."
  exit 1
fi

echo ""
echo "Verifying cluster connectivity..."
kubectl cluster-info || { echo "ERROR: Cannot connect to AKS cluster."; exit 1; }

# ── Update Kubernetes manifests with actual values ────────────────────────────
echo ""
echo "Updating Kubernetes manifests with deployment values..."

# Use pipe delimiter to avoid issues with slashes in image URIs and connection strings
sed -i "s|{{IMAGE_URI}}|${IMAGE_URI}|g" "${KUBERNETES_DIR}/deployment.yaml"
sed -i "s|{{DB_CONNECTION_STRING}}|${DB_CONNECTION_STRING}|g" "${KUBERNETES_DIR}/deployment.yaml"

echo "  Manifests updated successfully."

# ── Apply Kubernetes manifests ────────────────────────────────────────────────
echo ""
echo "Applying Kubernetes manifests..."

echo "  [1/4] Applying namespace..."
kubectl apply -f "${KUBERNETES_DIR}/namespace.yaml"

echo "  [2/4] Applying deployment..."
kubectl apply -f "${KUBERNETES_DIR}/deployment.yaml"

echo "  [3/4] Applying service..."
kubectl apply -f "${KUBERNETES_DIR}/service.yaml"

echo "  [4/4] Applying ingress..."
kubectl apply -f "${KUBERNETES_DIR}/ingress.yaml"

# ── Wait for rollout ──────────────────────────────────────────────────────────
echo ""
echo "Waiting for deployment rollout to complete..."
kubectl rollout status deployment/${APP_NAME} -n ${NAMESPACE} --timeout=300s
if [ $? -ne 0 ]; then
  echo "ERROR: Deployment rollout failed or timed out."
  echo "Run: kubectl describe deployment/${APP_NAME} -n ${NAMESPACE}"
  echo "Run: kubectl logs -l app=${APP_NAME} -n ${NAMESPACE} --tail=50"
  echo ""
  echo "To rollback: kubectl rollout undo deployment/${APP_NAME} -n ${NAMESPACE}"
  exit 1
fi

# ── Verify resources ──────────────────────────────────────────────────────────
echo ""
echo "Verifying deployed resources..."
kubectl get pods,svc,ingress -n ${NAMESPACE}

# ── Display application URL ───────────────────────────────────────────────────
echo ""
INGRESS_HOST=$(kubectl get ingress contosouniversity-ingress -n ${NAMESPACE} -o jsonpath='{.spec.rules[0].host}' 2>/dev/null || echo "contosouniversity.example.com")
echo "=============================================="
echo "  Deployment completed successfully!"
echo "  Application URL: http://${INGRESS_HOST}"
echo "  Health endpoint: http://${INGRESS_HOST}/health"
echo ""
echo "  Useful commands:"
echo "    kubectl get pods -n ${NAMESPACE}"
echo "    kubectl logs -l app=${APP_NAME} -n ${NAMESPACE} --tail=50"
echo "    kubectl rollout undo deployment/${APP_NAME} -n ${NAMESPACE}  # rollback"
echo "=============================================="
