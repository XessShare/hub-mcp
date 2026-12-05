<#
.SYNOPSIS
  Control-Plane-Client für Windows 11 (laptop02, JNS-Windows).

.DESCRIPTION
  Standard ist NUR PRÜFEN (read-only). Erst mit -Apply wird etwas verändert.
  Schritte: 1 Pakete (winget) · 2 SSH-Key pro Gerät · 3 SSH-Config-Include · 4 ctl-Wrapper · 5 Mesh-Status
  Kein Tailscale SSH (Steckbrief Regel 3). Keine Secrets in Dateien.

.EXAMPLE
  pwsh -File .\bootstrap.ps1                 # prüfen
  pwsh -File .\bootstrap.ps1 -Apply          # anwenden
  pwsh -File .\bootstrap.ps1 -Apply -WithEditor
#>
[CmdletBinding()]
param(
  [switch]$Apply,
  [string]$Device = $env:COMPUTERNAME,
  [switch]$WithEditor      # zusätzlich VS Code installieren
)
$ErrorActionPreference = 'Stop'

$CpRoot  = Split-Path -Parent $PSScriptRoot
$SshDir  = Join-Path $HOME '.ssh'
$Key     = Join-Path $SshDir 'id_ed25519_jj'
$ConfSrc = Join-Path $CpRoot 'ssh\jj-controlplane.conf'
$ConfDst = Join-Path $SshDir 'config.d\jj-controlplane.conf'
$Stamp   = Get-Date -Format 'yyyyMMdd-HHmmss'
$BinDir  = Join-Path $HOME 'bin'

function Ok($m)   { Write-Host "  [ok]    $m" -ForegroundColor Green }
function Miss($m) { Write-Host "  [fehlt] $m" -ForegroundColor Yellow }
function Act($m)  { Write-Host "  [tue]   $m" -ForegroundColor Cyan }

$mode = if ($Apply) { 'ANWENDEN' } else { 'PRÜFEN' }
Write-Host "== Windows-Client · Gerät: $Device · Modus: $mode"

# --- 1. Pakete --------------------------------------------------------------
Write-Host '== 1. Pakete'
$pkgs = [ordered]@{
  'git'  = 'Git.Git'
  'pwsh' = 'Microsoft.PowerShell'
  'wt'   = 'Microsoft.WindowsTerminal'
}
if ($WithEditor) { $pkgs['code'] = 'Microsoft.VisualStudioCode' }

$haveWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)
if (-not $haveWinget) { Miss 'winget (App Installer aus dem Microsoft Store)' }
foreach ($cmd in $pkgs.Keys) {
  if (Get-Command $cmd -ErrorAction SilentlyContinue) { Ok $cmd }
  else {
    Miss "$cmd ($($pkgs[$cmd]))"
    if ($Apply -and $haveWinget) {
      Act "winget install $($pkgs[$cmd])"
      winget install --id $pkgs[$cmd] --exact --silent --accept-package-agreements --accept-source-agreements
    }
  }
}
# OpenSSH-Client ist in Win11 enthalten
if (Get-Command ssh -ErrorAction SilentlyContinue) { Ok "ssh ($((ssh -V) 2>&1))" }
else { Miss 'OpenSSH-Client: Einstellungen → System → Optionale Features → "OpenSSH-Client"' }

# ssh-agent-Dienst (Ändern braucht Admin → nur Hinweis)
$agent = Get-Service ssh-agent -ErrorAction SilentlyContinue
if ($agent -and $agent.Status -eq 'Running') { Ok 'ssh-agent läuft' }
else {
  Miss 'ssh-agent läuft nicht. Als Admin einmalig:'
  Write-Host '          Set-Service ssh-agent -StartupType Automatic; Start-Service ssh-agent'
}

# --- 2. SSH-Key -------------------------------------------------------------
Write-Host "== 2. SSH-Key ($Key)"
if (Test-Path $Key) { Ok "vorhanden: $((ssh-keygen -lf "$Key.pub") 2>&1)" }
elseif ($Apply) {
  New-Item -ItemType Directory -Force -Path $SshDir | Out-Null
  Act 'erzeuge Key (Passphrase wird abgefragt – bitte setzen)'
  ssh-keygen -t ed25519 -f $Key -C "jonas@$Device-$(Get-Date -Format yyyyMMdd)"
  if ($agent -and $agent.Status -eq 'Running') { ssh-add $Key }
}
else { Miss 'Key fehlt' }

# --- 3. SSH-Config ----------------------------------------------------------
Write-Host '== 3. SSH-Config'
$srcText = (Get-Content -Raw $ConfSrc) -replace "`r`n", "`n"
$dstText = if (Test-Path $ConfDst) { (Get-Content -Raw $ConfDst) -replace "`r`n", "`n" } else { $null }
if ($dstText -eq $srcText) { Ok "$ConfDst aktuell" }
elseif ($Apply) {
  New-Item -ItemType Directory -Force -Path (Split-Path $ConfDst) | Out-Null
  if (Test-Path $ConfDst) { Copy-Item $ConfDst "$ConfDst.bak-$Stamp"; Act "Backup $ConfDst.bak-$Stamp" }
  # ohne BOM schreiben – OpenSSH mag kein BOM
  [IO.File]::WriteAllText($ConfDst, $srcText, (New-Object Text.UTF8Encoding $false))
  Act "kopiert → $ConfDst"
}
else { Miss "$ConfDst fehlt oder veraltet" }

$userConf = Join-Path $SshDir 'config'
$hasInclude = (Test-Path $userConf) -and (Select-String -Path $userConf -Pattern '^\s*Include\s+config\.d/\*\.conf' -Quiet)
if ($hasInclude) { Ok 'Include in ~/.ssh/config vorhanden' }
elseif ($Apply) {
  $old = if (Test-Path $userConf) { Copy-Item $userConf "$userConf.bak-$Stamp"; Get-Content -Raw $userConf } else { '' }
  [IO.File]::WriteAllText($userConf, "Include config.d/*.conf`n`n$old", (New-Object Text.UTF8Encoding $false))
  Act "Include oben eingetragen (Backup config.bak-$Stamp)"
}
else { Miss 'Include-Zeile fehlt in ~/.ssh/config' }

# --- 4. ctl-Wrapper ---------------------------------------------------------
Write-Host '== 4. ctl-Wrapper'
$wrapSrc = Join-Path $PSScriptRoot 'ctl.ps1'
$wrapDst = Join-Path $BinDir 'ctl.ps1'
if ((Test-Path $wrapDst) -and ((Get-FileHash $wrapSrc).Hash -eq (Get-FileHash $wrapDst).Hash)) { Ok "ctl → $wrapDst" }
elseif ($Apply) {
  New-Item -ItemType Directory -Force -Path $BinDir | Out-Null
  Copy-Item $wrapSrc $wrapDst -Force; Act "ctl → $wrapDst"
}
else { Miss "ctl-Wrapper nicht in $BinDir" }
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if ($userPath -split ';' -contains $BinDir) { Ok "$BinDir im PATH" }
elseif ($Apply) {
  [Environment]::SetEnvironmentVariable('Path', "$userPath;$BinDir", 'User'); Act "$BinDir zum Benutzer-PATH (neues Terminal öffnen)"
}
else { Miss "$BinDir nicht im Benutzer-PATH" }

# --- 5. Mesh (nur prüfen) ----------------------------------------------------
Write-Host '== 5. Mesh'
if (Get-Command tailscale -ErrorAction SilentlyContinue) {
  tailscale status --peers=false 2>&1 | Select-Object -First 3 | ForEach-Object { "  $_" }
  $ssh = (tailscale debug prefs 2>$null | ConvertFrom-Json -ErrorAction SilentlyContinue).RunSSH
  if ($ssh -eq $true) { Miss 'RunSSH=True – widerspricht Regel 3 (nur melden, nicht geändert)' } elseif ($ssh -eq $false) { Ok 'RunSSH=False' }
}
elseif (Get-Command netbird -ErrorAction SilentlyContinue) { netbird status 2>&1 | Select-Object -First 5 }
else { Miss 'kein Mesh-Client gefunden' }

Write-Host ''
if (Test-Path "$Key.pub") {
  Write-Host 'Öffentlicher Key dieses Geräts (auf Zielhosts in ~/.ssh/authorized_keys eintragen):'
  Get-Content "$Key.pub"
}
if (-not $Apply) { Write-Host 'Nur geprüft. Zum Anwenden: -Apply' }
