# Container entry point: sets the database connection from the environment, then runs IIS.
# The application's Entity Framework context (ContosoUniversity.DAL.SchoolContext) finds its connection
# string in Web.config by the context's name; the image carries none, so it is written here at start-up.
$ErrorActionPreference = 'Stop'

$connection = $env:SCHOOLCONTEXT_CONNECTION_STRING
if ($connection) {
    $path = 'C:\inetpub\wwwroot\Web.config'
    [xml]$config = Get-Content -Raw -Path $path
    $root = $config.DocumentElement
    $section = $root.SelectSingleNode('connectionStrings')
    if (-not $section) {
        $section = $config.CreateElement('connectionStrings')
        $anchor = $root.SelectSingleNode('appSettings')
        if ($anchor) { [void]$root.InsertAfter($section, $anchor) } else { [void]$root.AppendChild($section) }
    }
    foreach ($name in 'SchoolContext', 'ContosoUniversity.DAL.SchoolContext') {
        $entry = $section.SelectSingleNode("add[@name='$name']")
        if (-not $entry) {
            $entry = $config.CreateElement('add')
            [void]$section.AppendChild($entry)
        }
        $entry.SetAttribute('name', $name)
        $entry.SetAttribute('connectionString', $connection)
        $entry.SetAttribute('providerName', 'System.Data.SqlClient')
    }
    $config.Save($path)
    Write-Host 'Connection string for SchoolContext set from SCHOOLCONTEXT_CONNECTION_STRING'
} else {
    Write-Host 'SCHOOLCONTEXT_CONNECTION_STRING is not set: the application keeps its default (LocalDB) connection'
}

# ServiceMonitor keeps the container running while the IIS service runs and passes the
# container environment to the application pools
& C:\ServiceMonitor.exe w3svc
exit $LASTEXITCODE
