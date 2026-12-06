# Start LifeLog on Windows: runs the local server (SQLite database + attachments) and opens the app in your browser.
#   .\startApp.cmd                              start on http://localhost:8765 (or double-click startApp.cmd)
#   $env:LIFELOG_PORT = 9000; .\startApp.cmd     use another port
#   $env:LIFELOG_DATA = "D:\LifeLogData"; .\startApp.cmd   keep the database somewhere else
#   $env:NO_BROWSER = 1; .\startApp.cmd          don't open the browser
# Press Ctrl+C to stop the server.
$ErrorActionPreference = 'Stop'

$Port = if ($env:LIFELOG_PORT) { [int]$env:LIFELOG_PORT } else { 8765 }
$Url = "http://localhost:$Port"
$Health = "http://127.0.0.1:$Port/api/health"

function Test-LifeLog {
  try { (Invoke-RestMethod -Uri $Health -TimeoutSec 2 -UseBasicParsing).app -eq 'lifelog' } catch { $false }
}
function Open-Browser { if (-not $env:NO_BROWSER) { Start-Process $Url } }
function Find-Uv {
  $cmd = Get-Command uv -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  foreach ($p in "$env:USERPROFILE\.local\bin\uv.exe", "$env:USERPROFILE\.cargo\bin\uv.exe") {
    if (Test-Path $p) { return $p }
  }
  $null
}

# Already running? Just open it.
if (Test-LifeLog) {
  Write-Host "LifeLog is already running at $Url"
  Open-Browser
  exit 0
}

# Something else on the port?
if (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue) {
  Write-Host "Port $Port is in use by another program. Try:  `$env:LIFELOG_PORT = 8766; .\startApp.cmd" -ForegroundColor Red
  exit 1
}

$Uv = Find-Uv
if (-not $Uv) {
  Write-Host "LifeLog's server needs uv (it installs Python and the server's packages)." -ForegroundColor Red
  Write-Host "Install it with:  winget install astral-sh.uv   or see https://docs.astral.sh/uv/" -ForegroundColor Red
  exit 1
}

# A relative LIFELOG_DATA means relative to where you ran this script, not the server folder
if ($env:LIFELOG_DATA -and -not [IO.Path]::IsPathRooted($env:LIFELOG_DATA) -and -not $env:LIFELOG_DATA.StartsWith('~')) {
  $env:LIFELOG_DATA = Join-Path (Get-Location).Path $env:LIFELOG_DATA
}
$env:LIFELOG_PORT = "$Port"

# Open the browser once the server answers (the first run takes longer while uv installs packages).
if (-not $env:NO_BROWSER) {
  $null = Start-Job -ArgumentList $Health, $Url -ScriptBlock {
    param($Health, $Url)
    for ($i = 0; $i -lt 120; $i++) {
      try { if ((Invoke-RestMethod -Uri $Health -TimeoutSec 2 -UseBasicParsing).app -eq 'lifelog') { Start-Process $Url; return } } catch {}
      Start-Sleep -Milliseconds 500
    }
  }
}

Set-Location (Join-Path $PSScriptRoot 'server')
& $Uv run app.py
exit $LASTEXITCODE
