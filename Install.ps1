# Install.ps1 - installs PC Setup to %LOCALAPPDATA%\PC_Setup, adds a Desktop shortcut,
# and lets you choose update behaviour. Keep this file ASCII only.
$ErrorActionPreference = 'Stop'
$target = Join-Path $env:LOCALAPPDATA 'PC_Setup'
New-Item -ItemType Directory $target -Force | Out-Null
foreach ($f in 'PC_Setup.ps1', 'PC_Setup.bat', 'Update.ps1', 'Install.ps1', 'Install.bat') {
    $p = Join-Path $PSScriptRoot $f
    $d = Join-Path $target $f
    if ((Test-Path $p) -and ($p -ne $d)) { Copy-Item $p $d -Force }
}

Write-Host ""
Write-Host "  Update from GitHub when PC Setup runs:"
Write-Host "    1) Ask me each time (default)"
Write-Host "    2) Update automatically"
Write-Host "    3) Never"
$c = (Read-Host "  Choose 1-3").Trim()
$mode = 'ask'
if ($c -eq '2') { $mode = 'auto' } elseif ($c -eq '3') { $mode = 'off' }
@{ update = $mode } | ConvertTo-Json | Set-Content (Join-Path $target 'config.json') -Encoding ASCII

# fetch the latest version right now (marks version.txt)
if ($mode -ne 'off') {
    Remove-Item (Join-Path $target 'version.txt') -ErrorAction SilentlyContinue
    & (Join-Path $target 'Update.ps1') -Mode auto
}

$lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'PC Setup.lnk'
$w = New-Object -ComObject WScript.Shell
$s = $w.CreateShortcut($lnk)
$s.TargetPath = Join-Path $target 'PC_Setup.bat'
$s.WorkingDirectory = $target
$s.IconLocation = "$env:SystemRoot\System32\imageres.dll,109"
$s.Save()

Write-Host ""
Write-Host "  Installed to $target"
Write-Host "  Desktop shortcut 'PC Setup' created."
$r = Read-Host "  Run PC Setup now? (Y/N)"
if ($r -match '^[Yy]') { Start-Process (Join-Path $target 'PC_Setup.bat') }
