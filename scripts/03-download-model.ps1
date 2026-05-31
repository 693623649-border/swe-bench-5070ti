[CmdletBinding()]
param(
    [string]$ModelDir = "D:\models\qwen3.6",
    [string]$FileName = "Qwen3.6-27B-UD-IQ3_XXS.gguf",
    [int]$MaxAttempts = 20
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

New-Item -ItemType Directory -Force -Path $ModelDir | Out-Null
$out = Join-Path $ModelDir $FileName
$url = "https://huggingface.co/unsloth/Qwen3.6-27B-GGUF/resolve/main/${FileName}?download=true"

function Get-RemoteContentLength {
    param([string]$Url)

    $headers = curl.exe -I -L -s -H "User-Agent: codex-local-llm-setup" $Url
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "Could not read remote headers; proceeding without content-length validation."
        return 0
    }

    $lengths = @()
    foreach ($line in $headers) {
        if ($line -match "^Content-Length:\s*(\d+)\s*$") {
            $lengths += [int64]$Matches[1]
        }
    }
    if ($lengths.Count -eq 0) {
        return 0
    }
    return $lengths[-1]
}

$expectedSize = Get-RemoteContentLength -Url $url
if ($expectedSize -gt 0) {
    Write-Host ("Expected size GiB: {0:N2} ({1} bytes)" -f ($expectedSize / 1GB), $expectedSize)
}

if (Test-Path $out) {
    $size = (Get-Item $out).Length
    if (($expectedSize -gt 0 -and $size -eq $expectedSize) -or ($expectedSize -eq 0 -and $size -gt 10GB)) {
        Write-Host "Model already exists: $out"
        Write-Host ("Size GiB: {0:N2}" -f ($size / 1GB))
        exit 0
    }
    if ($expectedSize -gt 0 -and $size -gt $expectedSize) {
        throw "Existing file is larger than expected. Move or delete it before retrying: $out"
    }
    Write-Warning ("Existing model file is incomplete ({0:N2} GiB); attempting resume." -f ($size / 1GB))
}

for ($attempt = 1; $attempt -le $MaxAttempts; $attempt++) {
    Write-Host ""
    Write-Host "Download attempt $attempt/$MaxAttempts"
    curl.exe -L --fail --continue-at - --retry 8 --retry-delay 10 --retry-all-errors --speed-time 120 --speed-limit 1024 -H "User-Agent: codex-local-llm-setup" -o $out $url
    $curlExit = $LASTEXITCODE

    if (-not (Test-Path $out)) {
        if ($curlExit -ne 0) {
            Write-Warning "curl failed with exit code $curlExit before creating the file."
        }
        Start-Sleep -Seconds 10
        continue
    }

    $item = Get-Item $out
    Write-Host ("Current size GiB: {0:N2} ({1} bytes)" -f ($item.Length / 1GB), $item.Length)

    if ($expectedSize -gt 0 -and $item.Length -eq $expectedSize) {
        Write-Host "Download complete: $out"
        exit 0
    }

    if ($expectedSize -eq 0 -and $curlExit -eq 0 -and $item.Length -gt 10GB) {
        Write-Host "Download complete: $out"
        exit 0
    }

    if ($curlExit -ne 0) {
        Write-Warning "curl exited with code $curlExit; resuming shortly."
    } else {
        Write-Warning "curl exited successfully but file size is not complete; resuming shortly."
    }
    Start-Sleep -Seconds 10
}

throw "Model download did not complete after $MaxAttempts attempts."
