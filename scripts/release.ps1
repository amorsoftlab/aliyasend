$ErrorActionPreference = "Stop"

$ProjectDir = Join-Path $PSScriptRoot "..\app"
Set-Location $ProjectDir

# Extract Version from pubspec.yaml
$pubspec = Get-Content "pubspec.yaml"
$versionLine = $pubspec | Where-Object { $_ -match "^version:\s+(.+)" }
if (-not $versionLine) {
    Write-Error "Version not found in pubspec.yaml"
}
$versionFull = $matches[1]
$versionNum = $versionFull.Split('+')[0]

Write-Host "Detected version: $versionNum"

# Changelog Logic
$changelogFile = "assets/CHANGELOG.md"
$changelogContent = @()

if (Test-Path $changelogFile) {
    $lines = Get-Content $changelogFile
    $inCurrentVersion = $false
    foreach ($line in $lines) {
        if ($line -match "^## \[$versionNum\]") {
            $inCurrentVersion = $true
            continue
        }
        if ($line -match "^## \[") {
            if ($inCurrentVersion) { break }
            continue
        }
        if ($inCurrentVersion) {
            if ($line.Trim() -ne "") {
                $changelogContent += $line
            }
        }
    }
}

if ($changelogContent.Count -eq 0) {
    Write-Host "No specific changelog found for version $versionNum. Using defaults."
    $changelogContent = @(
        "- Bug fixes and performance improvements",
        "- Polished UI and smoother animations",
        "- Improved stability and reliability",
        "- Updated translations and localization fixes",
        "- Minor under-the-hood enhancements"
    )
}

$changelogText = $changelogContent -join "`n"
Write-Host "Changelog for ${versionNum}:"
Write-Host $changelogText

# Generate JSON Changelog
$jsonObj = @{
    version = $versionNum
    changes = $changelogContent
}
$jsonObj | ConvertTo-Json -Depth 5 | Set-Content "changelog.json" -Encoding UTF8

# Write md to a temporary file for gh release
$tempMd = "release_notes.md"
Set-Content -Path $tempMd -Value $changelogText -Encoding UTF8

# Build Windows Release
Write-Host "Building Windows Flutter app..."
flutter build windows

Write-Host "Packaging MSIX..."
flutter pub run msix:create

$AppName = "Sendaliya"
# The default output path for msix in flutter pub run msix:create
$msixDir = "build\windows\x64\runner\Release"
if (-not (Test-Path $msixDir)) {
    Write-Error "MSIX directory not found at $msixDir"
}

$outputMsix = Get-ChildItem -Path $msixDir -Filter "*.msix" | Select-Object -First 1

if (-not $outputMsix) {
    Write-Error "MSIX file not found after build!"
}

$finalMsixName = "$AppName-$versionNum-Windows-x64.msix"
$finalMsixPath = Join-Path $outputMsix.DirectoryName $finalMsixName
Rename-Item -Path $outputMsix.FullName -NewName $finalMsixName

Write-Host "Successfully built $finalMsixPath"

# Build Android APK
Write-Host "Building Android APK..."
flutter build apk

$apkDir = "build\app\outputs\flutter-apk"
$outputApk = Get-ChildItem -Path $apkDir -Filter "app-release.apk" | Select-Object -First 1

if (-not $outputApk) {
    Write-Error "APK file not found after build!"
}

$finalApkName = "$AppName-$versionNum-Android.apk"
$finalApkPath = Join-Path $outputApk.DirectoryName $finalApkName
Rename-Item -Path $outputApk.FullName -NewName $finalApkName

Write-Host "Successfully built $finalApkPath"

# Upload to GitHub Releases
Write-Host "Uploading release to GitHub..."
# Note: If the release already exists, this command might fail. 
# You can use `gh release upload` instead if you are adding to an existing release.
gh release create "v$versionNum" $finalMsixPath $finalApkPath "changelog.json" --title "Release v$versionNum" --notes-file $tempMd --repo "amorsoftlab/aliyasend"

Write-Host "Release created and uploaded successfully!"
