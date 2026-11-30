# Deployment guide - Mono-CS-Mqqsl-db-1 (ContosoUniversity) on AWS EKS

ContosoUniversity is an ASP.NET MVC 5 application with Entity Framework 6 on the .NET Framework 4.7, hosted by IIS. It runs in a **Windows container**. This guide covers the prerequisites, the local setup with Docker Compose, building and pushing the image, the deployment to AWS EKS, configuration, security and the .NET notes.

## 1. Prerequisites and system requirements

- A **Windows** machine with Docker (Windows containers mode) to build and run the image locally. The Windows Server version of the host must match the image's: the build stage is `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2022` (Windows Server 2022 LTSC), the runtime stage is `mcr.microsoft.com/dotnet/framework/runtime:4.7.2`. Windows container images need a host with the same (or, with Hyper-V isolation, a compatible) OS build.
- Licensing: Windows Server container images are licensed under the Microsoft container-image terms; check that your licences cover the Windows nodes you run them on.
- AWS CLI v2, kubectl, eksctl, and an AWS account with the IAM permissions listed in section 5.
- A SQL Server database reachable from the cluster (RDS for SQL Server, for example). The database is not part of this project: it is reached through the environment variable `DB_CONNECTION_STRING`.
- About 10 GB free disk space (Windows images are several GB), 4 GB RAM or more.

## 2. Local setup with Docker Compose

`docker-compose.yml` has one service, `mono-cs-mqqsl-db-1`, which maps host port 8080 to the container's port 80 and keeps the IIS logs in a volume.

```powershell
$env:DB_CONNECTION_STRING = "Server=<host>;Database=ContosoUniversity;User Id=<user>;Password=<password>;"
docker compose up --build
# http://localhost:8080/        the application
# http://localhost:8080/health  the health endpoint
```

The compose file refuses to start when `DB_CONNECTION_STRING` is not set. The value is never written in a file.

## 3. Build and push the image

Run from the repository root:

- Linux/macOS/Git Bash: `./scripts/build-push.sh`
- Windows: `scripts\build-push.bat`

The scripts ask for the registry (1. AWS ECR, 2. Docker Hub), the registry's details, and the `IMAGE_TAG` (empty means `latest`). For ECR they log in with `aws ecr get-login-password`, create the repository when it is missing, build with `docker build -f Dockerfile -t <registry>/<repo>:<tag> .` and push. A Windows image must be built on a Windows Docker host.

### The Dockerfile

1. Build stage (`sdk:4.8-windowsservercore-ltsc2022`): copies the solution, the `.csproj` and `packages.config` and runs `nuget restore`; then copies the source and publishes the web application once with MSBuild (`DeployOnBuild`, `WebPublishMethod=FileSystem`) to `C:\publish`. The `.pdb` files are removed from the output.
2. Runtime stage (`mcr.microsoft.com/dotnet/framework/runtime:4.7.2`): adds IIS and ASP.NET (`Install-WindowsFeature Web-Server, NET-Framework-45-ASPNET, Web-Asp-Net45`) and the IIS ServiceMonitor, because the job's runtime image has no IIS (the `aspnet` image would). It copies the published site into `C:\inetpub\wwwroot`, exposes port 80 and starts `docker-entrypoint.ps1`.
3. `docker-entrypoint.ps1` writes `DB_CONNECTION_STRING` into `Web.config` as the connection string `ContosoUniversity.DAL.SchoolContext` (the name Entity Framework looks up for `SchoolContext`) and starts `ServiceMonitor.exe w3svc`, which keeps the container alive while IIS runs and stops it when IIS stops.

There is no `HEALTHCHECK` instruction: the platform probes `/health`. Windows containers run IIS as `ContainerAdministrator`; a non-root user is not available for IIS on Windows.

## 4. Configuration management

| Variable | Purpose | Where it comes from |
|---|---|---|
| `DB_CONNECTION_STRING` | SQL Server connection string (a credential) | Kubernetes Secret `mono-cs-mqqsl-db-1-secrets`, key `DB_CONNECTION_STRING`; compose: shell environment |

Without it, Entity Framework falls back to the project's default LocalDB connection factory, which does not exist in a container. The application's other `appSettings` in `Web.config` (`webpages:*`, `ClientValidationEnabled`, `UnobtrusiveJavaScriptEnabled`) are constant framework switches and stay in `Web.config`. Application Insights has no instrumentation key in `ApplicationInsights.config`; add one through your own configuration if you want telemetry.

The health endpoint `GET /health` (`Controllers/HealthController.cs`) returns `{"status":"Healthy"}` and does not touch the database.

## 5. Deployment to AWS EKS

### Prerequisites and cluster setup

- Install the AWS CLI, kubectl and eksctl. The IAM identity needs: `ecr:*` on the repository (create, push), `eks:DescribeCluster`, `eks:ListClusters`, and a Kubernetes RBAC mapping (aws-auth or access entries) that lets it create namespaces, secrets, deployments, services and ingresses.
- The cluster needs a **Windows node group** (Windows Server 2022 Core nodes for this image) as well as Linux nodes (for the cluster's own components), and Windows support enabled. Example:

```bash
eksctl create cluster --name my-cluster --region us-east-1 --nodes 1
eksctl utils install-vpc-controllers --cluster my-cluster --approve
eksctl create nodegroup --cluster my-cluster --region us-east-1 --name win-ng --node-ami-family WindowsServer2022CoreContainer --nodes 2 --node-type m5.xlarge
```

- The AWS Load Balancer Controller must be installed for the ingress (`kubernetes.io/ingress.class: alb`).
- Configure kubectl: `aws eks update-kubeconfig --region <region> --name <cluster>`.

### Deploy

```bash
./scripts/deploy-image.sh      # Windows: scripts\deploy-image.bat
```

The script asks for the region, the cluster name and the image URI (registry, repository and tag), asks for `DB_CONNECTION_STRING` without echoing it, configures kubectl, checks `kubectl cluster-info`, fills in `{{IMAGE_URI}}` in `kubernetes/deployment.yaml`, applies the manifests in order, creates the Secret `mono-cs-mqqsl-db-1-secrets`, waits for `kubectl rollout status deployment/mono-cs-mqqsl-db-1 -n mono-cs-mqqsl-db-1`, shows `kubectl get pods,svc,ingress -n mono-cs-mqqsl-db-1` and the ingress address. On failure it prints rollback instructions.

### The manifests

- `kubernetes/namespace.yaml`: the namespace `mono-cs-mqqsl-db-1`.
- `kubernetes/deployment.yaml`: 2 replicas, `nodeSelector: kubernetes.io/os: windows`, container port 80, `DB_CONNECTION_STRING` from the Secret, requests 250m CPU / 512Mi, limits 500m / 1Gi, liveness and readiness probes on `GET /health` port 80 (initial delays 60 s and 30 s, because IIS and the first ASP.NET compilation start slowly).
- `kubernetes/service.yaml`: ClusterIP service `mono-cs-mqqsl-db-1-service`, port 80 to 80.
- `kubernetes/ingress.yaml`: ALB ingress (`internet-facing`) for `mono-cs-mqqsl-db-1.example.com`, path `/` to the service. Change the host to your domain.

### Limits of Windows containers on Kubernetes

Windows pods run only on Windows nodes; images are several GB and pulls are slow; the Windows node's OS build must match the image; no privileged containers, and resource limits behave differently from Linux; the 512Mi request is a minimum for IIS and may need to rise.

### Troubleshooting

- **Pods Pending**: no Windows node, or the nodeSelector does not match. `kubectl describe pod`, `kubectl get nodes -l kubernetes.io/os=windows`.
- **ImagePullBackOff / ErrImagePull**: the node role lacks ECR read permission, the tag is wrong, or the image's OS version does not match the node.
- **CrashLoopBackOff or failing probes**: `kubectl logs`, check `DB_CONNECTION_STRING` in the Secret, and that `/health` answers; raise `initialDelaySeconds`.
- **Database errors on pages**: the security group of the database must allow the node's subnet; check the connection string.
- **Service has no endpoints**: `kubectl get endpoints -n mono-cs-mqqsl-db-1`; the pods are not ready or the selector `app: mono-cs-mqqsl-db-1` differs.
- **Ingress has no address**: the AWS Load Balancer Controller is missing or lacks IAM permissions; `kubectl describe ingress`, and check the subnet tags.

### Scaling and management

- Scale: `kubectl scale deployment/mono-cs-mqqsl-db-1 -n mono-cs-mqqsl-db-1 --replicas=4`.
- HPA: `kubectl autoscale deployment mono-cs-mqqsl-db-1 -n mono-cs-mqqsl-db-1 --cpu-percent=70 --min=2 --max=10` (needs the metrics server). The Windows node group must scale too (Cluster Autoscaler or Karpenter).
- Rolling update: push a new tag, then `kubectl set image deployment/mono-cs-mqqsl-db-1 mono-cs-mqqsl-db-1=<new image> -n mono-cs-mqqsl-db-1`.
- Rollback: `kubectl rollout undo deployment/mono-cs-mqqsl-db-1 -n mono-cs-mqqsl-db-1`; history with `kubectl rollout history`.
- The application keeps no session state in a shared store: the MVC pages here are stateless, but anything added using in-process session must move to a distributed cache before scaling out.

## 6. Security considerations and best practices

- Credentials (the connection string) are in a Kubernetes Secret only; never in an image, a manifest or the repository. Prefer AWS Secrets Manager with the External Secrets Operator, or Sealed Secrets, for production.
- Use a database account with least privilege. Entity Framework migrations/initializers (`DropCreateDatabaseIfModelChanges` in `SchoolInitializer`) need schema rights; review them before pointing at a production database.
- Terminate TLS at the ALB (add `alb.ingress.kubernetes.io/certificate-arn` and a 443 listener); restrict ingress with security groups.
- Scan the image in ECR; Windows base images need regular patching, so rebuild often.
- `Web.config` has `compilation debug="true"`; the release publish uses the `Web.Release.config` transform only when applied by the publish process, so verify debug is off in production.

## 7. .NET notes

- Runtime: .NET Framework 4.7 application running on the 4.7.2 runtime in IIS (integrated pipeline). Kestrel, `ASPNETCORE_*` variables and the .NET (Core) garbage-collector settings do not apply. Garbage-collector behaviour is tuned with `<gcServer>`/`<gcConcurrent>` in `Web.config` `runtime` section and the IIS application pool limits; the container memory limit is 1Gi.
- Monitoring: Application Insights (`Microsoft.ApplicationInsights.Web` 2.2.0) is referenced; set `InstrumentationKey` in `ApplicationInsights.config` to enable it. CloudWatch Container Insights can collect IIS logs from the `app-logs` volume path `C:\inetpub\logs`.
- Security headers, HTTPS redirection, authentication/authorization, CORS and data protection are not configured by the application; add them in `Web.config` (`system.webServer/httpProtocol/customHeaders`, URL Rewrite) or at the ALB. Machine keys must be shared across replicas if forms authentication or ViewState protection is added.
- Migration to ASP.NET Core on Linux (blockers `cz-dotnet-1023` and `cz-dotnet-1025`) was not done: it needs a rewrite of the application and a change of target framework, which are outside this job. When done, the Dockerfile can be replaced by a Linux one with `mcr.microsoft.com/dotnet/aspnet:8.0`.
