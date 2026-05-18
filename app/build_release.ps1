# Build Release Script for Wide_send
# ------------------------------------------------------------
# This script automates:
#   1. Flutter Windows release build → MSI via WiX
#   2. Flutter Android release APK signing
#   3. Optional ADB deployment of the APK
# ------------------------------------------------------------

param(
    [switch]$NoInstall   # Skip ADB install if you only need artefacts
)

function Run-Flutter([string]$args) {
    Write-Host "Running: flutter $args"
    flutter $args
    if ($LASTEXITCODE -ne 0) { throw "Flutter command failed: $args" }
}

function Build-WindowsInstaller {
    Write-Host "`n=== Building Windows MSI Installer ===`n"
    # Build Windows desktop bundle (release)
    Run-Flutter "build windows --release"

    # Prepare WiX source (WXS)
    $wxs = @"<?xml version='1.0' encoding='UTF-8'?>
<Wix xmlns='http://schemas.microsoft.com/wix/2006/wi'>
  <Product Id='*' Name='LocalSend' Language='1033' Version='1.0.0' Manufacturer='AntiGravity' UpgradeCode='$(New-Guid)'>
    <Package InstallerVersion='500' Compressed='yes' InstallScope='perMachine' />
    <Media Id='1' Cabinet='media.cab' EmbedCab='yes' />
    <Directory Id='TARGETDIR' Name='SourceDir'>
      <Directory Id='ProgramFilesFolder'>
        <Directory Id='INSTALLFOLDER' Name='LocalSend'>
          <Component Id='AppFiles' Guid='$(New-Guid)'>
            <File Source='$(Resolve-Path .\build\windows\x64\runner\Release\LocalSend.exe')' KeyPath='yes' />
          </Component>
        </Directory>
      </Directory>
    </Directory>
    <Feature Id='DefaultFeature' Level='1' Title='LocalSend'>
      <ComponentRef Id='AppFiles' />
    </Feature>
  </Product>
</Wix>
"@
    $wxsPath = "$PSScriptRoot\localsend.wxs"
    $msiPath = "$PSScriptRoot\LocalSendInstaller.msi"
    $wxs | Set-Content -Path $wxsPath -Encoding UTF8
    candle $wxsPath -out localsend.wixobj
    light localsend.wixobj -out $msiPath
    Write-Host "`n✅ Windows MSI created at: $msiPath`n"
}

function Build-AndroidApk {
    Write-Host "`n=== Building Android Release APK ===`n"
    if (-not (Test-Path ".\android\key.properties")) {
        throw "Missing android/key.properties – add signing info"
    }
    Run-Flutter "build apk --release"
    $apkPath = Get-Item ".\build\app\outputs\flutter-apk\app-release.apk"
    Write-Host "`n✅ Release APK built at: $($apkPath.FullName)`n"
    return $apkPath.FullName
}

function Install-Apk([string]$apk) {
    Write-Host "`n=== Installing APK on connected device ===`n"
    $devices = & adb devices | Select-Object -Skip 1 | Where-Object { $_ -match '\tdevice' }
    if (-not $devices) { throw "No ADB device detected. Connect a device and enable USB‑debugging." }
    & adb install -r $apk
    if ($LASTEXITCODE -eq 0) {
        Write-Host "`n✅ APK installed successfully!`n"
    } else {
        throw "ADB install failed."
    }
}

# ------------------- Execute -------------------
try {
    Build-WindowsInstaller
    $apkPath = Build-AndroidApk
    if (-not $NoInstall) { Install-Apk $apkPath } else { Write-Host "Skipping ADB install (‑NoInstall flag)." }
}
catch {
    Write-Error "❌ Build failed: $_"
    exit 1
}
