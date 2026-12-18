param([string]$LanIp = "127.0.0.1")
$ErrorActionPreference = "Stop"
$parts = $LanIp.Split(".")
if ($parts.Count -ne 4 -or ($parts | Where-Object { $_ -notmatch '^\d{1,3}$' -or [int]$_ -gt 255 })) { throw "Use a private IPv4 address." }
if ($LanIp -notmatch '^127\.' -and $LanIp -notmatch '^10\.' -and $LanIp -notmatch '^192\.168\.' -and $LanIp -notmatch '^172\.(1[6-9]|2[0-9]|3[01])\.') { throw "Only private LAN or loopback addresses are supported." }
Set-Location (Join-Path $PSScriptRoot "..")
function New-HexSecret {
    $bytes = New-Object byte[] 32
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    return ([BitConverter]::ToString($bytes)).Replace("-", "").ToLowerInvariant()
}
if (-not (Test-Path ".env")) {
    $password = New-HexSecret
    $jwt = New-HexSecret
    @("POSTGRES_DB=buma", "POSTGRES_USER=buma", "POSTGRES_PASSWORD=$password", "JWT_SECRET=$jwt", "LIVEKIT_URL=", "LIVEKIT_API_KEY=", "LIVEKIT_API_SECRET=") | Set-Content -Encoding ascii ".env"
    Write-Host "Generated local credentials in .env (never commit them)."
} else {
    Write-Host "Using existing .env. Ensure required values are configured."
}
$env:BUMA_BIND_IP = $LanIp
docker compose up -d --build postgres api
if ($LASTEXITCODE -ne 0) { throw "Docker startup failed." }
Write-Host "API address: http://${LanIp}:4000"
Write-Host "Check /health before connecting the debug APK. Use synthetic test accounts only."
Write-Host "For real streaming, configure a separate LiveKit test server in .env."
