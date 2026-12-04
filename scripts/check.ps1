param(
  [ValidateSet('All', 'Environment')]
  [string]$Mode = 'All'
)

$ErrorActionPreference = 'Stop'
$physicalRoot = Split-Path -Parent $PSScriptRoot
$repoRoot = $physicalRoot
$mappedDrive = $null
if ($physicalRoot.Contains(' ')) {
  $mappedDrive = 'Q:'
  if (Test-Path "$mappedDrive\") {
    throw "$mappedDrive is already in use; choose another temporary drive in scripts/check.ps1"
  }
  cmd /c "subst $mappedDrive `"$physicalRoot`""
  $repoRoot = "$mappedDrive\"
}
$flutter = Join-Path $repoRoot '.tooling\flutter\bin\flutter.bat'
$dart = Join-Path $repoRoot '.tooling\flutter\bin\dart.bat'
$evidence = Join-Path $repoRoot 'build\logs'

New-Item -ItemType Directory -Force -Path $evidence | Out-Null
$env:PUB_CACHE = Join-Path $repoRoot '.tooling\pub-cache'
$env:USERPROFILE = Join-Path $repoRoot '.tooling\userprofile'
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
$env:LOCALAPPDATA = Join-Path $env:USERPROFILE 'AppData\Local'
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$localJdk = Join-Path $repoRoot '.tooling\jdk'
$localAndroidSdk = Join-Path $repoRoot '.tooling\android-sdk'
if (Test-Path -LiteralPath (Join-Path $localJdk 'bin\java.exe')) {
  $env:JAVA_HOME = $localJdk
  $env:Path = "$(Join-Path $localJdk 'bin');$env:Path"
}
if (Test-Path -LiteralPath (Join-Path $localAndroidSdk 'cmdline-tools\latest\bin\sdkmanager.bat')) {
  $env:ANDROID_HOME = $localAndroidSdk
  $env:ANDROID_SDK_ROOT = $localAndroidSdk
  $env:GRADLE_USER_HOME = Join-Path $repoRoot '.tooling\gradle-home'
  $env:Path = "$(Join-Path $localAndroidSdk 'platform-tools');$env:Path"
}

function Invoke-Logged {
  param([string]$Name, [scriptblock]$Command)
  $log = Join-Path $evidence "$Name.log"
  & $Command *>&1 | Tee-Object -FilePath $log
  if ($LASTEXITCODE -ne 0) {
    throw "$Name failed with exit code $LASTEXITCODE; see $log"
  }
}

try {
  Push-Location $repoRoot
  Invoke-Logged 'environment' {
    Write-Output "OS: $([System.Environment]::OSVersion.VersionString)"
    & $flutter --version
    & git --version
    foreach ($tool in @('java', 'adb')) {
      $command = Get-Command $tool -ErrorAction SilentlyContinue
      if ($null -eq $command) {
        Write-Output "$tool`: NOT FOUND ON PATH"
      } else {
        Write-Output "$tool`: $($command.Source)"
      }
    }
  }
  if ($Mode -eq 'Environment') { return }
  Invoke-Logged 'pub_get' { & $flutter pub get }
  Invoke-Logged 'format' {
    & $dart format --output=none --set-exit-if-changed lib test
  }
  Invoke-Logged 'analyze' { & $flutter analyze }
  Invoke-Logged 'test' { & $flutter test --reporter expanded }
} finally {
  if ((Get-Location).Path -ne $physicalRoot) { Pop-Location }
  if ($null -ne $mappedDrive) { cmd /c "subst $mappedDrive /d" }
}
