$ErrorActionPreference = "Stop"

$port = 8088
$prefixes = @(
  "http://localhost:$port/",
  "http://127.0.0.1:$port/"
)

$listener = [System.Net.HttpListener]::new()
foreach ($prefix in $prefixes) {
  $listener.Prefixes.Add($prefix)
}
try {
  $listener.Start()
} catch {
  Write-Host "Failed to start HTTP server on port $port." -ForegroundColor Red
  Write-Host $_.Exception.Message -ForegroundColor Red
  $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
  Write-Host ""
  Write-Host "Fix options:" -ForegroundColor Yellow
  Write-Host "1) Run PowerShell as Administrator, then run this script again."
  Write-Host "2) Reserve the URL ACL (run in an elevated PowerShell once):"
  Write-Host "   netsh http add urlacl url=http://localhost:$port/ user=`"$identity`""
  Write-Host "   netsh http add urlacl url=http://127.0.0.1:$port/ user=`"$identity`""
  Write-Host "3) Change `$port to another value and retry."
  exit 1
}

Write-Host "Serving $PWD at $($prefixes[0])"
Start-Process $prefixes[0]

$contentTypes = @{
  ".html" = "text/html; charset=utf-8"
  ".htm"  = "text/html; charset=utf-8"
  ".js"   = "text/javascript; charset=utf-8"
  ".css"  = "text/css; charset=utf-8"
  ".json" = "application/json; charset=utf-8"
  ".png"  = "image/png"
  ".jpg"  = "image/jpeg"
  ".jpeg" = "image/jpeg"
  ".gif"  = "image/gif"
  ".svg"  = "image/svg+xml; charset=utf-8"
  ".ico"  = "image/x-icon"
  ".txt"  = "text/plain; charset=utf-8"
}

try {
  while ($listener.IsListening) {
    $context = $listener.GetContext()
    $request = $context.Request
    $response = $context.Response

    $path = [System.Uri]::UnescapeDataString($request.Url.AbsolutePath).TrimStart("/")
    if ([string]::IsNullOrWhiteSpace($path)) {
      $path = "index.html"
    }

    $filePath = Join-Path $PWD $path

    if (-not (Test-Path -LiteralPath $filePath -PathType Leaf)) {
      $response.StatusCode = 404
      $bytes = [System.Text.Encoding]::UTF8.GetBytes("404 Not Found")
      $response.ContentType = "text/plain; charset=utf-8"
      $response.OutputStream.Write($bytes, 0, $bytes.Length)
      $response.OutputStream.Close()
      continue
    }

    $ext = [System.IO.Path]::GetExtension($filePath).ToLowerInvariant()
    $contentType = $contentTypes[$ext]
    if (-not $contentType) {
      $contentType = "application/octet-stream"
    }

    $response.StatusCode = 200
    $response.ContentType = $contentType

    $data = [System.IO.File]::ReadAllBytes($filePath)
    $response.ContentLength64 = $data.Length
    $response.OutputStream.Write($data, 0, $data.Length)
    $response.OutputStream.Close()
  }
} finally {
  $listener.Stop()
  $listener.Close()
}
