[CmdletBinding()]
param(
    [string]$ModelPath = "D:\models\qwen3.6\Qwen3.6-27B-UD-IQ3_XXS.gguf",
    [string]$LlamaInstallDir = "",
    [string]$HostName = "0.0.0.0",
    [int]$Port = 8080,
    [string]$ApiKey = "local-llm",
    [int]$ContextSize = 24576,
    [int]$BatchSize = 1024,
    [int]$UBatchSize = 256,
    [string]$CacheTypeK = "q4_0",
    [string]$CacheTypeV = "q4_0",
    [ValidateSet("on", "off", "auto")]
    [string]$Reasoning = "off",
    [int]$ReadyTimeoutSeconds = 300
)

$ErrorActionPreference = "Stop"
$ScriptRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$RepoRoot = (Resolve-Path (Join-Path $ScriptRoot "..")).Path
if (-not $LlamaInstallDir) {
    $LlamaInstallDir = Join-Path $RepoRoot "tools\llama.cpp-cuda"
}

function Find-LlamaServer {
    param([string]$Root)
    $cmd = Get-Command llama-server.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    if (Test-Path $Root) {
        $found = Get-ChildItem -Path $Root -Recurse -Filter llama-server.exe -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) { return $found.FullName }
    }
    throw "llama-server.exe not found. Run scripts/02-install-llama-cuda.ps1 first."
}

if (-not (Test-Path $ModelPath)) {
    throw "Model not found: $ModelPath. Run scripts/03-download-model.ps1 first."
}

$existing = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
if ($existing) {
    throw "Port $Port is already listening. Stop the existing process before starting llama-server."
}

$server = Find-LlamaServer -Root $LlamaInstallDir
$logDir = Join-Path $RepoRoot "logs"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$stdoutLog = Join-Path $logDir "llama-server.out.log"
$stderrLog = Join-Path $logDir "llama-server.err.log"

$argsList = @(
    "-m", $ModelPath,
    "--alias", "qwen3.6-27b-iq3xxs",
    "--host", $HostName,
    "--port", "$Port",
    "--api-key", $ApiKey,
    "-ngl", "auto",
    "-fa", "on",
    "-c", "$ContextSize",
    "-ctk", $CacheTypeK,
    "-ctv", $CacheTypeV,
    "--reasoning", $Reasoning,
    "--parallel", "1",
    "-b", "$BatchSize",
    "-ub", "$UBatchSize",
    "--no-mmproj"
)

Write-Host "Starting llama-server in background..."
Write-Host "Executable: $server"
Write-Host "Model: $ModelPath"
Write-Host "Logs: $stdoutLog / $stderrLog"

$process = Start-Process -FilePath $server -ArgumentList $argsList -RedirectStandardOutput $stdoutLog -RedirectStandardError $stderrLog -PassThru -WindowStyle Hidden
Write-Host "PID: $($process.Id)"

$deadline = (Get-Date).AddSeconds($ReadyTimeoutSeconds)
$headers = @{ Authorization = "Bearer $ApiKey" }
while ((Get-Date) -lt $deadline) {
    if ($process.HasExited) {
        Write-Host "llama-server exited with code $($process.ExitCode)." -ForegroundColor Red
        if (Test-Path $stderrLog) {
            Write-Host "Last stderr lines:" -ForegroundColor Yellow
            Get-Content $stderrLog -Tail 80
        }
        exit $process.ExitCode
    }

    try {
        $models = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/v1/models" -Headers $headers -Method Get -TimeoutSec 5
        Write-Host "llama-server is ready at http://127.0.0.1:$Port/v1"
        $models | ConvertTo-Json -Depth 8
        exit 0
    } catch {
        Start-Sleep -Seconds 5
        $process.Refresh()
    }
}

Write-Host "llama-server did not become ready within $ReadyTimeoutSeconds seconds." -ForegroundColor Yellow
Write-Host "Process is still running with PID $($process.Id). Check logs before retrying."
exit 2
