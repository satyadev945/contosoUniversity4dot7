# ContosoUniversity deployment guide (AWS EKS, Windows containers)

ContosoUniversity is an ASP.NET MVC 5 application on .NET Framework 4.7 (System.Web, Entity Framework 6, Application Insights). It runs in IIS, so it is containerized as a **Windows container**.

## 1. Prerequisites and system requirements

- A Windows Server 2022 (or Windows 11 / 10 matching build) Docker host with Docker switched to **Windows containers**, to build the image. Build machines need about 40 GB of free disk space: Windows base images are several GB.
- The image targets **Windows Server LTSC 2022**: the build stage is `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2022`; the runtime stage is `mcr.microsoft.com/dotnet/framework/runtime:4.7.2` (the job's base image), to which the Dockerfile adds IIS, ASP.NET 4.x and ServiceMonitor. **The host OS build must match the image's Windows Server version** (process isolation), or Hyper-V isolation must be used.
- **Licensing**: Windows Server container images are covered by the Windows Server licence of the host; check the Microsoft licence terms for your nodes and registry.
- AWS CLI v2, kubectl, eksctl, and an AWS account.
- IAM permissions: `ecr:*` on the repository (create, push), `eks:DescribeCluster`, `eks:ListClusters`, and a mapping of your IAM identity in the cluster (`aws-auth` ConfigMap or EKS access entries) with rights to the `contosouniversity` namespace.

## 2. Local setup with Docker Compose

```
set APPINSIGHTS_INSTRUMENTATIONKEY=<your key>      (PowerShell: $env:APPINSIGHTS_INSTRUMENTATIONKEY="<your key>")
docker compose up --build
```

The application listens on port 80 of the container (mapped to host port 80); the health endpoint is `http://localhost/health`. `docker-compose.yml` has one service, `contosouniversity`: it sets `ASPNETCORE_ENVIRONMENT=Production` and takes the Application Insights key from your shell (never written in the file). Volumes: `./logs` for `C:\inetpub\logs`, `./config` for `C:\config`. No database is part of the compose file.

## 3. Build and push

From the repository root, on the Windows host:

- `scripts/build-push.sh` (Git Bash / WSL with Docker) or `scripts\build-push.bat`.
- Choose 1 (AWS ECR) or 2 (Docker Hub), enter the registry details and the image tag (empty means `latest`). The script builds with `docker build -f Dockerfile -t <registry>/<repo>:<tag> .`, logs in (for ECR: `aws ecr get-login-password ... | docker login --username AWS --password-stdin`), creates the ECR repository when missing and pushes.
- The printed image URI is the input of the deploy script.

## 4. The Dockerfile

- Build stage: `nuget restore` on the solution (project file and `packages.config` copied first for layer caching), then `msbuild ... /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:publishUrl=C:\publish`. The project targets .NET Framework 4.7; if the SDK image lacks the 4.7 reference assemblies, install the 4.7 targeting pack in the build stage (not verified here).
- `*.pdb` files and `Web.Debug.config` / `Web.Release.config` are removed from the published folder; only the published files reach the final image (no source, no packages folder). `.dockerignore` keeps `bin/`, `obj/`, `.git/`, `*.md`, `.vs/` and so on out of the build context.
- Runtime stage: IIS (`Web-Server`), `NET-Framework-45-ASPNET` and `Web-Asp-Net45` are installed, and the published site is copied to `C:\inetpub\wwwroot`. `ServiceMonitor.exe w3svc` is the entry point: it keeps the container running, forwards environment variables to the IIS application pool and stops IIS cleanly on a shutdown signal (graceful termination). The ServiceMonitor download is not checksum-verified; pin a checksum in your own pipeline if required.
- There is no `HEALTHCHECK` instruction: Kubernetes probes `/health`. Windows containers run as `ContainerAdministrator`; there is no non-root option for IIS images. `ASPNETCORE_ENVIRONMENT=Production` is set for consistency; the .NET Framework application itself does not read it.

## 5. Health endpoint

The application had none; `HealthController` (`Controllers/HealthController.cs`) was added: `GET /health` returns `{"status":"Healthy"}` through the default MVC route. It does not query the database, so it answers as soon as IIS has loaded the application. The Kubernetes probes and the ALB health check use it.

## 6. Configuration management and environment variables

| Variable | Use | Where it comes from |
|---|---|---|
| `ASPNETCORE_ENVIRONMENT` | `Production` (informational) | Dockerfile, compose, deployment.yaml |
| `APPINSIGHTS_INSTRUMENTATIONKEY` | Application Insights key | Kubernetes Secret `contosouniversity-secrets` (key `APPINSIGHTS_INSTRUMENTATIONKEY`); in compose from your shell |

**Database**: the application uses Entity Framework 6 with the default LocalDB connection factory (`Web.config`, `entityFramework` section), and has no `SchoolContext` connection string. LocalDB does not exist in the container, so before the application can reach SQL Server (for example Amazon RDS for SQL Server) a `connectionStrings` entry named `SchoolContext` must be provided (in `Web.config`, or applied by your release process). This is a code/configuration change that was out of scope here (see the transformation report), and the connection string, which holds a password, belongs in a Kubernetes Secret.

## 7. EKS prerequisites, cluster setup and kubectl configuration

Windows containers on EKS need a **Windows managed node group** next to the (required) Linux nodes, and Windows support enabled on the cluster:

```
eksctl create cluster --name <cluster> --region <region> --managed --nodes 2
eksctl utils install-vpc-controllers --cluster <cluster> --region <region> --approve   # older clusters; Windows IPAM is on by default in recent EKS
eksctl create nodegroup --cluster <cluster> --region <region> --name win-ng --node-ami-family WindowsServer2022CoreContainer --nodes 2 --node-type m5.xlarge
```

Install the **AWS Load Balancer Controller** (needed for the `alb` ingress; its pods run on the Linux nodes). Then configure kubectl:

```
aws eks update-kubeconfig --region <region> --name <cluster>
kubectl cluster-info
```

Limits of Windows containers on Kubernetes: Windows nodes only (the pod needs `nodeSelector kubernetes.io/os: windows`), large images and slow pulls and start-up (hence long probe delays), no privileged containers, no Linux-only features, Windows node OS version must match the image, higher resource use than Linux, and a Windows node pool that must be created and paid for.

## 8. Deploy to EKS

Run `scripts/deploy-image.sh` (or `.bat`). It asks for the AWS region, the cluster name, the image URI and the Application Insights key (hidden with `read -s` in the `.sh`), then: configures kubectl, checks `kubectl cluster-info`, applies the namespace, creates the Secret `contosouniversity-secrets` (`kubectl create secret generic ... --dry-run=client -o yaml | kubectl apply -f -`), replaces `{{IMAGE_URI}}` and `{{NAMESPACE}}` in `deployment.yaml` (restoring the template afterwards), applies deployment, service and ingress, waits for `kubectl rollout status deployment/contosouniversity -n contosouniversity`, prints `kubectl get pods,svc,ingress -n contosouniversity` and the ingress address.

Manifests (`kubernetes/`):

- `namespace.yaml`: namespace `contosouniversity`.
- `deployment.yaml`: 2 replicas, container `contosouniversity` on port 80, `nodeSelector kubernetes.io/os: windows`, requests 250m / 512Mi, limits 500m / 1Gi, liveness and readiness `httpGet /health` on port 80 (initial delays of 90 s and 60 s because IIS on Windows starts slowly), the key from the Secret. IIS plus ASP.NET may need more memory than the requested 512Mi; raise limits if pods are OOM-killed.
- `service.yaml`: `contosouniversity-service`, ClusterIP, port 80 to 80.
- `ingress.yaml`: `contosouniversity-ingress`, ALB annotations (`kubernetes.io/ingress.class: alb`, `alb.ingress.kubernetes.io/scheme: internet-facing`, target type `ip`, health check path `/health`), host `contosouniversity.example.com`, path `/` to the service on port 80. Change the host to your own domain.

Rollback after a failed deployment: `kubectl rollout undo deployment/contosouniversity -n contosouniversity`.

## 9. Troubleshooting

- **Pod Pending**: no Windows node matches, or insufficient resources. `kubectl describe pod`, check `kubectl get nodes -L kubernetes.io/os`.
- **ImagePullBackOff**: wrong image URI, ECR permissions on the node role, or the image's Windows build is different from the node's. Pulls of Windows images are slow; raise the rollout timeout.
- **CrashLoopBackOff / probe failures**: `kubectl logs` and `kubectl describe pod`; check the database configuration (section 6) and that `/health` answers.
- **Service issues**: `kubectl get endpoints -n contosouniversity`; the selector `app: contosouniversity` must match the pods.
- **Ingress problems**: the AWS Load Balancer Controller is installed and its logs show no errors; the ALB target group is healthy on `/health`; subnets are tagged for ELB; `kubectl describe ingress`.
- **EKS**: `aws eks update-kubeconfig` fails with access denied (IAM mapping), or Windows nodes are not Ready (VPC resource controller / Windows IPAM not enabled).

## 10. Scaling and management

- Manual scale: `kubectl scale deployment/contosouniversity -n contosouniversity --replicas=4`.
- HPA: `kubectl autoscale deployment contosouniversity -n contosouniversity --cpu-percent=70 --min=2 --max=10` (needs metrics-server).
- Rolling updates: deploy a new image tag with `kubectl set image deployment/contosouniversity contosouniversity=<new image> -n contosouniversity`; follow with `kubectl rollout status`; undo with `kubectl rollout undo`.
- Add Windows nodes with `eksctl scale nodegroup --cluster <cluster> --name win-ng --nodes <n>`; use Cluster Autoscaler or Karpenter for automatic node scaling.

## 11. Security considerations and best practices

- Credentials never go in the image, compose file or manifests: they come from the shell environment or the Kubernetes Secret. Prefer AWS Secrets Manager with the External Secrets Operator, and do not commit Secret manifests.
- Scan the images in ECR; rebuild regularly for Windows patches. Use private subnets for nodes and restrict the ALB with security groups; add an ACM certificate and an HTTPS listener (`alb.ingress.kubernetes.io/certificate-arn`, `listen-ports`).
- Use IAM roles for service accounts where AWS services are accessed (IRSA support on Windows nodes is limited; check the current EKS documentation).

## 12. .NET Framework notes

- Runtime settings: the application runs in the IIS application pool under .NET Framework 4.x. Tune `Web.config` (`httpRuntime`, `compilation debug="false"` for production: it is `true` in the shipped file) and the pool's settings; garbage-collector settings (`gcServer`, `gcConcurrent`) are set in `Web.config` / `runtime`. The container GC memory-limit environment variables of .NET Core do not exist in .NET Framework; size the pod limits instead. Kestrel does not apply (IIS hosts the application); the port is 80.
- Culture and timezone: the container defaults to UTC and the base image's culture; set `<globalization culture=...>` in `Web.config` if needed.
- Monitoring: Application Insights (`Microsoft.ApplicationInsights.Web` 2.2) with the key from `APPINSIGHTS_INSTRUMENTATIONKEY`; use CloudWatch Container Insights for pod metrics.
- Security: add HTTPS redirection (at the ALB or with a URL Rewrite rule), security headers (`<httpProtocol><customHeaders>`), `<authentication>`/`[Authorize]` where needed (the application has no authentication today), restrict CORS, and persist the machine key / data protection keys consistently across replicas (set the same `<machineKey>` in a Secret-backed config) since there are 2 replicas.
