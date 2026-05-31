# Run this script from an elevated PowerShell after UAC approval.
[CmdletBinding()]
param(
    [string]$Distribution = "Ubuntu"
)

$ErrorActionPreference = "Stop"

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-Admin)) {
    throw "This script must be run from an elevated PowerShell."
}

Write-Host "== Enable WSL optional features =="
Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Windows-Subsystem-Linux -All -NoRestart
Enable-WindowsOptionalFeature -Online -FeatureName VirtualMachinePlatform -All -NoRestart

Write-Host "== Install WSL and Ubuntu =="
wsl --update
wsl --set-default-version 2
wsl --install -d $Distribution --no-launch

Write-Host ""
Write-Host "If Windows reports that a restart is required, restart now. After restart, launch Docker Desktop once and run scripts/00-check.ps1."

