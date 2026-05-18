cd app

fvm flutter clean
fvm flutter pub get
fvm flutter build windows

$projectRoot = $PSScriptRoot
$buildDir = "$projectRoot\build\inno"
$resultDir = "$projectRoot\build\inno-result"

Remove-Item $buildDir -Force -Recurse -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $buildDir
Copy-Item -Path "build\windows\x64\runner\Release\*" -Destination $buildDir -Recurse
Copy-Item -Path "assets\packaging\logo.ico" -Destination $buildDir

Copy-Item -Path "scripts\windows\x64\*" -Destination $buildDir -Recurse
Remove-Item $resultDir -Force -Recurse -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $resultDir
iscc .\scripts\compile_windows_exe-inno.iss

Write-Output 'Generated Windows exe installer!'
