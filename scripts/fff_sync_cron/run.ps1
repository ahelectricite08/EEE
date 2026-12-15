# Lance le courier FFF hors GCP (même merge que fff_sync.js).
# Usage :
#   .\run.ps1
#   .\run.ps1 -DryRun
#   .\run.ps1 -NoPronos
param(
  [switch]$DryRun,
  [switch]$NoPronos
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Resolve-Path (Join-Path $Root '..\..')
$FunctionsDir = Join-Path $RepoRoot 'functions'

$saCandidates = @(
  $env:GOOGLE_APPLICATION_CREDENTIALS,
  (Join-Path $Root 'secrets\firebase-adminsdk.json'),
  (Join-Path $env:USERPROFILE '.dvcr\firebase-adminsdk.json'),
  (Join-Path $FunctionsDir 'serviceAccountKey.json')
) | Where-Object { $_ -and $_.Trim() -ne '' }

$sa = $saCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $sa) {
  throw 'Pas de service account : GOOGLE_APPLICATION_CREDENTIALS ou %USERPROFILE%\.dvcr\firebase-adminsdk.json'
}
$env:GOOGLE_APPLICATION_CREDENTIALS = $sa

$LogDir = if ($env:FFF_SYNC_LOG_DIR) { $env:FFF_SYNC_LOG_DIR } else { Join-Path $Root 'logs' }
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddTHHmmssZ')
$logFile = Join-Path $LogDir "fff_sync_$stamp.log"

$argsList = @('scripts/run_fff_sync_now.js')
if ($DryRun) { $argsList += '--dry-run' }
if ($NoPronos) { $argsList += '--no-pronos' }

Push-Location $FunctionsDir
try {
  "=== FFF sync start $stamp ===" | Tee-Object -FilePath $logFile -Append
  "credentials=$(Split-Path -Leaf $sa)" | Tee-Object -FilePath $logFile -Append
  # Node envoie parfois des DeprecationWarning sur stderr : ne pas faire
  # échouer le wrapper PowerShell pour ça — seul $LASTEXITCODE compte.
  $prevEap = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  & node @argsList 2>&1 | Tee-Object -FilePath $logFile -Append
  $code = $LASTEXITCODE
  $ErrorActionPreference = $prevEap
  "=== FFF sync end exit=$code ===" | Tee-Object -FilePath $logFile -Append
  if ($null -eq $code) { $code = 0 }
  if ($code -ne 0) { exit $code }
} finally {
  Pop-Location
}

Get-ChildItem $LogDir -Filter 'fff_sync_*.log' -ErrorAction SilentlyContinue |
  Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-30) } |
  Remove-Item -Force -ErrorAction SilentlyContinue
