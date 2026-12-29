# Install.ps1 - installs PC_SetupKit to %LOCALAPPDATA%\PC_SetupKit, adds a Desktop shortcut,
# and lets you choose update behaviour. Keep this file ASCII only.
$ErrorActionPreference = 'Stop'
$target = Join-Path $env:LOCALAPPDATA 'PC_SetupKit'
New-Item -ItemType Directory $target -Force | Out-Null
Get-ChildItem $PSScriptRoot -File | Where-Object { $_.Extension -in '.ps1', '.bat' -and $_.Name -ne 'Build_Installer.ps1' } | ForEach-Object {
    $d = Join-Path $target $_.Name
    if ($_.FullName -ne $d) { Copy-Item $_.FullName $d -Force }
}

# migrate from the old "PC_Setup" install (settings and shortcut)
$old = Join-Path $env:LOCALAPPDATA 'PC_Setup'
$cfgNew = Join-Path $target 'config.json'
if ((Test-Path (Join-Path $old 'config.json')) -and -not (Test-Path $cfgNew)) { Copy-Item (Join-Path $old 'config.json') $cfgNew }
$desk = [Environment]::GetFolderPath('Desktop')
Remove-Item (Join-Path $desk 'PC Setup.lnk') -Force -ErrorAction SilentlyContinue
if (Test-Path $old) { Remove-Item $old -Recurse -Force -ErrorAction SilentlyContinue }

if (-not (Test-Path $cfgNew)) {
    Write-Host ""
    Write-Host "  Update from GitHub when PC_SetupKit runs:"
    Write-Host "    1) Ask me each time (default)"
    Write-Host "    2) Update automatically"
    Write-Host "    3) Never"
    $c = (Read-Host "  Choose 1-3").Trim()
    $mode = 'ask'
    if ($c -eq '2') { $mode = 'auto' } elseif ($c -eq '3') { $mode = 'off' }
    @{ update = $mode } | ConvertTo-Json | Set-Content $cfgNew -Encoding ASCII
}
$mode = (Get-Content $cfgNew -Raw | ConvertFrom-Json).update

# fetch the latest version right now (also writes version.txt)
if ($mode -ne 'off') {
    Remove-Item (Join-Path $target 'version.txt') -ErrorAction SilentlyContinue
    & (Join-Path $target 'Update.ps1') -Mode auto
}

# shortcut named in Korean (built from code points so this file stays ASCII)
$name = [regex]::Unescape('PC\uC774\uB984\uC9D3\uAE30 \uBC0F \uD658\uACBD\uC870\uC131')
$lnk = Join-Path $desk ($name + '.lnk')
$w = New-Object -ComObject WScript.Shell
$s = $w.CreateShortcut($lnk)
$s.TargetPath = Join-Path $target 'PC_SetupKit.bat'
$s.WorkingDirectory = $target
$s.IconLocation = "$env:SystemRoot\System32\imageres.dll,109"
$s.Save()

Write-Host ""
Write-Host "  Installed to $target"
Write-Host "  Desktop shortcut created: $name"
$r = Read-Host "  Run PC_SetupKit now? (Y/N)"
if ($r -match '^[Yy]') { Start-Process (Join-Path $target 'PC_SetupKit.bat') }
