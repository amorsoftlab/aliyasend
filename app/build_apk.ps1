# Read pubspec.yaml content
$pubspec = Get-Content pubspec.yaml -Raw

# Extract version using regular expression
if ($pubspec -match '(?m)^version:\s*([0-9.]+)') {
    $version = $Matches[1]
} else {
    $version = "1.0.0"
}

Write-Host "Building Android APK for Aliyaa Send v$version..."

# Run the flutter build apk command
flutter build apk --release

$sourceApk = "build/app/outputs/flutter-apk/app-release.apk"
$targetApk = "build/app/outputs/flutter-apk/aliyaa_send_v$version.apk"

# Check if build succeeded and rename
if (Test-Path $sourceApk) {
    Copy-Item $sourceApk $targetApk -Force
    Write-Host "Successfully built and renamed: aliyaa_send_v$version.apk"
    Write-Host "Path: $targetApk"
} else {
    Write-Host "Error: Could not find build output APK!"
}
