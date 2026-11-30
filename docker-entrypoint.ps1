# Container entry point of the ContosoUniversity application.
# Entity Framework 6 reads the connection string named after the context type from Web.config
# (the project ships none and falls back to LocalDB, which a container does not have).
# DB_CONNECTION_STRING (from a Kubernetes Secret) is written into Web.config at start-up.
$ErrorActionPreference = 'Stop'

$webConfig = 'C:\inetpub\wwwroot\Web.config'
$connectionString = $env:DB_CONNECTION_STRING

if ($connectionString) {
    Write-Host 'Configuring the database connection from DB_CONNECTION_STRING'
    [xml]$xml = Get-Content -Path $webConfig -Raw
    $root = $xml.configuration
    $section = $root.SelectSingleNode('connectionStrings')
    if (-not $section) {
        $section = $xml.CreateElement('connectionStrings')
        # connectionStrings goes right after configSections
        $root.InsertAfter($section, $root.SelectSingleNode('configSections')) | Out-Null
    }
    $name = 'ContosoUniversity.DAL.SchoolContext'
    $entry = $section.SelectSingleNode("add[@name='$name']")
    if (-not $entry) {
        $entry = $xml.CreateElement('add')
        $entry.SetAttribute('name', $name)
        $section.AppendChild($entry) | Out-Null
    }
    $entry.SetAttribute('connectionString', $connectionString)
    $entry.SetAttribute('providerName', 'System.Data.SqlClient')
    $xml.Save($webConfig)
} else {
    Write-Host 'DB_CONNECTION_STRING is not set: the application falls back to LocalDB, which is not available in a container'
}

# Hand over to the IIS ServiceMonitor, which keeps the container running while w3svc runs
& C:\ServiceMonitor.exe w3svc
exit $LASTEXITCODE
