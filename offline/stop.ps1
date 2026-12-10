$ErrorActionPreference = "SilentlyContinue"
$root = $PSScriptRoot
if (-not (Test-Path (Join-Path $root "index.html"))) { $root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path }
$sha = [Security.Cryptography.SHA256]::Create()
$hash = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($root))
$sha.Dispose()
$identity = ([BitConverter]::ToString($hash)).Replace("-", "").Substring(0,12).ToLowerInvariant()
$portFile = Join-Path $env:TEMP ("cdda-offline-" + $identity + ".port")
if (Test-Path $portFile) {
  $port = [int](Get-Content $portFile -Raw)
  Invoke-WebRequest -Uri ("http://127.0.0.1:" + $port + "/__stop") -UseBasicParsing -TimeoutSec 2 | Out-Null
}
