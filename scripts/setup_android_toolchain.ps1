param()

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$toolingRoot = Join-Path $repoRoot '.tooling'
$downloads = Join-Path $toolingRoot 'downloads'
$installTemp = Join-Path $toolingRoot 'install-temp'
$jdkRoot = Join-Path $toolingRoot 'jdk'
$androidRoot = Join-Path $toolingRoot 'android-sdk'
$commandLineTools = Join-Path $androidRoot 'cmdline-tools\latest'

$jdkArchive = Join-Path $downloads 'temurin-jdk-17-windows-x64.zip'
$androidArchive = Join-Path $downloads 'commandlinetools-win-15859902_latest.zip'
$androidToolsUrl = 'https://dl.google.com/android/repository/commandlinetools-win-15859902_latest.zip'
$androidToolsSha256 = '90ae805d20434428bffcb699c290860f19bb5f66a67e6b330067e3de801fb04a'
$jdkUrl = 'https://api.adoptium.net/v3/binary/latest/17/ga/windows/x64/jdk/hotspot/normal/eclipse?project=jdk'

New-Item -ItemType Directory -Force -Path $downloads | Out-Null
New-Item -ItemType Directory -Force -Path $installTemp | Out-Null

function Get-Archive {
  param(
    [string]$Uri,
    [string]$Destination
  )
  if (Test-Path -LiteralPath $Destination) { return }
  & curl.exe --fail --location --retry 3 --output $Destination $Uri
  if ($LASTEXITCODE -ne 0) { throw "Download failed: $Uri" }
}

if (-not (Test-Path -LiteralPath (Join-Path $jdkRoot 'bin\java.exe'))) {
  if (Test-Path -LiteralPath $jdkRoot) {
    throw "Incomplete JDK directory already exists: $jdkRoot"
  }
  Get-Archive -Uri $jdkUrl -Destination $jdkArchive
  $jdkStage = Join-Path $installTemp 'jdk'
  if (Test-Path -LiteralPath $jdkStage) {
    throw "JDK staging directory already exists: $jdkStage"
  }
  Expand-Archive -LiteralPath $jdkArchive -DestinationPath $jdkStage
  $jdkChildren = @(Get-ChildItem -LiteralPath $jdkStage -Directory)
  if ($jdkChildren.Count -ne 1) { throw 'Expected one top-level directory in the JDK archive.' }
  Move-Item -LiteralPath $jdkChildren[0].FullName -Destination $jdkRoot
}

if (-not (Test-Path -LiteralPath (Join-Path $commandLineTools 'bin\sdkmanager.bat'))) {
  if (Test-Path -LiteralPath $commandLineTools) {
    throw "Incomplete Android command-line tools directory already exists: $commandLineTools"
  }
  Get-Archive -Uri $androidToolsUrl -Destination $androidArchive
  $actualHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $androidArchive).Hash.ToLowerInvariant()
  if ($actualHash -ne $androidToolsSha256) {
    throw "Android command-line tools checksum mismatch: $actualHash"
  }
  $androidStage = Join-Path $installTemp 'android-command-line-tools'
  if (Test-Path -LiteralPath $androidStage) {
    throw "Android staging directory already exists: $androidStage"
  }
  Expand-Archive -LiteralPath $androidArchive -DestinationPath $androidStage
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $commandLineTools) | Out-Null
  Move-Item -LiteralPath (Join-Path $androidStage 'cmdline-tools') -Destination $commandLineTools
}

$env:JAVA_HOME = $jdkRoot
$env:ANDROID_HOME = $androidRoot
$env:ANDROID_SDK_ROOT = $androidRoot
$env:GRADLE_USER_HOME = Join-Path $toolingRoot 'gradle-home'
$env:Path = "$(Join-Path $jdkRoot 'bin');$(Join-Path $androidRoot 'platform-tools');$env:Path"
$sdkManager = Join-Path $commandLineTools 'bin\sdkmanager.bat'

1..200 | ForEach-Object { 'y' } | & $sdkManager --sdk_root=$androidRoot --licenses
if ($LASTEXITCODE -ne 0) { throw 'Android SDK license acceptance failed.' }

& $sdkManager --sdk_root=$androidRoot `
  'platform-tools' `
  'platforms;android-35' `
  'platforms;android-36' `
  'build-tools;36.0.0' `
  'cmake;3.22.1' `
  'ndk;28.2.13676358'
if ($LASTEXITCODE -ne 0) { throw 'Android SDK package installation failed.' }

& (Join-Path $jdkRoot 'bin\java.exe') -version
& $sdkManager --sdk_root=$androidRoot --list_installed
