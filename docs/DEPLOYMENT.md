# ContosoUniversity deployment guide (AWS EKS, Windows containers)

ContosoUniversity is an ASP.NET MVC 5 application (Entity Framework 6, SQL Server) on .NET Framework 4.7, hosted by IIS.
It stays on the .NET Framework: it runs in a **Windows container** and needs a **Windows node group** in the EKS cluster.

## 1. Prerequisites and system requirements

- A Windows host (Windows Server 2019/2022 or Windows 10/11 Pro) with Docker switched to **Windows containers** to build the image. The Dockerfile uses `mcr.microsoft.com/dotnet/framework/sdk:4.8` to build and `mcr.microsoft.com/dotnet/framework/runtime:4.7.2` as the runtime base image. The image is large (several GB): allow 40 GB of disk.
- The host OS version must match the container image's Windows Server version (process isolation), or Hyper-V isolation must be used. Windows Server container images are subject to Microsoft's licensing terms: check them for your use. On EKS, use Windows Server 2019 nodes (`WINDOWS_CORE_2019_x86_64`) for an ltsc2019 image, or 2022 nodes (`WINDOWS_CORE_2022_x86_64`) for an ltsc2022 image: the node and the image must be the same release. Pin the runtime/SDK tags to a `-windowsservercore-ltsc20xx` variant if your base image tag does not resolve to your nodes' release.
- AWS CLI v2, kubectl (within one minor version of the cluster), eksctl, Docker.
- IAM permissions: `ecr:*` on the repository (GetAuthorizationToken, CreateRepository, BatchCheckLayerAvailability, PutImage, InitiateLayerUpload, UploadLayerPart, CompleteLayerUpload), `eks:DescribeCluster`, and an EKS access entry or `aws-auth` mapping for your IAM identity so kubectl is authorized.
- A SQL Server the application can reach (an external service: none is created here), and its connection string.

## 2. Local setup with Docker Compose

```
set SCHOOLCONTEXT_CONNECTION_STRING=Server=<host>,1433;Database=ContosoUniversity;User Id=<user>;Password=<password>;
docker compose up --build
```
(PowerShell: `$env:SCHOOLCONTEXT_CONNECTION_STRING = "..."`.) The application listens on port 80 in the container, published as http://localhost:8080; the health endpoint is http://localhost:8080/health. `docker-compose.yml` has the application service only; compose refuses to start when `SCHOOLCONTEXT_CONNECTION_STRING` is not set. The volumes `contosouniversity-logs` and `contosouniversity-config` keep the IIS logs and `App_Data`.

## 3. Build and push

Run from the repository root:

- Linux/macOS/Git Bash: `./scripts/build-push.sh`
- Windows: `scripts\build-push.bat`

Choose 1 (AWS ECR) or 2 (Docker Hub), give the account details, region and an `IMAGE_TAG` (empty = `latest`). The script builds with `docker build -f Dockerfile -t <registry>/<repo>:<tag> .`, logs in to the registry, creates the ECR repository when it is missing, and pushes. Image name: `contosouniversity`.

## 4. The image

- Stage 1 (`sdk:4.8`): `nuget restore` of the solution (the `.csproj` and `packages.config` are copied first, for layer caching), then one `msbuild` web publish (`DeployOnBuild`, `WebPublishMethod=FileSystem`) into `C:\publish`; `.pdb` and `.xml` files are removed from `bin`, and the Web.Debug/Web.Release transforms are dropped.
- Stage 2 (`runtime:4.7.2`): IIS and ASP.NET 4.5+ are enabled with PowerShell, `ServiceMonitor.exe` is downloaded (as in Microsoft's own ASP.NET images), the published site goes to `C:\inetpub\wwwroot`. `ENTRYPOINT` runs `docker/entrypoint.ps1`, which writes the connection string from `SCHOOLCONTEXT_CONNECTION_STRING` into `Web.config` (names `SchoolContext` and `ContosoUniversity.DAL.SchoolContext`, provider `System.Data.SqlClient`) and starts `ServiceMonitor.exe w3svc`, which keeps the container alive and ends it when IIS stops.
- No `HEALTHCHECK` instruction: Kubernetes probes `GET /health`.
- Port 80 (IIS), `ASPNETCORE_ENVIRONMENT=Production` (not read by ASP.NET MVC 5, kept for tooling that expects it).

## 5. Deploy to AWS EKS

### Cluster setup and kubectl configuration

```
eksctl create cluster --name contoso-eks --region us-east-1 --managed --nodes 1
eksctl create nodegroup --cluster contoso-eks --region us-east-1 --name windows-ng --node-ami-family WindowsServer2019CoreContainer --nodes 2 --node-type t3.large
eksctl utils install-vpc-controllers --cluster contoso-eks --region us-east-1 --approve   # Windows support in older clusters
aws eks update-kubeconfig --region us-east-1 --name contoso-eks
kubectl cluster-info
```
A Linux node group is still needed for the cluster's own components (CoreDNS) and for the AWS Load Balancer Controller, which must be installed (Helm chart `eks/aws-load-balancer-controller`) so that `ingress.yaml` creates an ALB.

### Deploy

Run `./scripts/deploy-image.sh` (or `scripts\deploy-image.bat`). It asks for the AWS region, the cluster name, the image URI and the values of the environment variables, configures kubectl with `aws eks update-kubeconfig`, fills the `{{...}}` placeholders in `kubernetes/deployment.yaml`, applies the namespace, creates the Secret `contosouniversity-secrets`, applies the deployment, the service and the ingress in that order, waits with `kubectl rollout status deployment/contosouniversity -n contosouniversity`, and prints `kubectl get pods,svc,ingress -n contosouniversity` and the load balancer address. The script leaves the placeholders filled in the file: restore it from version control afterwards.

### The manifests

- `namespace.yaml`: Namespace `contosouniversity`.
- `deployment.yaml`: 2 replicas, `nodeSelector: kubernetes.io/os: windows`, container `contosouniversity` (image `{{IMAGE_URI}}`, port 80), requests 250m CPU / 512Mi, limits 500m / 1Gi, liveness and readiness probes on `GET /health` with long initial delays (IIS in a Windows container starts slowly). `SCHOOLCONTEXT_CONNECTION_STRING` comes from the Secret key of the same name; `APPINSIGHTS_INSTRUMENTATIONKEY` is a placeholder.
- `service.yaml`: ClusterIP `contosouniversity-service`, port 80 to 80.
- `ingress.yaml`: ALB (`kubernetes.io/ingress.class: alb`, `alb.ingress.kubernetes.io/scheme: internet-facing`, target type `ip`, health check `/health`) for the host `contosouniversity.example.com`, path `/`.

### Limits of Windows containers on Kubernetes

Windows pods run only on Windows nodes; images are large (slow pulls: the first start may take minutes); no privileged containers, no Linux-only features; the node and image Windows releases must match; resource limits are enforced less strictly than on Linux; there are fewer nodes per cluster and a higher cost (licensing). Windows nodes use the VPC CNI's IP address management of the cluster.

## 6. Configuration management and environment variables

| Variable | Use | Source |
| --- | --- | --- |
| `SCHOOLCONTEXT_CONNECTION_STRING` | SQL Server connection string (carries credentials) | Kubernetes Secret `contosouniversity-secrets` / shell environment for compose |
| `APPINSIGHTS_INSTRUMENTATIONKEY` | Application Insights telemetry, optional | `{{APPINSIGHTS_INSTRUMENTATIONKEY}}` placeholder / compose |
| `ASPNETCORE_ENVIRONMENT` | `Production` | Dockerfile, compose, deployment |

The application's own `Web.config` holds no connection string and no credential: without `SCHOOLCONTEXT_CONNECTION_STRING` Entity Framework falls back to LocalDB, which does not exist in a container.

## 7. Security considerations and best practices

- Credentials only in the Secret (create it with the script, or with AWS Secrets Manager and the External Secrets Operator); never in the image, the manifests or `Web.config`. Enable EKS secrets encryption with a KMS key.
- Use IAM roles for service accounts (IRSA) where the application reaches AWS services; Windows nodes support it with a gMSA-free setup for the Secrets Store CSI driver only in recent versions: check the EKS documentation.
- Put TLS on the ALB (ACM certificate, `alb.ingress.kubernetes.io/certificate-arn`, `listen-ports`, `ssl-redirect`).
- Restrict the SQL Server's security group to the node group; scan the image with ECR scanning; keep the base image patched (Windows base images are rebuilt monthly).
- Set `<compilation debug="false">` for production (Web.config currently has `debug="true"`): this is the application's own setting and is not changed by the containerization.

## 8. .NET Framework notes

- Runtime: IIS application pool in integrated mode, ASP.NET 4.x. Tune with the application pool settings (`appcmd`), `<system.web><httpRuntime>` limits and, for the garbage collector, `<gcServer enabled="false"/>` / `<gcConcurrent>` in `runtimeconfig` of `Web.config`; the Kestrel and `DOTNET_gc*` settings of .NET Core do not apply. Windows containers have no non-root user concept for IIS: the pool runs as `ApplicationPoolIdentity`.
- Monitoring: Application Insights (already referenced by the project; set the instrumentation key through the variable above); `kubectl logs` shows ServiceMonitor output; IIS logs are in `C:\inetpub\logs`.
- Security: add security headers (`<httpProtocol><customHeaders>`), HTTPS redirection at the ALB, authentication/authorization (none configured today), CORS only where needed, and a shared machine key (`<machineKey>`) for ViewState/anti-forgery tokens with more than one replica.
- Culture and time zone: set `<globalization culture=...>` in `Web.config` and the node/container time zone as needed (containers run in UTC).

## 9. Troubleshooting

- Pods `Pending`: no Windows node, taint, or a node/image release mismatch. `kubectl describe pod <pod> -n contosouniversity`.
- `ImagePullBackOff`: wrong URI, ECR permissions on the node role, a Windows image still downloading.
- `CrashLoopBackOff` / not ready: `kubectl logs <pod> -n contosouniversity`; the probe path is `/health` on port 80; check `SCHOOLCONTEXT_CONNECTION_STRING` and that the SQL Server is reachable. `/health` does not use the database, so the pod can be ready while pages fail on a wrong connection string.
- Service: `kubectl get endpoints contosouniversity-service -n contosouniversity` must list the pod IPs.
- Ingress: `kubectl describe ingress contosouniversity-ingress -n contosouniversity`; check that the AWS Load Balancer Controller runs in `kube-system`, that subnets carry the `kubernetes.io/role/elb` tag, and the target group health in the EC2 console.
- EKS: `aws eks describe-cluster --name <cluster>`, `kubectl get nodes -l kubernetes.io/os=windows`.

## 10. Scaling and management

- Manual: `kubectl scale deployment/contosouniversity -n contosouniversity --replicas=3`.
- HPA: `kubectl autoscale deployment contosouniversity -n contosouniversity --cpu-percent=70 --min=2 --max=6` (needs metrics-server). Scale the Windows node group with `eksctl scale nodegroup` or the Cluster Autoscaler / Karpenter.
- Rolling update: change the image, `kubectl set image deployment/contosouniversity contosouniversity=<new-uri> -n contosouniversity`, then `kubectl rollout status`.
- Rollback: `kubectl rollout undo deployment/contosouniversity -n contosouniversity`, history with `kubectl rollout history`.
- With more than one replica, Web.config needs a shared `<machineKey>` and no in-process session state.

## 11. Health endpoint

`GET /health` (`Controllers/HealthController.cs`) answers `{"status":"Healthy"}` from start-up for as long as IIS runs. It is the probe target of the deployment and the ALB health check.
