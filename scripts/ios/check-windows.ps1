# Proves on a Windows computer of GitHub that the packed Storybook opens with open.cmd alone: without any network and without
# Node.js. Then a browser looks at it there as check-storybook.mjs does everywhere; that needs Node.js, open.cmd does not.
#
#   scripts/ios/check-windows.ps1 <packed Storybook.tgz>     after npm ci
#
# It changes the firewall of this computer for as long as it runs, so it is only for a computer that nobody needs.
param([Parameter(Mandatory)][string]$File)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
if ($env:CI -ne 'true') { throw 'This cuts the network of the whole computer. It is for CI.' }

$outside = 'https://registry.npmjs.org/', 'https://github.com/', 'https://www.microsoft.com/', 'https://1.1.1.1/'
function Get-Reached {
  $outside | Where-Object {
    try { $null = Invoke-WebRequest $_ -Method Head -TimeoutSec 15 -SkipHttpErrorCheck; $true } catch { $false }
  }
}
# The Node.js of this computer, and its browser with it, must not get out either.
function Test-NodeReaches {
  $code = 'fetch(process.argv[1], { signal: AbortSignal.timeout(15000) }).then(() => console.log("yes"), () => console.log("no"))'
  (node -e $code $outside[0]) -eq 'yes'
}

New-Item build -ItemType Directory -Force | Out-Null
& "$env:SystemRoot\System32\tar.exe" -xzf $File -C build
# What the pictures show is read from the folder, and what the browser shows from the address.
Copy-Item build/package/site storybook-static -Recurse

'== The network is really gone'
$before = @(Get-Reached)
if ($before.Count -ne $outside.Count -or -not (Test-NodeReaches)) { throw "Only these can be reached before, so this proves nothing: $before" }
# GitHub gives a job up that is silent for minutes, so its runner and what is connected for it now keep their connections. Of
# Windows itself only the services do, because they ask for the names.
$connections = Get-NetTCPConnection -State Established | Where-Object RemoteAddress -NotMatch '^(127\.|::1$)'
$processes = @(Get-Process Runner.*) + @(Get-Process -Id $connections.OwningProcess -ErrorAction SilentlyContinue) | Where-Object {
  $_.Path -and $_.Id -ne $PID -and ($_.ProcessName -eq 'svchost' -or -not $_.Path.StartsWith($env:SystemRoot, 'OrdinalIgnoreCase'))
} | Group-Object Path
"Connected for GitHub: $($processes.Name -join ', ')"
$viewer = $null
try {
  foreach ($one in $processes) {
    try { New-NetFirewallRule -DisplayName 'check-windows' -Direction Outbound -Program $one.Name -Action Allow | Out-Null } catch {
      # The firewall only knows files that are called .exe. The others keep the addresses that they have now.
      $addresses = @(($connections | Where-Object OwningProcess -In $one.Group.Id).RemoteAddress | Sort-Object -Unique)
      "By address, because $($_.Exception.Message.Trim()) $($one.Name): $addresses"
      if ($addresses) { New-NetFirewallRule -DisplayName 'check-windows' -Direction Outbound -RemoteAddress $addresses -Action Allow | Out-Null }
    }
  }
  Set-NetFirewallProfile -All -Enabled True -DefaultOutboundAction Block
  $after = @(Get-Reached)
  if ($after.Count -gt 0 -or (Test-NodeReaches)) { throw "These can still be reached, so this proves nothing: $after" }
  "Before: $before"
  'Now: nothing'

  '== open.cmd, without Node.js'
  $system = $env:SystemRoot
  $start = [Diagnostics.ProcessStartInfo]::new('cmd.exe', '/d /c "build\package\open.cmd > build\opened.txt 2>&1"')
  $start.UseShellExecute = $false
  $start.RedirectStandardInput = $true
  $start.WorkingDirectory = (Get-Location).Path
  $start.Environment['PATH'] = "$system\System32;$system;$system\System32\WindowsPowerShell\v1.0"
  foreach ($path in $start.Environment['PATH'].Split(';')) {
    if (Get-ChildItem $path -Filter 'node.*' -File) { throw 'This Windows has Node.js of its own, so this proves nothing.' }
  }
  $viewer = [Diagnostics.Process]::Start($start)
  $address = 'http://localhost:6106/'
  $isThere = $false
  for ($second = 0; $second -lt 60 -and -not $isThere; $second++) {
    Start-Sleep 1
    try { $isThere = (Invoke-WebRequest $address -TimeoutSec 5).StatusCode -eq 200 } catch { }
  }
  Get-Content build/opened.txt
  if (-not $isThere) { throw 'open.cmd does not open the Storybook.' }

  '== A browser that is slow to take a file holds up no other'
  $large = Get-ChildItem build/package/site/assets -Filter '*.js' | Sort-Object Length | Select-Object -Last 1
  $slow = [Net.Sockets.TcpClient]::new()
  $slow.ReceiveBufferSize = 4096
  $slow.Connect('localhost', 6106)
  $asks = [Text.Encoding]::ASCII.GetBytes("GET /assets/$($large.Name) HTTP/1.1`r`nHost: localhost:6106`r`n`r`n")
  $slow.GetStream().Write($asks, 0, $asks.Length)
  Start-Sleep 1
  # The canvas gives up after 8 seconds and then says that it has no data.
  try { $null = Invoke-WebRequest $address -TimeoutSec 5 } catch { throw "Everybody waits for the slow one: $_" } finally { $slow.Dispose() }

  '== What a person sees there'
  node scripts/ios/check-storybook.mjs "--at=$address"
} finally {
  if ($viewer) { $viewer.Kill($true) }
  Set-NetFirewallProfile -All -DefaultOutboundAction Allow
}
