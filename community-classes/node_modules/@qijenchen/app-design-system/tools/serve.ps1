# Shows the finished Storybook in the folder "site" beside this file, only to this computer. For Windows without Node.js:
# open.cmd starts it. Node.js does the same with serve.mjs, and a Mac with open.command.
param([int]$Port = 6106)
$ErrorActionPreference = 'Stop'
$types = @{
  '.html' = 'text/html; charset=utf-8'; '.js' = 'text/javascript'; '.json' = 'application/json'; '.css' = 'text/css'
  '.png' = 'image/png'; '.webp' = 'image/webp'; '.svg' = 'image/svg+xml'; '.woff2' = 'font/woff2'
}
$site = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot 'site')) + '\'
$address = "http://localhost:$Port/"
$listener = New-Object Net.HttpListener
$listener.Prefixes.Add($address)
try { $listener.Start() } catch {
  Write-Host "Nothing opens at ${address}: $($_.Exception.Message)"
  exit 1
}
Write-Host "Storybook: $address"
Write-Host 'Closing this window stops it.'
Start-Process $address
$next = $listener.GetContextAsync()
$sending = @{}
while ($true) {
  # In short waits, so that Ctrl+C is heard. A browser that is slow to take one file holds up no other: they give up after a few seconds.
  $null = [Threading.Tasks.Task]::WaitAny([Threading.Tasks.Task[]](@($next) + @($sending.Keys)), 500)
  foreach ($sent in @($sending.Keys | Where-Object IsCompleted)) {
    # The browser may have gone on to another page in the meantime.
    try { $sending[$sent].Close() } catch { }
    $sending.Remove($sent)
  }
  if (-not $next.IsCompleted) { continue }
  $context = $next.Result
  $next = $listener.GetContextAsync()
  $response = $context.Response
  try {
    $path = $context.Request.Url.LocalPath.TrimStart('/')
    if ($path -eq '' -or $path.EndsWith('/')) { $path += 'index.html' }
    $file = [IO.Path]::GetFullPath((Join-Path $site $path))
    if ($file.StartsWith($site) -and [IO.File]::Exists($file)) {
      $type = $types[[IO.Path]::GetExtension($file).ToLowerInvariant()]
      $response.ContentType = if ($type) { $type } else { 'application/octet-stream' }
      $bytes = [IO.File]::ReadAllBytes($file)
      $response.ContentLength64 = $bytes.Length
      if ($context.Request.HttpMethod -ne 'HEAD') {
        $sending[$response.OutputStream.WriteAsync($bytes, 0, $bytes.Length)] = $response
        continue
      }
    } else {
      # Browsers ask for this one by themselves, as in serve.mjs.
      $response.StatusCode = if ($path -eq 'favicon.ico') { 204 } else { 404 }
    }
  } catch { }
  try { $response.Close() } catch { }
}
