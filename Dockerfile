# escape=`
# Windows container for the ContosoUniversity ASP.NET MVC 5 application (.NET Framework 4.7, MSBuild, IIS).
# Windows Server 2019 (LTSC 2019): the newest Windows Server release the 4.7.2 ASP.NET runtime image is published for.
# The Kubernetes nodes that run this image must be Windows Server 2019 nodes.

# ---- Build stage: .NET Framework SDK with MSBuild and NuGet ----
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019 AS build
WORKDIR /src

# Project files first, so the NuGet restore layer is cached until a package changes
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/
COPY ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln

# Source, then one publish that builds the web application and writes the site to C:\app\publish
COPY . .
RUN msbuild ContosoUniversity/ContosoUniversity.csproj /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:PublishUrl=C:\app\publish /p:DeleteExistingFiles=true /p:VisualStudioVersion=17.0

# ---- Runtime stage: IIS with ASP.NET 4.7.2 ----
FROM mcr.microsoft.com/dotnet/framework/aspnet:4.7.2 AS runtime
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR /inetpub/wwwroot

# The published site replaces the default IIS content
RUN Remove-Item -Recurse -Force C:\inetpub\wwwroot\*
COPY --from=build /app/publish/ ./

# IIS listens on port 80 in a Windows container
EXPOSE 80

# The base image's entry point (ServiceMonitor.exe w3svc) keeps IIS running
