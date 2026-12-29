# PC_SetupKit.ps1 - main menu. Keep this file ASCII only.
$ver = ''
if (Test-Path (Join-Path $PSScriptRoot 'version.txt')) { $ver = (Get-Content (Join-Path $PSScriptRoot 'version.txt') -Raw).Trim() }
while ($true) {
    Write-Host ""
    Write-Host "  ===== PC_SetupKit  $ver ====="
    Write-Host "    1) PC name + wallpaper"
    Write-Host "    2) Dev environment (Git, Node.js, Python, VS Code, Claude Code ...)"
    Write-Host "    3) Both (1, then 2)"
    Write-Host "    0) Exit"
    $c = (Read-Host "  Choose").Trim()
    if ($c -eq '1' -or $c -eq '3') { & (Join-Path $PSScriptRoot 'PC_Setup.ps1') }
    if ($c -eq '2' -or $c -eq '3') { & (Join-Path $PSScriptRoot 'DevSetup.ps1') }
    if ($c -eq '0' -or $c -eq '') { break }
    if ($c -eq '3') { break }
}
