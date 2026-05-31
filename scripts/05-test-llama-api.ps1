[CmdletBinding()]
param(
    [string]$BaseUrl = "http://127.0.0.1:8080/v1",
    [string]$ApiKey = "local-llm",
    [string]$Model = "qwen3.6-27b-iq3xxs"
)

$ErrorActionPreference = "Stop"
$headers = @{ Authorization = "Bearer $ApiKey" }

Write-Host "Testing $BaseUrl/models"
$models = Invoke-RestMethod -Uri "$BaseUrl/models" -Headers $headers -Method Get
$models | ConvertTo-Json -Depth 8

Write-Host ""
Write-Host "Testing $BaseUrl/chat/completions"
$body = @{
    model = $Model
    messages = @(
        @{ role = "system"; content = "You are a concise test assistant." },
        @{ role = "user"; content = "Return exactly: OK" }
    )
    max_tokens = 16
    temperature = 0
} | ConvertTo-Json -Depth 8

$reply = Invoke-RestMethod -Uri "$BaseUrl/chat/completions" -Headers $headers -Method Post -ContentType "application/json" -Body $body
$reply | ConvertTo-Json -Depth 12

