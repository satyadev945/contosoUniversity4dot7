# Imagen Windows para mssqll-mono: ASP.NET MVC 5 sobre .NET Framework 4.7, alojado en IIS

# Etapa de compilacion: SDK de .NET Framework 4.8 sobre Windows Server 2022 (LTSC 2022)
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2022 AS build
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR /src

# Primero los archivos de proyecto y de paquetes para aprovechar la cache de restauracion
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/
COPY ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln

# Despues el codigo fuente y una unica publicacion con MSBuild (salida en C:\app\publish)
COPY . .
RUN msbuild ContosoUniversity/ContosoUniversity.csproj /m /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:DeleteExistingFiles=true /p:PublishUrl=C:\app\publish

# Etapa de ejecucion: imagen base del trabajo, con IIS y ASP.NET anadidos
FROM mcr.microsoft.com/dotnet/framework/runtime:4.7.2
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]

# La imagen runtime no incluye IIS: se habilitan IIS, ASP.NET 4.x y ServiceMonitor (mantiene vivo w3svc)
RUN Add-WindowsFeature Web-Server, NET-Framework-45-ASPNET, Web-Asp-Net45; \
    Remove-Item -Recurse -Force C:\inetpub\wwwroot\*; \
    Invoke-WebRequest -UseBasicParsing -Uri https://dotnetbinaries.blob.core.windows.net/servicemonitor/2.0.1.10/ServiceMonitor.exe -OutFile C:\ServiceMonitor.exe

WORKDIR /inetpub/wwwroot
COPY --from=build /app/publish/ ./

EXPOSE 80

ENTRYPOINT ["C:\\ServiceMonitor.exe", "w3svc"]
