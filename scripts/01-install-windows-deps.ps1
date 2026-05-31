[CmdletBinding()]
param(
    [switch]$SkipWSL,
    [switch]$SkipDocker,
    [switch]$SkipPython312,
    [switch]$SkipCMake
)

$ErrorActionPreference = "Stop"

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Invoke-WingetInstall {
    param(
        [Parameter(Mandatory = $true)][string]$Id,
        [string]$Name = $Id
    )

    Write-Host ""
    Write-Host "== Checking $Name ==" -ForegroundColor Cyan
    $installed = winget list --id $Id -e --accept-source-agreements 2>$null
    if ($LASTEXITCODE -eq 0 -and $installed -match [regex]::Escape($Id)) {
        Write-Host "$Name is already installed."
        return
    }

    Write-Host "Installing $Name with winget..."
    winget install --id $Id -e --silent --accept-package-agreements --accept-source-agreements
}

Write-Host "Admin shell: $(Test-Admin)"
if (-not (Test-Admin)) {
    Write-Warning "WSL and Docker Desktop normally require an elevated PowerShell and may fail or show UAC from this shell."
}

if (-not $SkipWSL) {
    Write-Host ""
    Write-Host "== Installing/enabling WSL ==" -ForegroundColor Cyan
    wsl --install --no-distribution
    Write-Host "If WSL requested a restart, restart Windows before installing Ubuntu or Docker."
    wsl --install -d Ubuntu --no-launch
}

if (-not $SkipDocker) {
    Invoke-WingetInstall -Id "Docker.DockerDesktop" -Name "Docker Desktop"
}

if (-not $SkipPython312) {
    Invoke-WingetInstall -Id "Python.Python.3.12" -Name "Python 3.12"
}

if (-not $SkipCMake) {
    Invoke-WingetInstall -Id "Kitware.CMake" -Name "CMake"
}

Write-Host ""
Write-Host "Done. Open Docker Desktop once, enable the WSL2 backend and Ubuntu integration, then run scripts/00-check.ps1."

