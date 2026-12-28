# Windows container for the ContosoUniversity ASP.NET MVC 5 / Entity Framework 6 application
# (.NET Framework 4.7, classic web application project hosted by IIS).
# Windows Server version: LTSC 2019. The host (AKS Windows node) OS version must match it.

# ---- Build stage: .NET Framework SDK (MSBuild, NuGet, web targets) on Windows Server Core LTSC 2019 ----
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2019 AS build
WORKDIR /src

# Restore NuGet packages first so this layer is cached until the package list changes
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/
COPY ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln

# Copy the source and publish the web application to a folder
COPY ContosoUniversity/ ContosoUniversity/
RUN msbuild ContosoUniversity\ContosoUniversity.csproj /nologo /m /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:PublishUrl=C:\app\publish /p:DeleteExistingFiles=true

# ---- Runtime stage: ASP.NET on IIS ----
FROM mcr.microsoft.com/dotnet/framework/aspnet:4.7.2 AS runtime
WORKDIR /inetpub/wwwroot

# The application is the IIS default site; IIS listens on port 80
EXPOSE 80

COPY --from=build /app/publish/ ./
