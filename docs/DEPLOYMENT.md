# Deployment guide: Check dotnet with mssql db on Azure AKS

This guide covers the Windows container of the **Check dotnet with mssql db** application (the `ContosoUniversity` ASP.NET MVC 5 / Entity Framework 6 web application on .NET Framework 4.7, hosted by IIS) and its deployment to Azure Kubernetes Service (AKS).

## 1. Prerequisites and system requirements

- An Azure subscription, with rights to create an AKS cluster and an Azure Container Registry (ACR).
- Azure CLI (`az`), logged in with `az login`.
- `kubectl` (install with `az aks install-cli`).
- Docker with **Windows containers** mode. The image can be built only on a Windows host (Windows 10/11 Pro or Windows Server) whose OS version is compatible with the image.
- An external SQL Server database, reachable from the cluster. It is not part of this repository.
- Bash for `scripts/*.sh` (Linux, macOS, WSL, Git Bash) or Windows Command Prompt for `scripts\*.bat`.

### Windows container notes

- The build stage is `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019` and the runtime stage is `mcr.microsoft.com/dotnet/framework/aspnet:4.7.2`, the Windows Server Core **LTSC 2019** family (the newest Windows Server release that has .NET Framework 4.7.2 images).
- The **host OS version must match the image**: Windows containers need a host (or AKS Windows node) with a compatible Windows Server build. Use a Windows Server 2019 node pool, or check the Microsoft compatibility table when you use a newer node image. A mismatch ends in `ImagePullBackOff` or a container that does not start.
- **Licensing**: Windows Server container images are covered by the Windows Server license of the host. AKS Windows node pools include it in the VM price. Read the license terms of the base images before you redistribute them.
- Windows images are large (several GB). The first pull on a node takes minutes.
- The SDK image compiles the 4.7 project with MSBuild and publishes it with the web publish targets to `C:\app\publish`. The runtime image runs IIS and serves the files from `C:\inetpub\wwwroot` on port **80**.

## 2. Local setup with Docker Compose

`docker-compose.yml` has one service, `check-dotnet-with-mssql-db`, and no database: SQL Server is reached through environment variables.

```
set DB_SERVER=sqlhost.example.com
set DB_USER=appuser
set DB_PASSWORD=<your password>
docker compose up --build
```

(In PowerShell use `$env:DB_SERVER = "..."`.) The application is then at <http://localhost:8080>. Volumes: `app-data` (`C:\inetpub\wwwroot\App_Data`) and `app-logs` (`C:\inetpub\logs`). Compose fails with a clear message when `DB_SERVER`, `DB_USER` or `DB_PASSWORD` is not set.

## 3. Build and push

Both scripts run from the repository root, ask for the registry (1 = Azure ACR, 2 = Docker Hub), the registry details, then `IMAGE_TAG` (empty = `latest`), log in, run `docker build -f Dockerfile -t <registry>/<repo>:<tag> .`, and push.

```
./scripts/build-push.sh        # Linux/macOS shell (the Docker daemon must be in Windows containers mode)
scripts\build-push.bat         # Windows
```

For ACR the script runs `az acr login --name <ACR_NAME>`. The image is `<acr>.azurecr.io/check-dotnet-with-mssql-db:<tag>`.

## 4. Azure AKS: cluster setup and kubectl configuration

```
az group create --name myResourceGroup --location westeurope
az acr create --resource-group myResourceGroup --name myacr --sku Standard

# AKS cluster (Linux system pool) with Azure CNI, needed for Windows nodes
az aks create --resource-group myResourceGroup --name myAKSCluster \
  --node-count 1 --network-plugin azure \
  --windows-admin-username azureuser --windows-admin-password '<strong password>' \
  --enable-addons ingress-appgw --appgw-name myAppGateway --appgw-subnet-cidr 10.225.0.0/16 \
  --attach-acr myacr

# Windows node pool (name up to 6 characters). Windows Server 2019 matches the LTSC 2019 images.
az aks nodepool add --resource-group myResourceGroup --cluster-name myAKSCluster \
  --os-type Windows --os-sku Windows2019 --name win19 --node-count 2

az aks get-credentials --resource-group myResourceGroup --name myAKSCluster
kubectl get nodes -o wide
```

`--attach-acr` lets the nodes pull from the registry. The `ingress-appgw` add-on installs the Application Gateway Ingress Controller (AGIC), which the `kubernetes.io/ingress.class: azure/application-gateway` annotation uses. Check the Azure documentation for the Windows Server versions your AKS release still supports, and move image and node pool together when it changes.

## 5. Deploying to AKS

```
./scripts/deploy-image.sh      # or scripts\deploy-image.bat
```

The script asks for the resource group, the AKS cluster name and the full image URI, then for `DB_SERVER`, `DB_NAME`, `DB_USER` ("or press Enter to skip") and `DB_PASSWORD` (hidden). It then:

1. runs `az aks get-credentials --resource-group $RESOURCE_GROUP --name $CLUSTER_NAME` and `kubectl cluster-info`;
2. warns when there is no Windows node;
3. applies `kubernetes/namespace.yaml`;
4. creates the Secret `check-dotnet-with-mssql-db-secrets` with `kubectl create secret generic ... --dry-run=client -o yaml | kubectl apply -f -`;
5. replaces the `"{{...}}"` placeholders of `deployment.yaml` (the `.sh` uses `sed -i.bak` with `|` delimiters and removes the `.bak` copy; the `.bat` uses PowerShell) and restores the original file afterwards;
6. applies `deployment.yaml`, `service.yaml`, `ingress.yaml`;
7. waits with `kubectl rollout status deployment/check-dotnet-with-mssql-db -n check-dotnet-with-mssql-db`, then shows `kubectl get pods,svc,ingress` and the ingress address.

### The manifests

| File | What it holds |
|------|---------------|
| `kubernetes/namespace.yaml` | Namespace `check-dotnet-with-mssql-db` with label `name`. |
| `kubernetes/deployment.yaml` | Deployment with 2 replicas, `nodeSelector: kubernetes.io/os: windows`, container port 80, image `"{{IMAGE_URI}}"`, env placeholders `"{{DB_SERVER}}"`, `"{{DB_NAME}}"`, `"{{DB_USER}}"`, `DB_PASSWORD` from the Secret `check-dotnet-with-mssql-db-secrets` (`secretKeyRef`), requests 250m CPU / 512Mi, limits 500m CPU / 1Gi, and `tcpSocket` liveness and readiness probes on port 80 (slow IIS start-up: 60 s and 30 s initial delay). |
| `kubernetes/service.yaml` | ClusterIP Service `check-dotnet-with-mssql-db-service`, port 80 to container port 80. |
| `kubernetes/ingress.yaml` | Ingress `check-dotnet-with-mssql-db-ingress` with `kubernetes.io/ingress.class: azure/application-gateway`, host `check-dotnet-with-mssql-db.example.com`, path `/` (Prefix) to the Service on port 80. |

Replace `example.com` in `ingress.yaml` with your DNS name and point the DNS record to the Application Gateway public IP.

## 6. Configuration management and environment variables

| Variable | Purpose | Where it comes from |
|----------|---------|---------------------|
| `DB_SERVER` | SQL Server host name | `"{{DB_SERVER}}"` placeholder, filled by deploy script |
| `DB_NAME` | database name | `"{{DB_NAME}}"` placeholder |
| `DB_USER` | database user | `"{{DB_USER}}"` placeholder |
| `DB_PASSWORD` | database password | Kubernetes Secret `check-dotnet-with-mssql-db-secrets`, key `DB_PASSWORD` |

**Important:** the application has no connection string in `Web.config` and its `SchoolContext` does not read these variables. As it is, Entity Framework uses the default `LocalDbConnectionFactory` (`mssqllocaldb`), and LocalDB does not exist in a container. Before the application can reach SQL Server, a `SchoolContext` connection string must be supplied to it (for example a `connectionStrings` entry in `Web.config` built from these values). That is a change to the application, which this containerization did not make. The variables are passed into the container (IIS's ServiceMonitor hands the container environment to the application pool) so the configuration can use them.

The EF migrations in the project (`Migrations/`) and the `SchoolInitializer` are existing application behaviour; the database schema is created or migrated by the application, not by the container files.

## 7. Health endpoint

The application has **no health endpoint**, and none was added. The Kubernetes probes use `tcpSocket` on port 80, which only proves that IIS accepts connections, not that the database works.

## 8. Security considerations and best practices

- Credentials are never written in a container or deployment file: `DB_PASSWORD` is a Kubernetes Secret created by the deploy script, and in Compose it comes from the shell (`${DB_PASSWORD:?set DB_PASSWORD}`).
- Enable Azure Key Vault with the Secrets Store CSI driver, or at least encryption of Secrets at rest, for production.
- Use a SQL login with least privilege, and restrict the SQL Server firewall to the cluster's outbound IPs.
- Terminate TLS at the Application Gateway (add a certificate and `appgw.ingress.kubernetes.io/ssl-redirect`).
- `Web.config` has `compilation debug="true"`; set it to `false` for production through a config transform or the configuration (not changed here).
- Pin image tags (do not deploy `latest`), scan images in ACR with Microsoft Defender for Containers, and patch base images regularly.
- Windows containers run IIS as a Windows service account; use Network Policies and keep the Windows node pool in its own subnet where possible.

## 9. Troubleshooting

**Pod failures**
- `kubectl get pods -n check-dotnet-with-mssql-db` and `kubectl describe pod <pod> -n check-dotnet-with-mssql-db`.
- `Pending`: no Windows node, or the node does not have the CPU and memory requested. `kubectl get nodes -l kubernetes.io/os=windows`.
- `ImagePullBackOff`: wrong image URI, the registry is not attached (`az aks update -g <rg> -n <cluster> --attach-acr <acr>`), or the Windows Server version of the node does not match the image.
- `CrashLoopBackOff` or a failing readiness probe: image pulls and IIS start-up are slow on Windows, so raise `initialDelaySeconds`; read `kubectl logs <pod> -n check-dotnet-with-mssql-db`.
- Application errors about LocalDB or a missing database: see the note in section 6.

**Service issues**
- `kubectl get endpoints check-dotnet-with-mssql-db-service -n check-dotnet-with-mssql-db` must list pod IPs; if empty, the selector `app: check-dotnet-with-mssql-db` or the readiness probe fails.
- Test inside the cluster with a temporary pod and the service name on port 80.

**Ingress problems**
- `kubectl describe ingress check-dotnet-with-mssql-db-ingress -n check-dotnet-with-mssql-db`; no address means AGIC is not running (`kubectl get pods -n kube-system | grep ingress-appgw`).
- Check the Application Gateway backend health in the Azure portal. The probe must reach port 80; the application has no health path, so `/` is used.
- The host rule is `check-dotnet-with-mssql-db.example.com`: send that Host header (`curl -H "Host: ..." http://<ip>/`) or set DNS.

## 10. Scaling and management

- Scale manually: `kubectl scale deployment/check-dotnet-with-mssql-db -n check-dotnet-with-mssql-db --replicas=4`.
- HPA: `kubectl autoscale deployment check-dotnet-with-mssql-db -n check-dotnet-with-mssql-db --cpu-percent=70 --min=2 --max=6`. Autoscale the Windows node pool with `az aks nodepool update --enable-cluster-autoscaler --min-count 2 --max-count 5 ...`.
- Rolling update: `kubectl set image deployment/check-dotnet-with-mssql-db check-dotnet-with-mssql-db=<new image URI> -n check-dotnet-with-mssql-db` (or run the deploy script again), watch with `kubectl rollout status`.
- Rollback: `kubectl rollout undo deployment/check-dotnet-with-mssql-db -n check-dotnet-with-mssql-db`; history with `kubectl rollout history`.
- Windows node pools can not be scaled to zero, and the system node pool must stay Linux.

## 11. Limits of Windows containers on Kubernetes

- Pods run only on Windows nodes (`kubernetes.io/os: windows`); Linux and Windows containers can not share a pod.
- The AKS cluster needs a Windows node pool (Azure CNI networking) next to the Linux system pool.
- The image's Windows Server version must be compatible with the node's.
- Images and start-up are bigger and slower than Linux ones; memory and CPU needs are higher (the 512Mi/1Gi limits may need raising if IIS is restarted by the kubelet).
- Some features (privileged containers, host networking, some volume types) are unavailable.

## 12. .NET notes

- Project: `ContosoUniversity/ContosoUniversity.csproj`, a web application (ASP.NET MVC 5, EF 6) targeting .NET Framework 4.7, built with MSBuild; there is no `global.json`.
- The Dockerfile restores with `nuget restore` (the `packages.config` copied first, for layer caching), then publishes once with `msbuild /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:PublishUrl=C:\app\publish`. `dotnet publish` can not build this project type.
- The runtime base image is `mcr.microsoft.com/dotnet/framework/aspnet:4.7.2`, and it runs a 4.7 application; no self-contained publish is needed on the .NET Framework.
- The project's `Web.config` targets 4.7 and the build SDK image is 4.8; if the SDK image does not carry the 4.7 targeting pack in your registry mirror, use `sdk:4.7.2-windowsservercore-ltsc2019`.
- There is no `HEALTHCHECK` instruction and no extra tool in the image.
