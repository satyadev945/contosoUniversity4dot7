# Contenedor de Windows para mono-op-msql (ContosoUniversity: ASP.NET MVC 5, .NET Framework 4.7, Entity Framework 6)
# Etapa de compilacion: SDK de .NET Framework 4.8 sobre Windows Server Core LTSC 2019 (la misma familia que la imagen base de ejecucion 4.7.2)
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019 AS build
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR /src

# Primero los archivos de proyecto y de paquetes, para aprovechar la cache de nuget restore
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/
COPY ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln

# Despues el codigo fuente; una sola publicacion con MSBuild (compila y publica en C:/publish)
COPY ContosoUniversity/ ContosoUniversity/
RUN msbuild ContosoUniversity/ContosoUniversity.csproj /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:PublishUrl=C:/publish /p:DeleteExistingFiles=true

# Etapa de ejecucion: imagen base del trabajo (Windows Server Core, .NET Framework 4.7.2)
FROM mcr.microsoft.com/dotnet/framework/runtime:4.7.2
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]

# La imagen runtime no incluye IIS ni ASP.NET: se instalan como caracteristicas de Windows y se anade ServiceMonitor para mantener w3svc en primer plano
RUN Install-WindowsFeature Web-Server, Web-Asp-Net45, NET-Framework-45-ASPNET; Remove-Item -Recurse -Force C:/inetpub/wwwroot/*; Invoke-WebRequest -UseBasicParsing -Uri https://dotnetbinaries.blob.core.windows.net/servicemonitor/2.0.1.10/ServiceMonitor.exe -OutFile C:/ServiceMonitor.exe

WORKDIR /inetpub/wwwroot
COPY --from=build C:/publish/ ./

EXPOSE 80

# Si se define SCHOOLCONTEXT_CONNECTION_STRING se escribe como cadena de conexion "SchoolContext" en Web.config antes de arrancar IIS
ENTRYPOINT ["powershell", "-Command", "$p = 'C:/inetpub/wwwroot/Web.config'; if ($env:SCHOOLCONTEXT_CONNECTION_STRING) { $x = [xml](Get-Content -Raw $p); $cs = $x.CreateElement('connectionStrings'); $a = $x.CreateElement('add'); $a.SetAttribute('name', 'SchoolContext'); $a.SetAttribute('connectionString', $env:SCHOOLCONTEXT_CONNECTION_STRING); $a.SetAttribute('providerName', 'System.Data.SqlClient'); [void]$cs.AppendChild($a); [void]$x.configuration.InsertAfter($cs, $x.configuration.configSections); $x.Save($p) }; & C:/ServiceMonitor.exe w3svc"]
