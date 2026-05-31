[CmdletBinding()]
param(
    [string]$InstallDir = "",
    [ValidateSet("auto", "13.3", "12.4")]
    [string]$CudaRuntime = "auto"
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
$ScriptRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$RepoRoot = (Resolve-Path (Join-Path $ScriptRoot "..")).Path
if (-not $InstallDir) {
    $InstallDir = Join-Path $RepoRoot "tools\llama.cpp-cuda"
}

function Get-GitHubLatestReleaseTag {
    $headers = curl.exe -L -I -s -o NUL -w "%{url_effective}" "https://github.com/ggml-org/llama.cpp/releases/latest"
    if ($LASTEXITCODE -ne 0 -or -not $headers) {
        throw "Could not resolve llama.cpp latest release redirect."
    }
    $tag = ($headers -split "/")[-1]
    if (-not $tag -or $tag -eq "latest") {
        throw "Could not parse release tag from: $headers"
    }
    return $tag
}

function Download-Asset {
    param(
        [Parameter(Mandatory = $true)][string]$ReleaseTag,
        [Parameter(Mandatory = $true)][string]$Pattern,
        [Parameter(Mandatory = $true)][string]$OutDir
    )

    $assetName = $Pattern.Replace("*", "")
    $out = Join-Path $OutDir $assetName
    $url = "https://github.com/ggml-org/llama.cpp/releases/download/$ReleaseTag/$assetName"
    if (-not (Test-Path $out)) {
        Write-Host "Downloading $assetName..."
        curl.exe -L --fail --retry 5 --retry-delay 5 -H "User-Agent: codex-local-llm-setup" -o $out $url
    } else {
        Write-Host "Using cached $assetName"
    }
    return $out
}

function Install-CudaRuntime {
    param(
        [Parameter(Mandatory = $true)][string]$ReleaseTag,
        [Parameter(Mandatory = $true)][string]$Runtime
    )

    $downloadDir = Join-Path $RepoRoot "tools\downloads"
    $extractDir = Join-Path $RepoRoot "tools\extract-llama-cuda-$Runtime"
    New-Item -ItemType Directory -Force -Path $downloadDir, $extractDir, $InstallDir | Out-Null

    $llamaZip = Download-Asset -ReleaseTag $ReleaseTag -Pattern "llama-$ReleaseTag-bin-win-cuda-$Runtime-x64.zip" -OutDir $downloadDir
    $cudartZip = Download-Asset -ReleaseTag $ReleaseTag -Pattern "cudart-llama-bin-win-cuda-$Runtime-x64.zip" -OutDir $downloadDir

    Write-Host "Extracting llama.cpp CUDA $Runtime to $InstallDir..."
    Expand-Archive -Path $llamaZip -DestinationPath $extractDir -Force
    Expand-Archive -Path $cudartZip -DestinationPath $extractDir -Force
    Copy-Item -Path (Join-Path $extractDir "*") -Destination $InstallDir -Recurse -Force

    $server = Get-ChildItem -Path $InstallDir -Recurse -Filter llama-server.exe | Select-Object -First 1
    if (-not $server) {
        throw "llama-server.exe was not found after extraction."
    }

    Write-Host "Installed llama-server: $($server.FullName)"
    & $server.FullName --list-devices
    return $server.FullName
}

$releaseTag = Get-GitHubLatestReleaseTag
Write-Host "Latest llama.cpp release: $releaseTag"

$runtimes = if ($CudaRuntime -eq "auto") { @("13.3", "12.4") } else { @($CudaRuntime) }
$lastError = $null
foreach ($runtime in $runtimes) {
    try {
        Install-CudaRuntime -ReleaseTag $releaseTag -Runtime $runtime
        Write-Host "llama.cpp CUDA $runtime is ready."
        exit 0
    } catch {
        $lastError = $_
        Write-Warning "CUDA $runtime install/test failed: $($_.Exception.Message)"
    }
}

throw $lastError
