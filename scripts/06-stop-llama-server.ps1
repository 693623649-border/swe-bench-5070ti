[CmdletBinding()]
param(
    [int]$Port = 8080
)

$ErrorActionPreference = "Continue"

$pids = @()
$connections = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
foreach ($conn in $connections) {
    if ($conn.OwningProcess) {
        $pids += $conn.OwningProcess
    }
}

$servers = Get-Process llama-server -ErrorAction SilentlyContinue
foreach ($server in $servers) {
    $pids += $server.Id
}

$pids = $pids | Sort-Object -Unique
if ($pids.Count -eq 0) {
    Write-Host "No llama-server process found."
    exit 0
}

foreach ($pidValue in $pids) {
    Write-Host "Stopping process $pidValue"
    Stop-Process -Id $pidValue -Force -ErrorAction SilentlyContinue
}

