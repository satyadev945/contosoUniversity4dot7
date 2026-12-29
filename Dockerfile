# escape=`
# Windows container for the ContosoUniversity ASP.NET MVC 5 application (.NET Framework 4.7, IIS, Entity Framework 6).
# The build stage runs on the .NET Framework 4.8 SDK on Windows Server 2022 (LTSC 2022);
# the runtime stage is the job's base image, which hosts the site in IIS on port 80.

FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2022 AS build
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
WORKDIR /src

# Restore the NuGet packages first, so this layer is cached until packages.config changes.
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/
COPY ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln

# Copy the source and publish the web application to a folder with MSBuild (restores and builds the project itself).
COPY ContosoUniversity/ ContosoUniversity/
RUN msbuild ContosoUniversity/ContosoUniversity.csproj /m /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:PublishUrl=C:\app\publish /p:DeleteExistingFiles=true

FROM mcr.microsoft.com/dotnet/framework/aspnet:4.7.2 AS runtime
WORKDIR /inetpub/wwwroot
COPY --from=build /app/publish/ ./

# IIS serves the site on port 80 (Windows image keeps 80).
EXPOSE 80
