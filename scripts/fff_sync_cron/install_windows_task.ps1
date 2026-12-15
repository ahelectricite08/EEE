# Installe la sync FFF au démarrage de session (une fois, puis terminé).
# Plus de cron toutes les 2 h — le PC n'a pas besoin de rester allumé.
#
# Usage (PowerShell) :
#   .\install_windows_task.ps1
#   .\install_windows_task.ps1 -Uninstall
#   .\install_windows_task.ps1 -NoDesktopShortcut
param(
  [switch]$Uninstall,
  [switch]$NoDesktopShortcut
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$RunPs1 = Join-Path $Root 'run.ps1'
$SyncBat = Join-Path $Root 'sync_now.bat'
$TaskLogon = 'DVCR-FFF-Sync-Logon'
# Anciennes tâches (cron 2 h / week-end) — toujours désinstallées
$LegacyTasks = @('DVCR-FFF-Sync-Baseline', 'DVCR-FFF-Sync-Weekend')

if (-not (Test-Path $RunPs1)) {
  throw "run.ps1 introuvable : $RunPs1"
}
if (-not (Test-Path $SyncBat)) {
  throw "sync_now.bat introuvable : $SyncBat"
}

$sa = Join-Path $env:USERPROFILE '.dvcr\firebase-adminsdk.json'
if (-not (Test-Path $sa)) {
  Write-Warning "Service account manquant : $sa — la tâche tournera mais échouera sans credentials."
}

function Remove-DvcrFffTask([string]$Name) {
  $existing = Get-ScheduledTask -TaskName $Name -ErrorAction SilentlyContinue
  if ($existing) {
    Unregister-ScheduledTask -TaskName $Name -Confirm:$false
    Write-Host "Supprimé : $Name"
  }
}

function Remove-DesktopShortcut {
  $desktop = [Environment]::GetFolderPath('Desktop')
  $lnk = Join-Path $desktop 'DVCR Sync FFF.lnk'
  if (Test-Path $lnk) {
    Remove-Item -Force $lnk
    Write-Host "Raccourci Bureau supprimé : $lnk"
  }
}

function New-DesktopShortcut {
  $desktop = [Environment]::GetFolderPath('Desktop')
  $lnkPath = Join-Path $desktop 'DVCR Sync FFF.lnk'
  $wsh = New-Object -ComObject WScript.Shell
  $shortcut = $wsh.CreateShortcut($lnkPath)
  $shortcut.TargetPath = $SyncBat
  $shortcut.WorkingDirectory = $Root
  $shortcut.WindowStyle = 1
  $shortcut.Description = 'DVCR — lancer une sync FFF (une fois, puis fermeture)'
  $shortcut.Save()
  Write-Host "Raccourci Bureau : $lnkPath"
}

foreach ($name in $LegacyTasks) {
  Remove-DvcrFffTask $name
}
Remove-DvcrFffTask $TaskLogon

if ($Uninstall) {
  Remove-DesktopShortcut
  Write-Host "Désinstallé (tâches + raccourci Bureau)."
  return
}

$action = New-ScheduledTaskAction `
  -Execute 'powershell.exe' `
  -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$RunPs1`""

$trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME

$settings = New-ScheduledTaskSettingsSet `
  -AllowStartIfOnBatteries `
  -DontStopIfGoingOnBatteries `
  -StartWhenAvailable `
  -MultipleInstances IgnoreNew `
  -ExecutionTimeLimit (New-TimeSpan -Minutes 20)

$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Limited

Register-ScheduledTask `
  -TaskName $TaskLogon `
  -Action $action `
  -Trigger $trigger `
  -Settings $settings `
  -Principal $principal `
  -Description 'DVCR FFF sync une fois à la connexion Windows — run_fff_sync_now.js' | Out-Null

if (-not $NoDesktopShortcut) {
  New-DesktopShortcut
}

Write-Host ""
Write-Host "Installé :"
Write-Host "  - $TaskLogon (à chaque ouverture de session, une fois)"
Write-Host "  - Anciennes tâches 2 h / week-end : supprimées"
Write-Host "Manuel : double-clic sur sync_now.bat ou raccourci Bureau « DVCR Sync FFF »"
Write-Host "Test   : powershell -File `"$RunPs1`" -DryRun"
Write-Host "Logs   : $(Join-Path $Root 'logs')"
