# ContosoUniversity - Deployment Guide (Docker and Azure AKS)

ContosoUniversity is an ASP.NET MVC 5 / Entity Framework 6 web application on **.NET Framework 4.7** (classic web application project, `ContosoUniversity.csproj`, built with MSBuild, hosted by IIS). It uses SQL Server through Entity Framework. This guide covers running it as a **Windows container** locally and on **Azure Kubernetes Service (AKS)**.

All object names use the project name `contosouniversity`: image, compose service, namespace, deployment, `contosouniversity-service`, `contosouniversity-ingress` and the Secret `contosouniversity-secrets`.

## 1. Prerequisites and system requirements

- A **Windows** build host (Windows 10/11 Pro or Windows Server) with Docker switched to **Windows containers**. Linux and macOS cannot build or run this image.
- The Windows Server container image is **LTSC 2019**: the build stage is `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019` and the runtime stage is `mcr.microsoft.com/dotnet/framework/aspnet:4.7.2` (IIS with ASP.NET). The **host OS version must match the image** (process isolation needs the same Windows build, otherwise use Hyper-V isolation locally). On AKS the Windows node pool must run Windows Server 2019 (`--os-sku Windows2019`).
- **Licensing**: Windows Server container images are licensed under the Windows Server / Microsoft container image terms; running them requires properly licensed Windows hosts (AKS Windows nodes include the license through Azure).
- Azure: an Azure subscription, the Azure CLI (`az`), `kubectl`, and an Azure Container Registry (ACR) or a Docker Hub account.
- Resources: images are large (several GB). Plan for 4 GB+ memory on the build host and plenty of disk; each pod requests 250m CPU / 512Mi and is limited to 500m CPU / 1Gi.

## 2. Application facts

| Item | Value |
| --- | --- |
| Framework | .NET Framework 4.7 (`TargetFrameworkVersion v4.7`), ASP.NET MVC 5, EF 6 |
| Entry point | `Global.asax` / `Global.asax.cs` (IIS) |
| Port | 80 (IIS in the Windows container) |
| Build output | `bin\` (OutputPath); the Dockerfile publishes the site with MSBuild WebPublish (FileSystem) to `C:\app\publish` and copies it to `C:\inetpub\wwwroot` |
| Health endpoint | **None**. The application has no health endpoint and none was added; Kubernetes uses TCP probes on port 80 |
| Database | SQL Server (external). The application's `Web.config` has no connection string: Entity Framework falls back to its LocalDB default factory (`mssqllocaldb`) |

## 3. Local setup with Docker Compose

`docker-compose.yml` defines one service, `contosouniversity`. The database is external and reached through environment variables.

```powershell
$env:DB_PASSWORD = "<your SQL Server password>"
$env:DB_SERVER = "host.docker.internal,1433"   # optional, this is the default
$env:DB_NAME = "ContosoUniversity"             # optional
$env:DB_USER = "sa"                            # optional
docker compose up --build
```

The site is then at http://localhost:8080. `DB_PASSWORD` is required (`${DB_PASSWORD:?set DB_PASSWORD}`): compose stops if it is not set, and the value is never written in a file. Volumes: `./config` is mounted at `C:\config` and the named volume `contosouniversity-data` at `C:\data`.

## 4. Build and push

Run from the repository root; the scripts never change directory.

- Linux/macOS shell or Git Bash: `./scripts/build-push.sh`
- Windows: `scripts\build-push.bat`

Both ask for the registry (1 = Azure ACR, 2 = Docker Hub), then only that registry's details (ACR name, or Docker Hub user and password), then `IMAGE_TAG` (empty means `latest`), build with `docker build -f Dockerfile -t <registry>/contosouniversity:<tag> .`, log in (`az acr login --name <ACR_NAME>` for ACR) and push. The image build itself must run where Docker uses Windows containers. Print the final image URI; you need it for deployment.

## 5. Azure AKS: prerequisites, cluster setup and kubectl

1. Install the Azure CLI and kubectl (`az aks install-cli`), sign in with `az login` and select the subscription: `az account set --subscription <id>`.
2. Create a resource group, an ACR and an AKS cluster that has **a Windows node pool** (the system pool must be Linux):

```bash
az group create --name <rg> --location <region>
az acr create --resource-group <rg> --name <acr> --sku Standard
az aks create --resource-group <rg> --name <cluster> --node-count 2 \
  --network-plugin azure --windows-admin-username <user> --windows-admin-password '<password>' \
  --attach-acr <acr> --enable-addons ingress-appgw --appgw-name <gateway> --appgw-subnet-cidr 10.225.0.0/16
az aks nodepool add --resource-group <rg> --cluster-name <cluster> --name win19 \
  --os-type Windows --os-sku Windows2019 --node-count 2
```

   Windows node pools need the Azure CNI network plugin. The `ingress-appgw` add-on installs the Application Gateway Ingress Controller used by `ingress.yaml`. `--attach-acr` lets the nodes pull from ACR.
3. Configure kubectl: `az aks get-credentials --resource-group <rg> --name <cluster>` then `kubectl cluster-info`.

### Deploy with the script

`./scripts/deploy-image.sh` (or `scripts\deploy-image.bat`) asks for the resource group, the cluster name, the image URI, and `DB_SERVER`, `DB_NAME`, `DB_USER` (Enter skips one) and `DB_PASSWORD` (hidden input). It then:

1. runs `az aks get-credentials` and `kubectl cluster-info`, and warns if there is no Windows node;
2. applies `kubernetes/namespace.yaml`;
3. creates the Secret `contosouniversity-secrets` (`kubectl create secret generic ... --dry-run=client -o yaml | kubectl apply -f -`);
4. replaces the `{{...}}` placeholders in `deployment.yaml` (the original template is restored when the script ends);
5. applies deployment, service and ingress in that order, waits with `kubectl rollout status deployment/contosouniversity -n contosouniversity`, and shows `kubectl get pods,svc,ingress -n contosouniversity` and the application URL (`contosouniversity.example.com`, the ingress host; point DNS at the gateway address).

## 6. The Kubernetes manifests

- `namespace.yaml`: Namespace `contosouniversity` with label `name: contosouniversity`.
- `deployment.yaml`: 2 replicas, one container `contosouniversity` with `image: "{{IMAGE_URI}}"`, port 80, `nodeSelector: kubernetes.io/os: windows`, requests 250m / 512Mi and limits 500m / 1Gi. Env: `DB_SERVER`, `DB_NAME`, `DB_USER` as quoted placeholders, `DB_PASSWORD` from the Secret `contosouniversity-secrets` (key `DB_PASSWORD`). Liveness and readiness are `tcpSocket` probes on port 80 with long initial delays, because the application has no health endpoint and IIS/ASP.NET starts slowly.
- `service.yaml`: `contosouniversity-service`, ClusterIP, port 80 to container port 80, selector `app: contosouniversity`.
- `ingress.yaml`: `contosouniversity-ingress` with the annotation `kubernetes.io/ingress.class: azure/application-gateway`, host `contosouniversity.example.com`, path `/` (Prefix) to `contosouniversity-service:80`.

## 7. Configuration management and environment variables

| Variable | Purpose | Source |
| --- | --- | --- |
| `DB_SERVER` | SQL Server host (and port) | placeholder filled by the deploy script |
| `DB_NAME` | database name | placeholder |
| `DB_USER` | SQL login | placeholder |
| `DB_PASSWORD` | SQL password | Kubernetes Secret `contosouniversity-secrets` (key `DB_PASSWORD`) |

**Important**: the application code does not read these variables today. Its `Web.config` has no `connectionStrings` entry, so Entity Framework would use LocalDB, which does not exist in the container. Before the application can reach SQL Server, its configuration has to supply a connection string named `SchoolContext` (for example a `Web.config` transform, or a startup step that builds the string from these variables). This job did not change the application. Keep the connection string out of source control. IIS in the aspnet image passes container environment variables to the application pool through ServiceMonitor.

## 8. Security considerations and best practices

- Credentials only in Kubernetes Secrets (`contosouniversity-secrets`), never in the image, compose file, manifests or scripts. Enable Azure Key Vault with the Secrets Store CSI driver for stronger control, and enable encryption at rest for etcd secrets.
- Use ACR with managed identity (`--attach-acr`) instead of registry passwords; scan images with Microsoft Defender for Containers.
- Windows containers run IIS as a container user; restrict traffic with network policies, and keep SQL Server reachable only from the cluster subnet (private endpoint or firewall rule).
- Add TLS to the Application Gateway (certificate in Key Vault) before real traffic; the sample ingress is HTTP only.
- Patch regularly: rebuild on new LTSC 2019 base image updates. The `Web.config` has `debug="true"`; change it for production.
- Do not use `sa` for the application; create a least-privilege SQL login.

## 9. Troubleshooting

**Pod failures**
- `Pending`: no Windows node (`kubectl get nodes -l kubernetes.io/os=windows`), or not enough CPU/memory. Check `kubectl describe pod`.
- `ImagePullBackOff`: wrong image URI or the cluster cannot pull from ACR (`az aks update --attach-acr`). The first pull of a Windows image can take 10 minutes or more.
- Image/OS mismatch (`hcsshim` / "host operating system does not match"): node pool is not Windows Server 2019.
- `CrashLoopBackOff` or failing probes: `kubectl logs`, and `kubectl describe pod`; the probes start at 45 s and 90 s, raise them if IIS is slow.
- HTTP 500 pages about the database: the connection string is missing (see section 7).

**Service issues**: `kubectl get endpoints -n contosouniversity` must list pod IPs; if empty, the pods are not Ready or the selector `app: contosouniversity` does not match. Test with `kubectl port-forward svc/contosouniversity-service 8080:80 -n contosouniversity`.

**Ingress problems**: `kubectl describe ingress contosouniversity-ingress -n contosouniversity`; confirm the AGIC add-on is enabled (`az aks show ... --query addonProfiles.ingressApplicationGateway`), that the ingress has an address, that DNS or a Host header for `contosouniversity.example.com` is used, and that the gateway backend health is not Unhealthy (the gateway probes `/` by default).

## 10. Scaling and management

- Manual: `kubectl scale deployment/contosouniversity --replicas=3 -n contosouniversity`.
- HPA: `kubectl autoscale deployment contosouniversity --cpu-percent=70 --min=2 --max=6 -n contosouniversity` (needs the metrics server, present on AKS). Scale the Windows node pool with `az aks nodepool scale` or the cluster autoscaler (`az aks nodepool update --enable-cluster-autoscaler --min-count 2 --max-count 5`).
- Rolling update: deploy a new image tag with `deploy-image.sh`, or `kubectl set image deployment/contosouniversity contosouniversity=<new image> -n contosouniversity`; watch with `kubectl rollout status`.
- Rollback: `kubectl rollout undo deployment/contosouniversity -n contosouniversity`, history with `kubectl rollout history`.
- Cluster: `az aks upgrade`, `az aks stop/start`.

## 11. .NET Framework and Windows container notes

- The build uses `nuget restore` first (cached layer), then one MSBuild publish (`DeployOnBuild`, `WebPublishMethod=FileSystem`); the runtime stage stays on `mcr.microsoft.com/dotnet/framework/aspnet:4.7.2`. The project targets 4.7, which the 4.7.2 runtime runs; the SDK stage is 4.8 to get current build tools.
- Windows containers on Kubernetes are limited: Windows pods run only on Windows nodes, images are large and slow to start, the control plane and system pods stay on Linux nodes, no privileged containers, limited `hostNetwork` and some networking policy features, and a Windows Server 2019 node pool is needed for this image. Node pools cannot mix OS versions for one image.
- There is no `HEALTHCHECK` in the Dockerfile and no health endpoint in the application.
- The Dockerfile has no non-root user setting: IIS runs the site under its own application pool identity.
