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
    [string]$Reasoning = "off"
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

$server = Find-LlamaServer -Root $LlamaInstallDir
Write-Host "Starting: $server"
Write-Host "Model: $ModelPath"
Write-Host "API: http://127.0.0.1:$Port/v1"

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

& $server @argsList
