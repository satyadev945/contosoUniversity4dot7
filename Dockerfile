# escape=`
# ContosoUniversity (dotnet-mssql-mono): ASP.NET MVC 5 on .NET Framework 4.7, hosted in IIS.
# Windows container. The runtime image is Windows Server Core LTSC 2019 (the Windows
# Server version the .NET Framework 4.7.2 ASP.NET image is published for); the container
# host (the EKS Windows node) must run a compatible Windows Server version.

# ---- Build stage: .NET Framework SDK (MSBuild, NuGet, web targets) ----
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019 AS build
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR /src

# Copy the solution and project files first so the NuGet restore layer is cached
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/
COPY ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln

# Copy the source and publish the web application to a folder
COPY ContosoUniversity/ ContosoUniversity/
RUN msbuild ContosoUniversity/ContosoUniversity.csproj /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:PublishUrl=C:\app\publish /p:DeleteExistingFiles=true

# ---- Runtime stage: IIS + ASP.NET 4.7.2 ----
FROM mcr.microsoft.com/dotnet/framework/aspnet:4.7.2
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR /inetpub/wwwroot

# IIS serves the application on port 80
EXPOSE 80

COPY --from=build /app/publish/ ./
