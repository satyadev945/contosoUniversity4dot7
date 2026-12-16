# Guía de despliegue de mono-op-msql en AWS EKS

Aplicación: **mono-op-msql** (ContosoUniversity), ASP.NET MVC 5 sobre .NET Framework 4.7 con Entity Framework 6 y SQL Server, compilada con MSBuild y ejecutada en IIS dentro de un contenedor de **Windows**.

## 1. Requisitos previos y requisitos del sistema

- Docker con soporte de **contenedores de Windows** (Docker Desktop en modo Windows o Docker en Windows Server) para construir la imagen. No se puede construir con contenedores de Linux.
- AWS CLI v2 configurada (`aws configure`), kubectl y eksctl.
- Permisos IAM: `ecr:*` sobre el repositorio (GetAuthorizationToken, CreateRepository, DescribeRepositories, PutImage y subida de capas), `eks:DescribeCluster`, `eks:ListClusters` y permisos para crear clústeres y grupos de nodos con eksctl (CloudFormation, EC2, IAM).
- Una instancia de SQL Server externa y accesible desde el clúster.
- Un clúster EKS con **al menos un grupo de nodos Windows** y el AWS Load Balancer Controller instalado.

Notas sobre la imagen:

- Etapa de compilación: `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019`. Etapa de ejecución: `mcr.microsoft.com/dotnet/framework/runtime:4.7.2` (imagen base del trabajo, Windows Server Core **LTSC 2019**). No existe una variante LTSC 2022 de esa etiqueta, por eso se usa LTSC 2019.
- La imagen `runtime` no incluye IIS ni ASP.NET: el Dockerfile instala las características `Web-Server` y `Web-Asp-Net45` y añade `ServiceMonitor.exe` para mantener `w3svc` en primer plano.
- **La versión del sistema operativo del nodo Windows debe coincidir con la de la imagen** (Windows Server 2019). Use nodos EKS con la AMI `WINDOWS_CORE_2019_x86_64` (o `WINDOWS_FULL_2019_x86_64`).
- **Licencias**: las imágenes de contenedor de Windows Server están sujetas a la licencia de Microsoft para Windows Server; revise los términos antes de redistribuirlas.

## 2. Configuración local con Docker Compose

`docker-compose.yml` define un único servicio, `mono-op-msql`, en el puerto 80 del contenedor (8080 en el host). La base de datos no forma parte del compose.

```bash
export SCHOOLCONTEXT_CONNECTION_STRING='Data Source=mi-servidor;Initial Catalog=ContosoUniversity;User ID=usuario;Password=...'
# opcional
export APPINSIGHTS_INSTRUMENTATIONKEY=...
docker compose up --build
```

La aplicación queda en `http://localhost:8080`. El volumen `iis-logs` guarda los registros de IIS. En PowerShell defina la variable con el comando `Set-Item` sobre `Env:SCHOOLCONTEXT_CONNECTION_STRING`.

## 3. Construcción y publicación de la imagen

Desde la raíz del repositorio:

```bash
./scripts/build-push.sh        # Linux/macOS o Git Bash
scripts\build-push.bat         # Windows
```

Los scripts preguntan el registro (1 = AWS ECR, 2 = Docker Hub), los datos del registro elegido y `IMAGE_TAG` (vacío = `latest`). Construyen con `docker build -f Dockerfile -t <registro>/<repo>:<tag> .`, inician sesión (`aws ecr get-login-password` canalizado a `docker login`), crean el repositorio ECR si no existe y publican la imagen. Al final muestran la URI completa que se usará en el despliegue.

## 4. Despliegue en AWS EKS

### 4.1 Creación del clúster y configuración de kubectl

```bash
eksctl create cluster --name mi-cluster --region us-east-1 --nodegroup-name linux --nodes 2
eksctl create nodegroup --cluster mi-cluster --region us-east-1 --name windows-2019 --node-ami-family WindowsServer2019CoreContainer --nodes 2 --node-type t3.large
aws eks update-kubeconfig --region us-east-1 --name mi-cluster
```

Después compruebe el acceso al clúster con el comando de información del clúster de kubectl. Instale también el AWS Load Balancer Controller, necesario para el Ingress de tipo `alb`.

### 4.2 Despliegue con el script

```bash
./scripts/deploy-image.sh
```

En Windows use el script con extensión bat de la misma carpeta. El script pide la región, el nombre del clúster y la URI de la imagen, el valor de `APPINSIGHTS_INSTRUMENTATIONKEY` (opcional) y la cadena de conexión `SCHOOLCONTEXT_CONNECTION_STRING` sin eco. Después: configura kubectl con `aws eks update-kubeconfig`, aplica el namespace, crea el Secret `mono-op-msql-secrets`, sustituye los marcadores de posición de la imagen, el namespace y la clave de Application Insights, aplica deployment, service e ingress, espera el rollout del Deployment `mono-op-msql`, muestra los pods, servicios e ingress del namespace y la URL del ALB. La versión de shell restaura la plantilla de `deployment.yaml` al terminar; la versión bat genera un archivo temporal y no modifica la plantilla.

### 4.3 Manifiestos de Kubernetes

- Namespace: objeto `mono-op-msql` con la etiqueta `name: mono-op-msql`.
- Deployment: `mono-op-msql` con 2 réplicas, un selector de nodos para Windows, la imagen como marcador de posición entre comillas, puerto 80, variables de entorno (la cadena de conexión viene del Secret `mono-op-msql-secrets`, clave `schoolcontext-connection-string`), recursos (requests 250m y 512Mi, limits 500m y 1Gi) y sondas tcpSocket al puerto 80 con retardos largos por el arranque de IIS en Windows.
- Service: `mono-op-msql-service`, tipo ClusterIP, puerto 80 hacia el 80/TCP, selector `app: mono-op-msql`.
- Ingress: `mono-op-msql-ingress` con las anotaciones del AWS Load Balancer Controller (clase `alb` y esquema `internet-facing`, además de `target-type: ip`), host `mono-op-msql.example.com`, ruta `/` (Prefix) hacia el servicio en el puerto 80. Cambie el host por su dominio real y apunte su DNS al ALB.

### 4.4 Límites de los contenedores de Windows en Kubernetes

- Solo se ejecutan en nodos Windows, por eso el Deployment lleva el selector de nodos `kubernetes.io/os: windows`.
- No hay modo privilegiado como en Linux; las imágenes son grandes (varios GB) y tardan en descargarse y arrancar.
- Los límites de CPU y memoria se aplican de forma distinta y los mínimos son mayores que en Linux; si el pod no arranca con 1Gi, aumente el límite.
- La versión del SO del nodo debe coincidir con la de la imagen (LTSC 2019).
- Los complementos del clúster siguen en nodos Linux, por lo que el clúster necesita también un grupo de nodos Linux.

## 5. Solución de problemas

### Pods
- `Pending`: no hay nodos Windows con capacidad o el selector de nodos no coincide. Revise con `kubectl get nodes -l kubernetes.io/os=windows` y `kubectl describe pod -n mono-op-msql <pod>`.
- `ImagePullBackOff`: la URI es incorrecta, el repositorio ECR no existe o el rol de los nodos no tiene permisos de lectura de ECR.
- `CrashLoopBackOff` o sondas fallidas: consulte `kubectl logs -n mono-op-msql deployment/mono-op-msql`. El arranque de IIS puede superar el retardo inicial de las sondas; aumente `initialDelaySeconds`.
- Error de versión de Windows ("hcsshim" o "the container operating system does not match the host"): el nodo no es Windows Server 2019.
- La aplicación responde con error de base de datos: compruebe el Secret `mono-op-msql-secrets` y que SQL Server sea alcanzable desde la VPC.

### Servicio
- Compruebe los endpoints con `kubectl get endpoints -n mono-op-msql`. Si está vacío, el selector `app: mono-op-msql` no coincide o los pods no están Ready.

### Ingress y ALB
- Sin dirección en el Ingress: el AWS Load Balancer Controller no está instalado o sus permisos IAM son insuficientes. Revise los logs del controlador en el namespace del sistema.
- 502 o 504: los pods no están Ready o los grupos de seguridad no permiten el tráfico del ALB al puerto 80 de los pods.
- El host `mono-op-msql.example.com` debe resolver al ALB mediante un registro DNS.

### EKS
- Error de autenticación de kubectl: ejecute de nuevo `aws eks update-kubeconfig`, confirme la identidad con `aws sts get-caller-identity` y que su usuario o rol esté autorizado en el clúster (access entries o aws-auth).
- Los nodos Windows no se unen: revise el soporte de Windows del clúster y la AMI del grupo de nodos.

## 6. Escalado y gestión

```bash
kubectl scale deployment/mono-op-msql -n mono-op-msql --replicas=4
kubectl autoscale deployment mono-op-msql -n mono-op-msql --cpu-percent=70 --min=2 --max=6
kubectl set image deployment/mono-op-msql mono-op-msql=<nueva-uri> -n mono-op-msql
kubectl rollout status deployment/mono-op-msql -n mono-op-msql
kubectl rollout undo deployment/mono-op-msql -n mono-op-msql
kubectl rollout history deployment/mono-op-msql -n mono-op-msql
```

- HPA: requiere el metrics-server; el escalado depende de las solicitudes de CPU (250m).
- Actualizaciones continuas: el Deployment usa la estrategia RollingUpdate por defecto.
- Rollback: con `kubectl rollout undo` vuelve a la revisión anterior.
- Escalado de nodos: use `eksctl scale nodegroup` en el grupo de Windows o el Cluster Autoscaler o Karpenter.

## 7. Configuración y variables de entorno

| Variable | Uso | Tratamiento |
|---|---|---|
| `SCHOOLCONTEXT_CONNECTION_STRING` | Cadena de conexión de SQL Server; al arrancar el contenedor se escribe como cadena `SchoolContext` en Web.config | Credencial: Secret `mono-op-msql-secrets`, clave `schoolcontext-connection-string`; en compose se toma del shell |
| `APPINSIGHTS_INSTRUMENTATIONKEY` | Clave de Application Insights (opcional) | Marcador de posición en el Deployment |

La aplicación original no lee variables de entorno: usa la convención de Entity Framework (nombre de contexto `SchoolContext`) y, sin cadena de conexión, LocalDB, que no existe en el contenedor. Por eso la imagen incluye un pequeño paso de arranque (en el ENTRYPOINT, sin tocar el código) que escribe la cadena en Web.config. La base de datos (SQL Server) es un servicio externo; no se incluye en estos archivos.

## 8. Seguridad y buenas prácticas

- La cadena de conexión solo se guarda en un Kubernetes Secret creado por el script, nunca en los manifiestos, la imagen ni el repositorio.
- Use ECR con escaneo de imágenes y permisos IAM de mínimo privilegio; use IRSA para los pods que lo necesiten.
- Restrinja el acceso a SQL Server con grupos de seguridad y active TLS en la conexión.
- Añada HTTPS al ALB con un certificado de ACM (anotaciones `certificate-arn` y `listen-ports`).
- Web.config se publica con `debug="true"`; para producción use una transformación de compilación Release.
- Mantenga actualizada la imagen base y reconstruya con regularidad.

## 9. Notas de .NET Framework

- Proyecto: ASP.NET MVC 5 sobre .NET Framework 4.7 con Entity Framework 6.1.3 (ContosoUniversity), compilado con MSBuild y NuGet.
- Etapa de compilación: `mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019`; se ejecuta `nuget restore` y una sola publicación con MSBuild hacia `C:/publish`.
- Etapa de ejecución: `mcr.microsoft.com/dotnet/framework/runtime:4.7.2` (base exigida por el trabajo). Esa imagen no incluye IIS ni ASP.NET, así que el Dockerfile instala IIS y ASP.NET 4.5 como características de Windows y usa ServiceMonitor (descargado en la compilación) para ejecutar IIS en primer plano. Esa imagen existe para Windows Server 2016 y 2019, no para LTSC 2022, por eso todo el build usa LTSC 2019.
- El host o nodo debe tener la misma versión de Windows Server que la imagen (2019) para el aislamiento por proceso; con otra versión use aislamiento Hyper-V (solo Docker local).
- Licencias: las imágenes de contenedor de Windows Server están sujetas a la licencia de Windows Server; el host debe estar licenciado.
- Puerto: IIS escucha en el 80 (imagen Windows). No hay HEALTHCHECK en la imagen.
- Endpoint de salud: la aplicación no tiene ninguno y no se añadió. Las sondas de Kubernetes son tcpSocket al puerto 80.
- El proyecto necesita Windows para construirse: ejecute el build en un host Docker con contenedores de Windows.
