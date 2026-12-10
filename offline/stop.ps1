$ErrorActionPreference = "SilentlyContinue"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$identity = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($root))).Substring(0,12).ToLowerInvariant()
$portFile = Join-Path $env:TEMP ("cdda-offline-" + $identity + ".port")
if (Test-Path $portFile) {
  $port = [int](Get-Content $portFile -Raw)
  Invoke-WebRequest -Uri ("http://127.0.0.1:" + $port + "/__stop") -UseBasicParsing -TimeoutSec 2 | Out-Null
}
