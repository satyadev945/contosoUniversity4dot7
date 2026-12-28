# Windows container for an ASP.NET MVC 5 / Entity Framework 6 application
# (.NET Framework 4.7, System.Web, hosted by IIS). Windows Server LTSC 2019 images.
# The host (AKS Windows node) OS version must match the Windows Server version of the images.

# ---- Build stage: .NET Framework SDK with MSBuild, NuGet and the web targets ----
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019 AS build
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR /src

# Copy the solution and project files first so the NuGet restore layer is cached
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/
COPY ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln

# Copy the source and publish the web application to a folder (web deploy to the file system)
COPY ContosoUniversity/ ContosoUniversity/
RUN msbuild ContosoUniversity/ContosoUniversity.csproj /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:PublishUrl=C:\app\publish /p:DeleteExistingFiles=true /p:Platform=AnyCPU /verbosity:minimal

# ---- Runtime stage: IIS with ASP.NET 4.7.2 ----
FROM mcr.microsoft.com/dotnet/framework/aspnet:4.7.2 AS runtime
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR /inetpub/wwwroot

# IIS serves the application on port 80
EXPOSE 80

COPY --from=build /app/publish/ ./
