param(
  [ValidateRange(1024, 65535)]
  [int]$Port = 7357
)

$ErrorActionPreference = 'Stop'
$physicalRoot = Split-Path -Parent $PSScriptRoot
$repoRoot = $physicalRoot
$mappedDrive = $null
if ($physicalRoot.Contains(' ')) {
  $mappedDrive = 'Q:'
  if (Test-Path "$mappedDrive\") { throw "$mappedDrive is already in use" }
  cmd /c "subst $mappedDrive `"$physicalRoot`""
  $repoRoot = "$mappedDrive\"
}
$env:PUB_CACHE = Join-Path $repoRoot '.tooling\pub-cache'
$env:USERPROFILE = Join-Path $repoRoot '.tooling\userprofile'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$flutter = Join-Path $repoRoot '.tooling\flutter\bin\flutter.bat'

try {
  Push-Location $repoRoot
  Write-Output "Aurum Ledger preview: http://127.0.0.1:$Port"
  & $flutter run -d web-server --web-hostname 127.0.0.1 --web-port $Port
} finally {
  if ((Get-Location).Path -ne $physicalRoot) { Pop-Location }
  if ($null -ne $mappedDrive) { cmd /c "subst $mappedDrive /d" }
}
