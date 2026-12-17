# Contenedor Windows para mssql-mono-cs (ASP.NET MVC 5, .NET Framework 4.7, IIS)
# Etapa de compilacion: SDK de .NET Framework 4.8 sobre Windows Server 2022 (LTSC 2022)
FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2022 AS build

SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]

WORKDIR /src

# Primero los archivos de proyecto y de paquetes, para aprovechar la cache de restauracion
COPY ContosoUniversity.sln ./
COPY ContosoUniversity/ContosoUniversity.csproj ContosoUniversity/
COPY ContosoUniversity/packages.config ContosoUniversity/
RUN nuget restore ContosoUniversity.sln

# Despues el codigo fuente; una sola publicacion con MSBuild (restaura y compila el proyecto)
COPY ContosoUniversity/ ContosoUniversity/
RUN msbuild ContosoUniversity/ContosoUniversity.csproj /m /p:Configuration=Release /p:DeployOnBuild=true /p:WebPublishMethod=FileSystem /p:DeleteExistingFiles=true /p:PublishUrl=C:\app\publish

# Etapa de ejecucion: imagen base del trabajo (ASP.NET en IIS)
FROM mcr.microsoft.com/dotnet/framework/aspnet:4.7.2

WORKDIR /inetpub/wwwroot

COPY --from=build C:/app/publish/ ./

# IIS escucha en el puerto 80 (imagen Windows)
EXPOSE 80
