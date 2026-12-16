# Guia de despliegue de mssqll-mono en AWS EKS

Aplicacion ASP.NET MVC 5 (ContosoUniversity) sobre .NET Framework 4.7, con Entity Framework 6, alojada en IIS dentro de un contenedor **Windows**.

## 1. Prerrequisitos y requisitos del sistema

- Docker con **contenedores Windows** (Docker Desktop en modo Windows o Docker en Windows Server). Un contenedor Windows solo se construye y ejecuta en un host Windows.
- La version del sistema operativo del host (y de los nodos de EKS) debe ser compatible con la imagen. La etapa de compilacion usa `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2022` (Windows Server 2022, LTSC 2022). La etapa de ejecucion usa la imagen base indicada, `mcr.microsoft.com/dotnet/framework/runtime:4.7.2`. Use nodos y host cuya version de Windows coincida con la de la imagen que Docker descargue (aislamiento por proceso) o ejecute con Hyper-V.
- Licencias: las imagenes de contenedor de Windows Server se rigen por la licencia de Microsoft para contenedores de Windows; los nodos Windows de EKS incluyen la licencia de Windows Server en su precio.
- AWS CLI v2, `kubectl`, `eksctl` y Docker.
- Permisos de IAM: acciones de ECR sobre el repositorio (GetAuthorizationToken, CreateRepository, DescribeRepositories, PutImage, InitiateLayerUpload, UploadLayerPart, CompleteLayerUpload, BatchCheckLayerAvailability), `eks:DescribeCluster` y acceso al cluster mediante el ConfigMap aws-auth o una access entry de EKS.
- Una base de datos SQL Server accesible desde el cluster (se proporciona por separado; no forma parte de estos archivos).

## 2. Hallazgos del analisis

- Proyecto: `ContosoUniversity/ContosoUniversity.csproj`, TargetFrameworkVersion v4.7, aplicacion web compilada con MSBuild.
- Arranque: `Global.asax` y `Global.asax.cs` (IIS).
- Puerto: 80 (imagen Windows con IIS).
- Endpoint de salud: la aplicacion **no tiene** ninguno y no se anadio. Las sondas usan `tcpSocket` en el puerto 80.
- Base de datos: Entity Framework 6; `Web.config` no define cadena de conexion y usa LocalDB (`mssqllocaldb`), que no existe en el contenedor.
- Application Insights: `ApplicationInsights.config` no trae clave; el SDK admite la variable `APPINSIGHTS_INSTRUMENTATIONKEY`.

## 3. Desarrollo local con Docker Compose

```bash
export APPINSIGHTS_INSTRUMENTATIONKEY="<clave>"
export DB_CONNECTION_STRING="<cadena de conexion a SQL Server>"
docker compose up --build
```

La aplicacion queda en http://localhost:8080. El archivo `docker-compose.yml` define un unico servicio, `mssqll-mono`, con los volumenes `mssqll-mono-config` (`C:\config`) y `mssqll-mono-data` (`C:\data`). Las credenciales se toman del entorno del shell y nunca se escriben en el archivo. No incluye base de datos: SQL Server se alcanza por su cadena de conexion.

## 4. Construir y publicar la imagen

Desde la raiz del repositorio:

```bash
./scripts/build-push.sh        # Linux o macOS (Docker en modo Windows en el host de construccion)
scripts\build-push.bat         # Windows
```

Los scripts piden el registro (1. AWS ECR, 2. Docker Hub), despues solo los datos del elegido y por ultimo `IMAGE_TAG` (vacio equivale a `latest`). Con ECR inician sesion con `aws ecr get-login-password`, crean el repositorio si no existe y suben la imagen. El resultado es la URI completa que pide el script de despliegue.

### Dockerfile

- Etapa `build`: SDK de .NET Framework 4.8 sobre Windows Server 2022; copia primero `.sln`, `.csproj` y `packages.config`, ejecuta `nuget restore`, copia el codigo y publica una sola vez con MSBuild (`DeployOnBuild`, `WebPublishMethod=FileSystem`) en `C:\app\publish`. Al ser .NET Framework no existe `dotnet publish`.
- Etapa final: `FROM mcr.microsoft.com/dotnet/framework/runtime:4.7.2`. Esta imagen no incluye IIS, por lo que se habilitan IIS y ASP.NET 4.x con PowerShell y se anade ServiceMonitor como proceso de entrada que mantiene vivo `w3svc`. La aplicacion se copia a `C:\inetpub\wwwroot`. Puerto 80. Sin `HEALTHCHECK`.

## 5. Configuracion y variables de entorno

- `APPINSIGHTS_INSTRUMENTATIONKEY`: clave de Application Insights (la lee el SDK). En EKS viene del Secret `mssqll-mono-secrets`.
- `DB_CONNECTION_STRING`: cadena de conexion a SQL Server. En EKS viene del Secret `mssqll-mono-secrets`.

**Importante:** el codigo actual lee la conexion a la base de datos solo de `Web.config` y no lee `DB_CONNECTION_STRING`. Antes de desplegar hay que proporcionar la cadena de conexion `ContosoUniversity.DAL.SchoolContext` (por ejemplo con un `Web.config` transformado) o adaptar la aplicacion; este trabajo no modifica el codigo. Con LocalDB por defecto la aplicacion no arrancara en el contenedor.

## 6. Seguridad y buenas practicas

- Las credenciales viven en un Secret de Kubernetes (`mssqll-mono-secrets`), creado por `deploy-image.sh` con `kubectl create secret generic` y `--dry-run=client -o yaml`; no se escriben en manifiestos ni en la imagen.
- Active el cifrado de Secrets de EKS con KMS y restrinja el acceso por RBAC.
- Use repositorios ECR con escaneo de imagenes y politicas de ciclo de vida; publique tags inmutables en lugar de `latest`.
- Ponga HTTPS en el ALB con un certificado de ACM (`alb.ingress.kubernetes.io/certificate-arn` y `listen-ports`).
- La base de datos debe estar en una red privada y permitir solo el trafico de los nodos del cluster.
- `Web.config` tiene `debug="true"`; para produccion conviene `debug="false"` (no se modifico).
- Actualice con regularidad las imagenes base de Windows para recibir parches.

## 7. Despliegue en Kubernetes sobre AWS EKS

### 7.1 Cluster y kubectl

EKS necesita un **grupo de nodos Windows**: los contenedores Windows solo corren en nodos Windows, y el plano de control y CoreDNS siguen en nodos Linux.

```bash
eksctl create cluster --name mi-cluster --region us-east-1 --nodegroup-name linux --nodes 2
eksctl create nodegroup --cluster mi-cluster --region us-east-1 --name windows \
  --node-ami-family WindowsServer2022CoreContainer --nodes 2 --node-type m5.xlarge
aws eks update-kubeconfig --region us-east-1 --name mi-cluster
kubectl get nodes -L kubernetes.io/os
```

Instale tambien el AWS Load Balancer Controller (Helm) para que el Ingress `alb` cree el balanceador.

### 7.2 Despliegue con el script

```bash
./scripts/deploy-image.sh      # o scripts\deploy-image.bat en Windows
```

El script pide la region, el nombre del cluster, la URI de la imagen y los valores de las variables (las credenciales sin eco). Despues configura kubectl con `aws eks update-kubeconfig --region $AWS_REGION --name $CLUSTER_NAME`, comprueba `kubectl cluster-info`, aplica `namespace.yaml`, crea el Secret, sustituye los marcadores (`{{IMAGE_URI}}`, `{{NAMESPACE}}`), aplica `deployment.yaml`, `service.yaml` e `ingress.yaml`, espera con `kubectl rollout status deployment/mssqll-mono -n mssqll-mono`, muestra `kubectl get pods,svc,ingress -n mssqll-mono` y la URL del ingress. Restaura `deployment.yaml` al terminar para conservar los marcadores.

### 7.3 Manifiestos

- `kubernetes/namespace.yaml`: Namespace `mssqll-mono` con la etiqueta `name: mssqll-mono`.
- `kubernetes/deployment.yaml`: 2 replicas, `nodeSelector` `kubernetes.io/os: windows`, imagen `"{{IMAGE_URI}}"`, puerto 80, variables desde el Secret `mssqll-mono-secrets`, requests 250m de CPU y 512Mi, limits 500m de CPU y 1Gi, sondas `tcpSocket` al puerto 80 con retardos largos por el arranque lento de IIS en Windows.
- `kubernetes/service.yaml`: `mssqll-mono-service`, ClusterIP, puerto 80 al 80, selector `app: mssqll-mono`.
- `kubernetes/ingress.yaml`: `mssqll-mono-ingress` con `kubernetes.io/ingress.class: alb` y `alb.ingress.kubernetes.io/scheme: internet-facing`, host `mssqll-mono.example.com`, ruta `/` Prefix hacia el servicio.

### 7.4 Limites de los contenedores Windows en Kubernetes

- Solo corren en nodos Windows; la imagen y el nodo deben tener versiones de Windows compatibles.
- Las imagenes son grandes (varios GB): el primer arranque del pod es lento.
- Los limites de CPU y memoria se aplican, pero no hay modo privilegiado ni `runAsUser` de Linux, y algunas funciones de red (por ejemplo NetworkPolicy) dependen del CNI.
- Los contenedores Windows no se pueden mezclar con los de Linux en un mismo pod.

## 8. Solucion de problemas en EKS

**Pods**
- `kubectl get pods -n mssqll-mono`, `kubectl describe pod <pod> -n mssqll-mono`, `kubectl logs <pod> -n mssqll-mono`.
- `Pending`: no hay nodos Windows o faltan recursos; revise `kubectl get nodes -L kubernetes.io/os`.
- `ImagePullBackOff`: URI incorrecta o el rol de los nodos no puede leer ECR (politica `AmazonEC2ContainerRegistryReadOnly`).
- `CrashLoopBackOff` o sonda fallida: la aplicacion no conecta con la base de datos (seccion 5); aumente `initialDelaySeconds`.
- Error de version del sistema operativo: la imagen no es compatible con el Windows del nodo.

**Servicio**
- `kubectl get endpoints mssqll-mono-service -n mssqll-mono` debe listar IP de pods; si esta vacio, revise las etiquetas y la sonda de readiness.
- Prueba interna: `kubectl port-forward svc/mssqll-mono-service 8080:80 -n mssqll-mono`.

**Ingress**
- Sin direccion: confirme que el AWS Load Balancer Controller esta instalado (`kubectl get pods -n kube-system`) y revise `kubectl describe ingress mssqll-mono-ingress -n mssqll-mono`.
- Las subredes sin la etiqueta `kubernetes.io/role/elb` (publicas) impiden crear el ALB.
- Targets del ALB unhealthy: la ruta de salud es `/`; ajuste `alb.ingress.kubernetes.io/healthcheck-path` si `/` redirige o depende de la base de datos.
- El host `mssqll-mono.example.com` debe apuntar por DNS (CNAME) al ALB.

## 9. Escalado y administracion

```bash
kubectl scale deployment/mssqll-mono -n mssqll-mono --replicas=4
kubectl autoscale deployment mssqll-mono -n mssqll-mono --cpu-percent=70 --min=2 --max=6   # HPA, requiere metrics-server
kubectl set image deployment/mssqll-mono mssqll-mono=<nueva-URI> -n mssqll-mono            # actualizacion progresiva
kubectl rollout status deployment/mssqll-mono -n mssqll-mono
kubectl rollout history deployment/mssqll-mono -n mssqll-mono
kubectl rollout undo deployment/mssqll-mono -n mssqll-mono                                 # rollback
eksctl scale nodegroup --cluster mi-cluster --name windows --nodes 3 --region us-east-1
```

Para la capacidad del cluster use Cluster Autoscaler o Karpenter sobre el grupo de nodos Windows. La estrategia por defecto, RollingUpdate, mantiene disponible la aplicacion durante las actualizaciones.

## 10. Notas sobre .NET Framework

- La aplicacion es .NET Framework 4.7; compila con MSBuild y se ejecuta en IIS con ASP.NET 4.x. No hay `global.json` ni `dotnet publish`.
- Las migraciones de Entity Framework (`Migrations/`) y `SchoolInitializer` se ejecutan contra la base de datos configurada.
- `.dockerignore` excluye `bin/`, `obj/`, `.git/`, `*.md`, `.vs/`, `.vscode/`, `*.user`, `*.suo`, `.DS_Store` y `launchSettings.json`.
- En ECS Fargate (no usado aqui) la definicion de tarea requeriria `runtimePlatform` con `WINDOWS_SERVER_2022_CORE`, `X86_64`, y al menos 1024 de CPU.
