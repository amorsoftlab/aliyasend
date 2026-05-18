$AppPath = "E:\Downloads\localsend-1.17.0\localsend-1.17.0\localsend_shell_client\target\release\localsend_shell_client.exe"
$AppPathWithQuotes = "`"$AppPath`" `"%1`""

# Register for all files (Currently places in "Show more options" in Windows 11)
$RegistryPath = "HKCU:\Software\Classes\*\shell\SendToLocalSend"
New-Item -Path $RegistryPath -Force | Out-Null
New-ItemProperty -Path $RegistryPath -Name "(default)" -Value "Send via LocalSend" -Force | Out-Null
New-ItemProperty -Path $RegistryPath -Name "Icon" -Value $AppPath -Force | Out-Null

$CommandPath = "$RegistryPath\command"
New-Item -Path $CommandPath -Force | Out-Null
New-ItemProperty -Path $CommandPath -Name "(default)" -Value $AppPathWithQuotes -Force | Out-Null

Write-Host "Context menu successfully installed!"
Write-Host "Right click any file -> 'Show more options' -> 'Send via LocalSend'"
