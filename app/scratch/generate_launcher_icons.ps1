Add-Type -AssemblyName System.Drawing

$srcPath = "e:\Downloads\localsend-1.17.0\localsend-1.17.0\app\assets\logo.png"
$baseDest = "e:\Downloads\localsend-1.17.0\localsend-1.17.0\app\assets\img"
$winDest = "e:\Downloads\localsend-1.17.0\localsend-1.17.0\app\windows\runner\resources"
$androidRes = "e:\Downloads\localsend-1.17.0\localsend-1.17.0\app\android\app\src\main\res"

# Load source image
$srcImg = [System.Drawing.Image]::FromFile($srcPath)
$bmp = New-Object System.Drawing.Bitmap($srcImg)
$srcImg.Dispose()

# Function to resize and save
function Resize-Image {
    param (
        [System.Drawing.Bitmap]$img,
        [string]$destPath,
        [int]$width,
        [int]$height
    )
    $newImg = New-Object System.Drawing.Bitmap($width, $height)
    $g = [System.Drawing.Graphics]::FromImage($newImg)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.DrawImage($img, 0, 0, $width, $height)
    $g.Dispose()
    $newImg.Save($destPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $newImg.Dispose()
}

# 1. Update all standard Flutter PNG asset sizes
Resize-Image $bmp "$baseDest\logo-512.png" 512 512
Resize-Image $bmp "$baseDest\logo-256.png" 256 256
Resize-Image $bmp "$baseDest\logo-128.png" 128 128
Resize-Image $bmp "$baseDest\logo-32.png" 32 32
Resize-Image $bmp "$baseDest\logo-32-black.png" 32 32
Resize-Image $bmp "$baseDest\logo-32-white.png" 32 32

# 2. Package into ICO for Windows Desktop
$sizes = @(256, 128, 64, 48, 32, 16)
$tempFiles = @()

foreach ($size in $sizes) {
    $tempPath = [System.IO.Path]::GetTempFileName() + ".png"
    Resize-Image $bmp $tempPath $size $size
    $tempFiles += $tempPath
}

# Create ICO file
$count = $sizes.Count
$icoBytes = New-Object System.Collections.Generic.List[byte]

function Add-UInt16 ([uint16]$val) {
    $bytes = [System.BitConverter]::GetBytes($val)
    $icoBytes.AddRange($bytes)
}

function Add-UInt32 ([uint32]$val) {
    $bytes = [System.BitConverter]::GetBytes($val)
    $icoBytes.AddRange($bytes)
}

Add-UInt16 0
Add-UInt16 1
Add-UInt16 $count

$pngDatas = @()
foreach ($f in $tempFiles) {
    $pngDatas += , [System.IO.File]::ReadAllBytes($f)
}

$offset = 6 + (16 * $count)

for ($i = 0; $i -lt $count; $i++) {
    $w = $sizes[$i]
    $h = $sizes[$i]
    if ($w -eq 256) { $w = 0 }
    if ($h -eq 256) { $h = 0 }
    
    $icoBytes.Add([byte]$w)
    $icoBytes.Add([byte]$h)
    $icoBytes.Add([byte]0)
    $icoBytes.Add([byte]0)
    Add-UInt16 1
    Add-UInt16 32
    
    $dataLen = $pngDatas[$i].Length
    Add-UInt32 $dataLen
    Add-UInt32 $offset
    
    $offset += $dataLen
}

for ($i = 0; $i -lt $count; $i++) {
    $icoBytes.AddRange($pngDatas[$i])
}

[System.IO.File]::WriteAllBytes("$baseDest\logo.ico", $icoBytes.ToArray())
if (Test-Path $winDest) {
    [System.IO.File]::WriteAllBytes("$winDest\app_icon.ico", $icoBytes.ToArray())
}

foreach ($f in $tempFiles) {
    Remove-Item $f -Force
}

# 3. Update all Android launcher icons (Legacy, Foreground, Monochrome)
$androidIcons = @{
    "mipmap-mdpi" = 48
    "mipmap-hdpi" = 72
    "mipmap-xhdpi" = 96
    "mipmap-xxhdpi" = 144
    "mipmap-xxxhdpi" = 192
}

foreach ($folder in $androidIcons.Keys) {
    $size = $androidIcons[$folder]
    $folderPath = "$androidRes\$folder"
    if (Test-Path $folderPath) {
        # Update ic_launcher.png (Legacy)
        Resize-Image $bmp "$folderPath\ic_launcher.png" $size $size
        # Update ic_launcher_foreground.png (Adaptive Foreground)
        Resize-Image $bmp "$folderPath\ic_launcher_foreground.png" $size $size
        # Update ic_launcher_monochrome.png (Monochrome Adaptive)
        Resize-Image $bmp "$folderPath\ic_launcher_monochrome.png" $size $size
    }
}

$bmp.Dispose()
Write-Output "LAUNCHER_ICONS_GENERATION_SUCCESS"
