# Build_Installer.ps1 - builds PC_SetupKit_Installer.exe (self-extracting, uses Windows IExpress).
# Run on Windows from the repo folder:  powershell -ExecutionPolicy Bypass -File Build_Installer.ps1
# Keep this file ASCII only.
$ErrorActionPreference = 'Stop'
$src = $PSScriptRoot
$ver = (Get-Content (Join-Path $src 'VERSION') -Raw).Trim()
$out = Join-Path $src ("PC_SetupKit_Installer_v{0}.exe" -f $ver)
$files = 'Install.bat', 'Install.ps1', 'Kit_Core.ps1', 'PC_SetupKit.bat', 'PC_SetupKit.ps1', 'AutoPush.ps1', 'VERSION'
$sed = Join-Path $env:TEMP 'pcsetup_build.sed'

$fileStrings = @(); $fileList = @()
for ($i = 0; $i -lt $files.Count; $i++) {
    $fileStrings += ('FILE{0}="{1}"' -f $i, $files[$i])
    $fileList += ('%FILE{0}%=' -f $i)
}
$lines = @(
    '[Version]', 'Class=IEXPRESS', 'SEDVersion=3',
    '[Options]', 'PackagePurpose=InstallApp', 'ShowInstallProgramWindow=0', 'HideExtractAnimation=0',
    'UseLongFileName=1', 'InsideCompressed=0', 'CAB_FixedSize=0', 'CAB_ResvCodeSigning=0', 'RebootMode=N',
    'InstallPrompt=%InstallPrompt%', 'DisplayLicense=%DisplayLicense%', 'FinishMessage=%FinishMessage%',
    'TargetName=%TargetName%', 'FriendlyName=%FriendlyName%', 'AppLaunched=%AppLaunched%',
    'PostInstallCmd=%PostInstallCmd%', 'AdminQuietInstCmd=%AdminQuietInstCmd%', 'UserQuietInstCmd=%UserQuietInstCmd%',
    ('FILE_COUNT=' + $files.Count),
    'SourceFiles=SourceFiles',
    '[Strings]',
    "TargetName=$out", "FriendlyName=PC_SetupKit Installer v$ver", 'AppLaunched=powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File .\Install.ps1',
    'InstallPrompt=', 'DisplayLicense=', 'FinishMessage=', 'PostInstallCmd=<None>', 'AdminQuietInstCmd=', 'UserQuietInstCmd='
) + $fileStrings + @(
    '[SourceFiles]', "SourceFiles0=$src\", '[SourceFiles0]'
) + $fileList
Set-Content $sed $lines -Encoding ASCII

if (Test-Path $out) { Remove-Item $out -Force }
Start-Process iexpress.exe -ArgumentList '/N', '/Q', $sed -Wait
if (Test-Path $out) { Write-Host "Built: $out" } else { throw 'IExpress did not produce the installer.' }
