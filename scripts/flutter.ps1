# Runs the project-local Flutter SDK with any arguments, e.g.
#   .\scripts\flutter.ps1 test
#   .\scripts\flutter.ps1 analyze
# Windows native build hooks fail on paths containing spaces, so the repository
# is temporarily mapped to a free drive letter for the duration of the command.
$ErrorActionPreference = 'Stop'
$physicalRoot = Split-Path -Parent $PSScriptRoot
$repoRoot = $physicalRoot
$mapped = $null
if ($physicalRoot.Contains(' ')) {
  $mapped = @('Q:', 'R:', 'S:', 'T:') | Where-Object { -not (Test-Path "$_\") } | Select-Object -First 1
  if ($null -eq $mapped) { throw 'No free drive letter (Q-T) to map the repository' }
  cmd /c "subst $mapped `"$physicalRoot`"" | Out-Null
  $repoRoot = "$mapped\"
}
$env:PUB_CACHE = Join-Path $repoRoot '.tooling\pub-cache'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$localJdk = Join-Path $repoRoot '.tooling\jdk'
if (Test-Path -LiteralPath (Join-Path $localJdk 'bin\java.exe')) {
  $env:JAVA_HOME = $localJdk
  $env:Path = "$(Join-Path $localJdk 'bin');$env:Path"
}
$sdk = Join-Path $repoRoot '.tooling\android-sdk'
if (Test-Path -LiteralPath $sdk) {
  $env:ANDROID_HOME = $sdk
  $env:ANDROID_SDK_ROOT = $sdk
  $env:GRADLE_USER_HOME = Join-Path $repoRoot '.tooling\gradle-home'
}
$exitCode = 1
try {
  Push-Location $repoRoot
  & (Join-Path $repoRoot '.tooling\flutter\bin\flutter.bat') @args
  $exitCode = $LASTEXITCODE
} finally {
  Pop-Location
  if ($null -ne $mapped) { cmd /c "subst $mapped /D" | Out-Null }
}
exit $exitCode
