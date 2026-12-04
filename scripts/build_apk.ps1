param(
  [ValidateSet('debug', 'release')]
  [string]$Mode = 'debug'
)

$ErrorActionPreference = 'Stop'
$physicalRoot = Split-Path -Parent $PSScriptRoot
$repoRoot = $physicalRoot
$mappedDrive = $null
if ($physicalRoot.Contains(' ')) {
  $mappedDrive = 'Q:'
  if (Test-Path "$mappedDrive\") {
    throw "$mappedDrive is already in use; choose another temporary drive in scripts/build_apk.ps1"
  }
  cmd /c "subst $mappedDrive `"$physicalRoot`""
  $repoRoot = "$mappedDrive\"
}
$flutter = Join-Path $repoRoot '.tooling\flutter\bin\flutter.bat'
$evidence = Join-Path $repoRoot 'build\logs'
New-Item -ItemType Directory -Force -Path $evidence | Out-Null

$env:PUB_CACHE = Join-Path $repoRoot '.tooling\pub-cache'
$env:USERPROFILE = Join-Path $repoRoot '.tooling\userprofile'
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
$env:LOCALAPPDATA = Join-Path $env:USERPROFILE 'AppData\Local'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$env:JAVA_HOME = Join-Path $repoRoot '.tooling\jdk'
$env:ANDROID_HOME = Join-Path $repoRoot '.tooling\android-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:GRADLE_USER_HOME = Join-Path $repoRoot '.tooling\gradle-home'
$env:Path = "$(Join-Path $env:JAVA_HOME 'bin');$(Join-Path $env:ANDROID_HOME 'platform-tools');$env:Path"

if (-not (Test-Path -LiteralPath (Join-Path $env:JAVA_HOME 'bin\java.exe'))) {
  throw 'Project-local JDK is missing. Run scripts/setup_android_toolchain.ps1 first.'
}
if (-not (Test-Path -LiteralPath (Join-Path $env:ANDROID_HOME 'cmdline-tools\latest\bin\sdkmanager.bat'))) {
  throw 'Project-local Android SDK is missing. Run scripts/setup_android_toolchain.ps1 first.'
}

try {
  Push-Location $repoRoot
  & $flutter pub get
  if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed with exit code $LASTEXITCODE" }
  $log = Join-Path $evidence "build_${Mode}_apk.log"
  $ErrorActionPreference = 'Continue'
  & $flutter build apk "--$Mode" *>&1 | Tee-Object -FilePath $log
  $buildExitCode = $LASTEXITCODE
  $ErrorActionPreference = 'Stop'
  Add-Content -LiteralPath $log -Value "EXIT CODE: $buildExitCode"
  if ($buildExitCode -ne 0) {
    throw "APK build failed with exit code $buildExitCode; see $log"
  }
  $apk = Join-Path $repoRoot "build\app\outputs\flutter-apk\app-$Mode.apk"
  Get-FileHash -Algorithm SHA256 -LiteralPath $apk |
    Format-List | Out-File -LiteralPath (Join-Path $evidence "app-$Mode.sha256.txt")
  $apkSigner = Join-Path $env:ANDROID_HOME 'build-tools\36.0.0\apksigner.bat'
  $signatureLog = Join-Path $evidence "app-$Mode-signature.log"
  $ErrorActionPreference = 'Continue'
  & $apkSigner verify --verbose --print-certs $apk *>&1 | Tee-Object -FilePath $signatureLog
  $signatureExitCode = $LASTEXITCODE
  $ErrorActionPreference = 'Stop'
  Add-Content -LiteralPath $signatureLog -Value "EXIT CODE: $signatureExitCode"
  if ($Mode -eq 'debug' -and $signatureExitCode -ne 0) {
    throw "Debug APK signature verification failed; see $signatureLog"
  }
  if ($Mode -eq 'release' -and $signatureExitCode -ne 0) {
    Write-Warning 'Release APK is intentionally unsigned; configure an external production keystore before distribution.'
  }
} finally {
  if ((Get-Location).Path -ne $physicalRoot) { Pop-Location }
  if ($null -ne $mappedDrive) { cmd /c "subst $mappedDrive /d" }
}
