$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
if (-not (Test-Path (Join-Path $root "index.html"))) { $root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path }
$sha = [Security.Cryptography.SHA256]::Create()
$hash = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($root))
$sha.Dispose()
$identity = ([BitConverter]::ToString($hash)).Replace("-", "").Substring(0,12).ToLowerInvariant()
$portFile = Join-Path $env:TEMP ("cdda-offline-" + $identity + ".port")
$port = 8765

if (Test-Path $portFile) {
  $existingPort = [int](Get-Content $portFile -Raw)
  try {
    $response = Invoke-WebRequest -Uri ("http://127.0.0.1:" + $existingPort + "/__health") -UseBasicParsing -TimeoutSec 1
    if ($response.StatusCode -eq 200) { Start-Process ("http://127.0.0.1:" + $existingPort + "/"); exit }
  } catch {}
}

for ($candidate = 8765; $candidate -le 8785; $candidate++) {
  $test = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, $candidate)
  try { $test.Start(); $test.Stop(); $port = $candidate; break } catch { try { $test.Stop() } catch {} }
}

$listener = New-Object Net.HttpListener
$listener.Prefixes.Add("http://127.0.0.1:$port/")
try {
  $listener.Start()
} catch {
  Add-Type -AssemblyName System.Windows.Forms
  [Windows.Forms.MessageBox]::Show("Could not start the local game server. Try closing another copy of the game and launch again.", "Cataclysm Offline") | Out-Null
  exit 1
}
Set-Content -Path $portFile -Value $port -NoNewline
Start-Process ("http://127.0.0.1:$port/")

$mime = @{
  ".html"="text/html; charset=utf-8"; ".js"="text/javascript; charset=utf-8"
  ".css"="text/css; charset=utf-8"; ".json"="application/json; charset=utf-8"
  ".webmanifest"="application/manifest+json"; ".wasm"="application/wasm"
  ".data"="application/octet-stream"; ".ttf"="font/ttf"; ".woff"="font/woff"
  ".woff2"="font/woff2"; ".png"="image/png"; ".ico"="image/x-icon"
  ".svg"="image/svg+xml"; ".zip"="application/zip"
}
try {
  while ($listener.IsListening) {
    $context = $listener.GetContext()
    $request = $context.Request
    $response = $context.Response
    $response.Headers["Cross-Origin-Opener-Policy"] = "same-origin"
    $response.Headers["Cross-Origin-Embedder-Policy"] = "require-corp"
    $response.Headers["X-Content-Type-Options"] = "nosniff"
    $response.Headers["Cache-Control"] = "no-cache"

    $path = [Uri]::UnescapeDataString($request.Url.AbsolutePath)
    if ($path -eq "/__health") {
      $bytes = [Text.Encoding]::UTF8.GetBytes("ok")
      $response.StatusCode = 200
      $response.ContentType = "text/plain"
      $response.ContentLength64 = $bytes.Length
      $response.OutputStream.Write($bytes, 0, $bytes.Length)
      $response.Close()
      continue
    }
    if ($path -eq "/__stop") {
      $bytes = [Text.Encoding]::UTF8.GetBytes("Game server stopped.")
      $response.ContentType = "text/plain"
      $response.ContentLength64 = $bytes.Length
      $response.OutputStream.Write($bytes, 0, $bytes.Length)
      $response.Close()
      break
    }
    if ($path -eq "/") { $path = "/index.html" }
    $relative = $path.TrimStart("/") -replace "/", [IO.Path]::DirectorySeparatorChar
    $file = [IO.Path]::GetFullPath((Join-Path $root $relative))
    if (-not $file.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase) -or -not (Test-Path -LiteralPath $file -PathType Leaf)) {
      $response.StatusCode = 404
      $response.Close()
      continue
    }
    if ($request.HttpMethod -ne "GET" -and $request.HttpMethod -ne "HEAD") {
      $response.StatusCode = 405
      $response.Close()
      continue
    }
    $bytes = [IO.File]::ReadAllBytes($file)
    $extension = [IO.Path]::GetExtension($file).ToLowerInvariant()
    if ($mime.ContainsKey($extension)) { $response.ContentType = $mime[$extension] } else { $response.ContentType = "application/octet-stream" }
    $response.ContentLength64 = $bytes.Length
    if ($request.HttpMethod -eq "GET" -and $bytes.Length -gt 0) { $response.OutputStream.Write($bytes, 0, $bytes.Length) }
    $response.Close()
  }
} finally {
  $listener.Stop()
  $listener.Close()
  Remove-Item $portFile -Force -ErrorAction SilentlyContinue
}
