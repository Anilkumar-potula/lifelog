# Start the LifeLog server automatically when you sign in to Windows (a shortcut in your Startup folder),
# so the installed LifeLog app always has its server running.
#   .\autostart.cmd install     start at sign-in, and start it now
#   .\autostart.cmd uninstall   stop it and don't start at sign-in any more
#   .\autostart.cmd status      is it set up and running?
# LIFELOG_PORT and LIFELOG_DATA are remembered when you install (run install again to change them).
param(
  [Parameter(Position = 0)][string]$Command,
  [int]$Port = 0,
  [string]$Data = '',
  [string]$Uv = ''
)
$ErrorActionPreference = 'Stop'

if ($Port -le 0) { $Port = if ($env:LIFELOG_PORT) { [int]$env:LIFELOG_PORT } else { 8765 } }
$Url = "http://localhost:$Port"
$Health = "http://127.0.0.1:$Port/api/health"
$AppDir = Join-Path $env:LOCALAPPDATA 'LifeLog'
$Log = Join-Path $AppDir 'LifeLog.log'
$Shortcut = Join-Path ([Environment]::GetFolderPath('Startup')) 'LifeLog server.lnk'
$Script = $MyInvocation.MyCommand.Path

function Test-LifeLog {
  try { (Invoke-RestMethod -Uri $Health -TimeoutSec 2 -UseBasicParsing).app -eq 'lifelog' } catch { $false }
}
function Find-Uv {
  $cmd = Get-Command uv -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  foreach ($p in "$env:USERPROFILE\.local\bin\uv.exe", "$env:USERPROFILE\.cargo\bin\uv.exe") {
    if (Test-Path $p) { return $p }
  }
  $null
}
# The background "run" processes started by this script (there should be at most one).
function Get-Runner {
  Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe' OR Name = 'pwsh.exe'" |
    Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -match 'autostart\.ps1"?\s+run\b' }
}
function Stop-Runner {
  $ErrorActionPreference = 'Continue'  # taskkill's messages aren't errors worth stopping for
  foreach ($p in @(Get-Runner)) {
    # /T also stops the server it started (uv and Python)
    & taskkill.exe /PID $p.ProcessId /T /F 2>&1 | Out-Null
  }
}
function Start-Runner([string]$Arguments) {
  $ps = (Get-Process -Id $PID).Path
  Start-Process -FilePath $ps -ArgumentList $Arguments -WindowStyle Hidden
}

# Runs the server and restarts it if it stops unexpectedly; the Startup shortcut runs this, hidden.
function Invoke-Run {
  if (-not $Uv) { $script:Uv = Find-Uv }
  if (-not $Uv) { throw "uv not found" }
  New-Item -ItemType Directory -Force -Path $AppDir | Out-Null
  $env:LIFELOG_PORT = "$Port"
  if ($Data) { $env:LIFELOG_DATA = $Data }
  $env:PYTHONIOENCODING = 'utf-8'
  $server = Join-Path $PSScriptRoot 'server'
  # cmd.exe appends the server's output and errors to one log. With /s, cmd drops the outer quotes and runs the rest as written.
  $line = '/d /s /c ""' + $Uv + '" run app.py >> "' + $Log + '" 2>&1"'
  while ($true) {
    Add-Content -Path $Log -Value "--- $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') starting LifeLog on port $Port"
    $p = Start-Process -FilePath "$env:ComSpec" -ArgumentList $line -WorkingDirectory $server -WindowStyle Hidden -PassThru -Wait
    if ($p.ExitCode -eq 0) { break }  # stopped on purpose
    Add-Content -Path $Log -Value "--- server stopped (exit code $($p.ExitCode)); restarting in 10 seconds"
    Start-Sleep -Seconds 10
  }
}

function Invoke-Install {
  $uvPath = Find-Uv
  if (-not $uvPath) {
    Write-Host "LifeLog's server needs uv. Install it with:  winget install astral-sh.uv" -ForegroundColor Red
    exit 1
  }
  if (-not (Get-Runner) -and (Test-LifeLog)) {
    Write-Host "LifeLog is already running at $Url (probably from startApp.cmd)." -ForegroundColor Red
    Write-Host "Stop it with Ctrl+C in its window, then run this again." -ForegroundColor Red
    exit 1
  }
  $dataArg = ''
  if ($env:LIFELOG_DATA) {
    $d = $env:LIFELOG_DATA
    if ($d.StartsWith('~')) { $d = $env:USERPROFILE + $d.Substring(1) }
    if (-not [IO.Path]::IsPathRooted($d)) { $d = Join-Path (Get-Location).Path $d }
    if ($d.EndsWith('\')) { $d += '.' }  # a trailing \ would escape the closing quote
    $dataArg = " -Data `"$d`""
  }
  $arguments = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$Script`" run -Port $Port -Uv `"$uvPath`"$dataArg"

  New-Item -ItemType Directory -Force -Path $AppDir | Out-Null
  $shell = New-Object -ComObject WScript.Shell
  $lnk = $shell.CreateShortcut($Shortcut)
  $lnk.TargetPath = (Get-Process -Id $PID).Path
  $lnk.Arguments = $arguments
  $lnk.WorkingDirectory = $PSScriptRoot
  $lnk.WindowStyle = 7  # minimised, so nothing flashes up at sign-in
  $lnk.Description = 'Starts the LifeLog server'
  $lnk.IconLocation = "$env:SystemRoot\System32\shell32.dll,13"
  $lnk.Save()

  Stop-Runner  # restart with the new settings
  Start-Runner $arguments
  Write-Host -NoNewline "Starting LifeLog"
  for ($i = 0; $i -lt 120; $i++) {
    if (Test-LifeLog) {
      Write-Host ""
      Write-Host "LifeLog now starts when you sign in. It's running at $Url"
      Write-Host "Log: $Log"
      return
    }
    Write-Host -NoNewline "."
    Start-Sleep -Milliseconds 500
  }
  Write-Host ""
  Write-Host "It's set up, but the server didn't answer within a minute. See $Log" -ForegroundColor Red
  exit 1
}

function Invoke-Uninstall {
  Stop-Runner
  Remove-Item -Force -ErrorAction SilentlyContinue $Shortcut
  Write-Host "LifeLog no longer starts at sign-in, and its background server is stopped."
  Write-Host "You can still start it by hand with startApp.cmd"
}

function Show-Status {
  if (Test-Path $Shortcut) { Write-Host "Starts at sign-in: yes ($Shortcut)" } else { Write-Host "Starts at sign-in: no" }
  if (Test-LifeLog) { Write-Host "Running: yes, at $Url" } else { Write-Host "Running: no (nothing answering at $Url)" }
  Write-Host "Log: $Log"
}

switch ($Command) {
  'install' { Invoke-Install }
  'uninstall' { Invoke-Uninstall }
  'status' { Show-Status }
  'run' { Invoke-Run }
  default {
    Get-Content $Script -TotalCount 6 | ForEach-Object { $_ -replace '^# ?', '' }
    exit 1
  }
}
