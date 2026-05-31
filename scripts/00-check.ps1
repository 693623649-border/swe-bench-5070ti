[CmdletBinding()]
param(
    [string]$ModelPath = "D:\models\qwen3.6\Qwen3.6-27B-UD-IQ3_XXS.gguf",
    [string]$LlamaInstallDir = ""
)

$ErrorActionPreference = "Continue"
$ScriptRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
$RepoRoot = (Resolve-Path (Join-Path $ScriptRoot "..")).Path
if (-not $LlamaInstallDir) {
    $LlamaInstallDir = Join-Path $RepoRoot "tools\llama.cpp-cuda"
}

function Write-Section {
    param([string]$Title)
    Write-Host ""
    Write-Host "== $Title ==" -ForegroundColor Cyan
}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Find-LlamaServer {
    param([string]$Root)
    $cmd = Get-Command llama-server.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    if (Test-Path $Root) {
        $found = Get-ChildItem -Path $Root -Recurse -Filter llama-server.exe -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) { return $found.FullName }
    }
    return $null
}

Write-Section "Host"
Write-Host ("Workspace: {0}" -f $RepoRoot)
Write-Host ("Admin shell: {0}" -f (Test-Admin))
Get-ComputerInfo -Property OsName,OsVersion,CsTotalPhysicalMemory,HyperVisorPresent | Format-List
Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors | Format-List

Write-Section "GPU"
nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader
nvidia-smi | Select-String -Pattern "CUDA Version|MiB"

Write-Section "Disk"
Get-PSDrive -PSProvider FileSystem | Select-Object Name,Used,Free,Root | Format-Table -AutoSize

Write-Section "Tools"
foreach ($tool in @("git", "winget", "docker", "wsl", "python", "py", "cmake", "nvcc", "curl")) {
    $cmd = Get-Command $tool -ErrorAction SilentlyContinue
    if ($cmd) {
        Write-Host ("{0}: {1}" -f $tool, $cmd.Source)
    } else {
        Write-Host ("{0}: missing" -f $tool) -ForegroundColor Yellow
    }
}

Write-Section "WSL"
wsl --status
wsl --list --verbose

Write-Section "Docker"
docker --version
docker info --format "Server={{.ServerVersion}} Driver={{.Driver}} CPUs={{.NCPU}} Memory={{.MemTotal}}"

Write-Section "llama.cpp"
$server = Find-LlamaServer -Root $LlamaInstallDir
if ($server) {
    Write-Host ("llama-server: {0}" -f $server)
    & $server --list-devices
} else {
    Write-Host "llama-server: missing" -ForegroundColor Yellow
}

Write-Section "Model"
if (Test-Path $ModelPath) {
    $item = Get-Item $ModelPath
    Write-Host ("Model: {0}" -f $item.FullName)
    Write-Host ("Size GiB: {0:N2}" -f ($item.Length / 1GB))
} else {
    Write-Host ("Model missing: {0}" -f $ModelPath) -ForegroundColor Yellow
}
