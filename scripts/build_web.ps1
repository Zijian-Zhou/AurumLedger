param()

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
$flutter = Join-Path $repoRoot '.tooling\flutter\bin\flutter.bat'
$evidence = Join-Path $repoRoot 'build\logs'
New-Item -ItemType Directory -Force -Path $evidence | Out-Null
$env:PUB_CACHE = Join-Path $repoRoot '.tooling\pub-cache'
$env:USERPROFILE = Join-Path $repoRoot '.tooling\userprofile'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'

try {
  Push-Location $repoRoot
  $log = Join-Path $evidence 'build_web.log'
  $ErrorActionPreference = 'Continue'
  & $flutter build web --release --no-wasm-dry-run --no-web-resources-cdn *>&1 | Tee-Object -FilePath $log
  $buildExitCode = $LASTEXITCODE
  $ErrorActionPreference = 'Stop'
  Add-Content -LiteralPath $log -Value "EXIT CODE: $buildExitCode"
  if ($buildExitCode -ne 0) { throw "Web build failed; see $log" }
  Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $repoRoot 'build\web\main.dart.js') |
    Format-List | Out-File -LiteralPath (Join-Path $evidence 'web-main.sha256.txt')
} finally {
  if ((Get-Location).Path -ne $physicalRoot) { Pop-Location }
  if ($null -ne $mappedDrive) { cmd /c "subst $mappedDrive /d" }
}
