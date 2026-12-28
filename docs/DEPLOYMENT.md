# res-dotnet - Deployment Guide (AWS EKS, Windows containers)

res-dotnet is the ContosoUniversity ASP.NET MVC 5 application (.NET Framework 4.7, Entity Framework 6, hosted in IIS, built with MSBuild). This guide covers building the Windows container image, running it locally with Docker Compose, and deploying it to Amazon EKS.

## 1. Prerequisites and system requirements

| Tool | Use |
|------|-----|
| Windows 10/11 Pro or Windows Server 2019 with Docker in **Windows containers** mode | building and running the image |
| Docker (Docker Desktop or Mirantis/Docker Engine on Windows Server) | `docker build`, `docker compose` |
| AWS CLI v2 | ECR login, `aws eks update-kubeconfig` |
| kubectl (within one minor version of the cluster) | applying the manifests |
| eksctl | creating the cluster and the Windows node group |
| Bash (Git Bash, WSL, Linux, macOS) or cmd.exe | the `.sh` or `.bat` scripts |

IAM permissions for the person deploying: `ecr:GetAuthorizationToken`, `ecr:CreateRepository`, `ecr:DescribeRepositories`, `ecr:BatchCheckLayerAvailability`, `ecr:InitiateLayerUpload`, `ecr:UploadLayerPart`, `ecr:CompleteLayerUpload`, `ecr:PutImage`, `eks:DescribeCluster`, `eks:ListClusters`, and a mapping of the IAM identity to the cluster (EKS access entry or the `aws-auth` ConfigMap) with rights on the `res-dotnet` namespace.

System requirements: a Windows build host (Windows containers cannot be built on Linux or macOS), at least 8 GB RAM and 40 GB of free disk (the Windows Server Core base layers alone are several GB), and a Windows Server 2019 host or node (see the Windows notes below).

## 2. Application analysis

- Project type: ASP.NET MVC 5 web application (`ContosoUniversity.csproj`, ProjectTypeGuids for a web application, `OutputType` Library), target framework **.NET Framework 4.7** (`TargetFrameworkVersion v4.7`), solution `ContosoUniversity.sln`.
- Start-up: `Global.asax` / `Global.asax.cs`, hosted by IIS. There is no `global.json`.
- Port: IIS in the container listens on **80** (the IIS Express development port 63893 in the project file is not used).
- Data: Entity Framework 6 with `SchoolContext`; `Web.config` has no connection string and the default connection factory is LocalDB (`mssqllocaldb`), which does not exist in a container.
- Health endpoint: **the application has none.** None was added; the Kubernetes probes use a TCP check on port 80.
- Telemetry: Application Insights (`ApplicationInsights.config`, no instrumentation key in the file).

## 3. The Dockerfile

Multi-stage, for Windows Server 2019 (LTSC 2019):

1. **build**: `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019`. It copies the solution, the `.csproj` and `packages.config` first and runs `nuget restore` (a .NET Framework project uses `packages.config`, which `dotnet restore` does not read), then copies the source and publishes with one `msbuild` call (`DeployOnBuild`, `WebPublishMethod=FileSystem`, `PublishUrl=C:/app/publish`).
2. **runtime**: `mcr.microsoft.com/dotnet/framework/runtime:4.7.2`, the base image the job names. This image holds the .NET Framework runtime but **not IIS or ASP.NET**, so the Dockerfile adds the `Web-Server`, `NET-Framework-45-ASPNET` and `Web-Asp-Net45` features and the IIS `ServiceMonitor.exe`, copies the published site to `C:\inetpub\wwwroot`, exposes 80 and starts `ServiceMonitor.exe w3svc`. This install step needs internet access at build time and makes the image larger than the `aspnet` base image would; it is the cost of keeping the required base image.

The runtime stage runs as the image's default account: Windows containers have no Linux-style non-root user switch for IIS (the IIS worker processes run as the app pool identity).

## 4. Local setup with Docker Compose

Switch Docker to Windows containers, then from the repository root:

```bat
set APPINSIGHTS_INSTRUMENTATIONKEY=
docker compose up --build
```

The application is on http://localhost:8080 (host 8080 to container 80). `docker-compose.yml` holds only the application (`res-dotnet`); no database is started. The IIS log folder is a named volume. Without a reachable SQL Server and a connection string, pages that use the database fail (see section 7).

## 5. Build and push

Run from the repository root.

- Linux/macOS/Git Bash: `./scripts/build-push.sh`; Windows: `scripts\build-push.bat`.
- Both ask for the registry (1 = AWS ECR, 2 = Docker Hub), then the details of the one chosen (ECR: region, account ID, repository; Docker Hub: user, password or token), then `IMAGE_TAG` (empty means `latest`), and build `FULL_IMAGE_NAME` with `docker build -f Dockerfile -t <registry>/<repo>:<tag> .`.
- For ECR they log in with `aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $REGISTRY_URL` and create the repository when it is missing. The image name is `res-dotnet`.
- The final line prints the full image URI to give to the deploy script.

## 6. Deploying to AWS EKS

### 6.1 Cluster setup and kubectl configuration

Windows pods need a cluster with **a Windows node group** (Windows Server 2019 Core nodes to match the image) in addition to the Linux nodes EKS needs for system pods, and Windows support enabled in the VPC CNI.

```bash
eksctl create cluster --name res-cluster --region us-east-1 --managed=false --nodes 1
eksctl utils install-vpc-controllers --cluster res-cluster --region us-east-1 --approve   # older clusters
eksctl create nodegroup --cluster res-cluster --region us-east-1 --name win2019 \
  --node-ami-family WindowsServer2019CoreContainer --node-type t3.large --nodes 2
```

Install the AWS Load Balancer Controller in the cluster (required by the ingress annotations). Then configure kubectl:

```bash
aws eks update-kubeconfig --region us-east-1 --name res-cluster
kubectl cluster-info
kubectl get nodes -L kubernetes.io/os
```

### 6.2 Deploy with the script

`./scripts/deploy-image.sh` or `scripts\deploy-image.bat` (repository root) asks for the AWS region, the cluster name, the full image URI and the value of each environment variable, then: configures kubectl (`aws eks update-kubeconfig`), checks `kubectl cluster-info`, replaces the `{{...}}` placeholders in `kubernetes/deployment.yaml` (the `.sh` uses `sed -i.bak` with a `|` delimiter and deletes the `.bak` copy; the `.bat` uses PowerShell), applies the namespace, deployment, service and ingress in that order, waits with `kubectl rollout status deployment/res-dotnet -n res-dotnet`, prints `kubectl get pods,svc,ingress -n res-dotnet` and the load balancer address, and prints rollback instructions on failure. The script edits `deployment.yaml` in place; restore it with your version control before a second run so the placeholders are present again.

### 6.3 The manifests

| File | Content |
|------|---------|
| `kubernetes/namespace.yaml` | Namespace `res-dotnet` with label `name: res-dotnet` |
| `kubernetes/deployment.yaml` | Deployment `res-dotnet`, 2 replicas, `nodeSelector: kubernetes.io/os: windows`, image `"{{IMAGE_URI}}"`, container port 80, env `APPINSIGHTS_INSTRUMENTATIONKEY` (`"{{APPINSIGHTS_INSTRUMENTATIONKEY}}"`), requests 250m CPU / 512Mi, limits 500m CPU / 1Gi, TCP liveness and readiness probes on port 80 with long initial delays for IIS start-up |
| `kubernetes/service.yaml` | Service `res-dotnet-service`, ClusterIP, port 80 to 80, selector `app: res-dotnet` |
| `kubernetes/ingress.yaml` | Ingress `res-dotnet-ingress`, class `alb`, `internet-facing`, target type `ip`, host `res-dotnet.example.com`, path `/` Prefix to `res-dotnet-service:80` |

Because the application has no health endpoint, the probes are `tcpSocket` probes; they only prove that IIS accepts connections. The memory limit of 1Gi is modest for IIS plus ASP.NET on Windows; raise it if pods are OOM-killed.

## 7. Configuration management and environment variables

| Variable | Used for | Where set |
|----------|----------|-----------|
| `APPINSIGHTS_INSTRUMENTATIONKEY` | Application Insights telemetry (optional) | `docker-compose.yml`, `deployment.yaml` placeholder filled by the deploy script |

The application reads no credentials from the environment, so the deployment references no Kubernetes Secret. The database is the main gap: the code uses EF with the default LocalDB connection factory and `Web.config` has no `connectionStrings`. To use SQL Server (for example Amazon RDS), supply a `SchoolContext` connection string through your own `Web.config` change before building; this was not changed here. If you do, store the password in a Kubernetes Secret named `res-dotnet-secrets` (`kubectl create secret generic res-dotnet-secrets -n res-dotnet --from-literal=<key>="$VALUE" --dry-run=client -o yaml | kubectl apply -f -`) and reference it with `valueFrom.secretKeyRef`. IIS ServiceMonitor passes container environment variables to the worker process, and for keys already present in `appSettings` or `connectionStrings` it overrides the `Web.config` value.

## 8. Security considerations and best practices

- Never put passwords, tokens or connection strings with passwords in the image, compose file or manifests; use Kubernetes Secrets (enable envelope encryption with KMS on the cluster).
- Use ECR image scanning, immutable tags (a version or commit tag, not `latest`) and a private ECR repository.
- The `Web.config` has `compilation debug="true"`; switch to a release configuration before production use (not changed here).
- Restrict the ALB with security groups, add an ACM certificate (`alb.ingress.kubernetes.io/certificate-arn`, `listen-ports`) for HTTPS, and keep the node IAM role minimal.
- Apply the Windows Server patch level regularly by rebuilding on the current base image tag.
- Add a NetworkPolicy-capable CNI configuration if you need pod-level isolation.

## 9. Troubleshooting

**Pod failures**
- `Pending`: `kubectl describe pod -n res-dotnet`. Usually no Windows node matches the `kubernetes.io/os: windows` selector, or CPU/memory requests do not fit.
- `ImagePullBackOff`: wrong image URI or the node role lacks `AmazonEC2ContainerRegistryReadOnly`. Windows images are several GB; the first pull is slow.
- `CrashLoopBackOff` or failing probes: `kubectl logs deployment/res-dotnet -n res-dotnet` and check that IIS started. Check that the container OS version matches the node OS version (`kubectl get nodes -o wide`).
- HTTP 500 pages: usually the missing database connection (LocalDB is unavailable).

**Service issues**: `kubectl get endpoints res-dotnet-service -n res-dotnet` must list pod IPs; if empty, the pods are not ready or the selector `app: res-dotnet` does not match.

**Ingress problems**: `kubectl describe ingress res-dotnet-ingress -n res-dotnet`; check that the AWS Load Balancer Controller runs (`kubectl get pods -n kube-system`), that the subnets are tagged for ELB, and that targets are healthy in the ALB target group (the ALB checks `/`). The rule matches the host `res-dotnet.example.com`: use that name in DNS or send it as the Host header.

**EKS-specific**: `error: You must be logged in to the server` means the IAM identity is not mapped to the cluster; check `aws sts get-caller-identity` and the access entries.

## 10. Scaling and management

- Manual: `kubectl scale deployment/res-dotnet -n res-dotnet --replicas=4`.
- HPA (needs metrics-server): `kubectl autoscale deployment res-dotnet -n res-dotnet --cpu-percent=70 --min=2 --max=6`. Add Windows nodes with the cluster autoscaler or Karpenter, or `eksctl scale nodegroup --cluster res-cluster --name win2019 --nodes 4`.
- Rolling update: set a new image with `kubectl set image deployment/res-dotnet res-dotnet=<new URI> -n res-dotnet` and watch `kubectl rollout status deployment/res-dotnet -n res-dotnet`.
- Rollback: `kubectl rollout undo deployment/res-dotnet -n res-dotnet`; history with `kubectl rollout history deployment/res-dotnet -n res-dotnet`.

## 11. .NET Framework and Windows container notes

- Windows Server base: the image uses Windows Server 2019 (LTSC 2019) tags, the version `mcr.microsoft.com/dotnet/framework/runtime:4.7.2` supports. Windows containers need the host OS version to match the image (process isolation): use Windows Server 2019 nodes (`WindowsServer2019CoreContainer` AMI family). The latest LTSC 2022 images do not carry the 4.7.2 runtime tag.
- Licensing: Windows Server container images are subject to the Microsoft licence terms; the host nodes need Windows Server licensing (included in the EKS Windows AMI pricing). Review the licence terms before distributing the image.
- Limits on Kubernetes: Windows containers run only on Windows nodes, cannot run privileged containers, have no Linux-style non-root users, are larger and slower to start, support a smaller set of volume and network features, and Windows nodes cost more. Linux and Windows pods in one cluster need the `nodeSelector` already set in `deployment.yaml`. CPU/memory limits behave differently from Linux; test resource values.
- The publish folder is produced by MSBuild WebPublish into `C:/app/publish` in the build stage and copied to `C:\inetpub\wwwroot`.
- Build the image on Windows only. Hadolint or Linux CI cannot build it.
- No Dockerfile `HEALTHCHECK` is used and no health endpoint was added.
