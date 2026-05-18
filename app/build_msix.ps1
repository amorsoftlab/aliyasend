# Read pubspec.yaml content
$pubspec = Get-Content pubspec.yaml -Raw

# Extract version using regular expression (e.g. 1.17.3 from 1.17.3+59)
if ($pubspec -match '(?m)^version:\s*([0-9.]+)') {
    $version = $Matches[1]
} else {
    $version = "1.0.0"
}

Write-Host "🌌 Building MSIX Installer for Sendaliya v$version..." -ForegroundColor Cyan

# Run the msix:create command with the dynamic output name
flutter pub run msix:create --output-name "sendaliya_v$version"

Write-Host "✅ Successfully built: sendaliya_v$version.msix" -ForegroundColor Green
