# escape=`
# ContosoUniversity: ASP.NET MVC 5 on .NET Framework 4.7 (System.Web, hosted by IIS), Windows container.
# Build stage: .NET Framework SDK on Windows Server LTSC 2022. Runtime stage: the job's base image,
# mcr.microsoft.com/dotnet/framework/runtime:4.7.2, with IIS and ASP.NET added (that image has neither).
# The Docker host must run the same Windows Server version (LTSC 2022) for process isolation.

FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2022 AS build
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR C:/src

# Restore the NuGet packages first (packages.config), so this layer is cached until the packages change
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln

# Copy the source and publish the web application to a folder
COPY ContosoUniversity/ ContosoUniversity/
RUN msbuild ContosoUniversity/ContosoUniversity.csproj /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:DeleteExistingFiles=true /p:publishUrl=C:\publish /m

# Keep source-free, symbol-free output: drop debug symbols and the config transforms
RUN Get-ChildItem -Path C:\publish -Recurse -Include *.pdb, Web.Debug.config, Web.Release.config | Remove-Item -Force

FROM mcr.microsoft.com/dotnet/framework/runtime:4.7.2 AS final
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]

# IIS and ASP.NET 4.x, and ServiceMonitor, which keeps the container alive while the w3svc service runs,
# passes the container's environment variables on to the application pool and stops IIS on a shutdown signal
RUN Add-WindowsFeature Web-Server, NET-Framework-45-ASPNET, Web-Asp-Net45; `
    Remove-Item -Recurse -Force C:\inetpub\wwwroot\*; `
    Invoke-WebRequest -UseBasicParsing -Uri https://dotnetbinaries.blob.core.windows.net/servicemonitor/2.0.1.10/ServiceMonitor.exe -OutFile C:\ServiceMonitor.exe

ENV ASPNETCORE_ENVIRONMENT=Production

WORKDIR C:/inetpub/wwwroot
COPY --from=build C:/publish/ ./

EXPOSE 80
ENTRYPOINT ["C:\\ServiceMonitor.exe", "w3svc"]
