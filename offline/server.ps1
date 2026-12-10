$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
if (-not (Test-Path (Join-Path $root "index.html"))) { $root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path }
$sha = [Security.Cryptography.SHA256]::Create()
$hash = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($root))
$sha.Dispose()
$identity = ([BitConverter]::ToString($hash)).Replace("-", "").Substring(0,12).ToLowerInvariant()
$portFile = Join-Path $env:TEMP ("cdda-offline-" + $identity + ".port")
$port = 8765
$crlf = [string][char]13 + [char]10

if (Test-Path $portFile) {
  $existingPort = [int](Get-Content $portFile -Raw)
  try {
    $client = New-Object Net.Sockets.TcpClient
    $client.Connect("127.0.0.1", $existingPort)
    $stream = $client.GetStream()
    $requestText = "GET /__health HTTP/1.1" + $crlf + "Host: 127.0.0.1" + $crlf + "Connection: close" + $crlf + $crlf
    $request = [Text.Encoding]::ASCII.GetBytes($requestText)
    $stream.Write($request, 0, $request.Length)
    $reader = New-Object IO.StreamReader($stream)
    $statusLine = $reader.ReadLine()
    $client.Close()
    if ($statusLine -match "200") { Start-Process ("http://127.0.0.1:" + $existingPort + "/"); exit }
  } catch { if ($client) { $client.Close() } }
}

$listener = $null
for ($candidate = 8765; $candidate -le 8785; $candidate++) {
  $test = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, $candidate)
  try {
    $test.Start()
    $listener = $test
    $port = $candidate
    break
  } catch {
    try { $test.Stop() } catch {}
  }
}
if (-not $listener) {
  Add-Type -AssemblyName System.Windows.Forms
  [Windows.Forms.MessageBox]::Show("No available local port was found. Close another copy of the game and try again.", "Cataclysm Offline") | Out-Null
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
$rootPrefix = $root.TrimEnd([IO.Path]::DirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar

try {
  while ($true) {
    $client = $listener.AcceptTcpClient()
    try {
      $stream = $client.GetStream()
      $reader = New-Object IO.StreamReader($stream, [Text.Encoding]::ASCII, $false, 1024, $true)
      $requestLine = $reader.ReadLine()
      if (-not $requestLine) { $client.Close(); continue }
      $parts = $requestLine.Split(" ")
      if ($parts.Length -lt 2) { $client.Close(); continue }
      $method = $parts[0]
      $path = [Uri]::UnescapeDataString(($parts[1] -split "\?", 2)[0])
      while (($headerLine = $reader.ReadLine()) -ne $null -and $headerLine -ne "") {}
      $reader.Dispose()

      $status = "200 OK"
      $contentType = "text/plain; charset=utf-8"
      $file = $null
      $body = $null
      $stopAfterResponse = $false
      if ($path -eq "/__health") {
        $body = [Text.Encoding]::UTF8.GetBytes("ok")
      } elseif ($path -eq "/__stop") {
        $body = [Text.Encoding]::UTF8.GetBytes("Game server stopped.")
        $stopAfterResponse = $true
      } else {
        if ($path -eq "/") { $path = "/index.html" }
        $relative = $path.TrimStart("/") -replace "/", [IO.Path]::DirectorySeparatorChar
        $file = [IO.Path]::GetFullPath((Join-Path $root $relative))
        if (-not $file.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase) -or -not (Test-Path -LiteralPath $file -PathType Leaf)) {
          $status = "404 Not Found"
          $body = [Text.Encoding]::UTF8.GetBytes("Not found")
        } elseif ($method -ne "GET" -and $method -ne "HEAD") {
          $status = "405 Method Not Allowed"
          $body = [Text.Encoding]::UTF8.GetBytes("Method not allowed")
        } else {
          $extension = [IO.Path]::GetExtension($file).ToLowerInvariant()
          if ($mime.ContainsKey($extension)) { $contentType = $mime[$extension] } else { $contentType = "application/octet-stream" }
        }
      }

      if ($file -and (Test-Path -LiteralPath $file -PathType Leaf) -and $status -eq "200 OK") {
        $length = (Get-Item -LiteralPath $file).Length
      } else {
        $length = $body.Length
      }
      $headers = "HTTP/1.1 $status" + $crlf + "Content-Type: $contentType" + $crlf + "Content-Length: $length" + $crlf + "Connection: close" + $crlf + "Cross-Origin-Opener-Policy: same-origin" + $crlf + "Cross-Origin-Embedder-Policy: require-corp" + $crlf + "X-Content-Type-Options: nosniff" + $crlf + "Cache-Control: no-cache" + $crlf + $crlf
      $headerBytes = [Text.Encoding]::ASCII.GetBytes($headers)
      $stream.Write($headerBytes, 0, $headerBytes.Length)
      if ($method -ne "HEAD" -and $status -eq "200 OK" -and $file) {
        $fileStream = [IO.File]::OpenRead($file)
        try { $fileStream.CopyTo($stream) } finally { $fileStream.Dispose() }
      } elseif ($method -ne "HEAD" -and $body) {
        $stream.Write($body, 0, $body.Length)
      }
      $stream.Flush()
      $client.Close()
      if ($stopAfterResponse) { break }
    } catch {
      try { $client.Close() } catch {}
    }
  }
} finally {
  $listener.Stop()
  Remove-Item $portFile -Force -ErrorAction SilentlyContinue
}
