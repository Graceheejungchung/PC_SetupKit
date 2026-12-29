# PC_SetupKit.ps1 - main menu. Keep this file ASCII only.
$ver = ''
if (Test-Path (Join-Path $PSScriptRoot 'version.txt')) { $ver = (Get-Content (Join-Path $PSScriptRoot 'version.txt') -Raw).Trim() }
function Invoke-Kit($name) { & (Join-Path $PSScriptRoot $name) }
while ($true) {
    Write-Host ""
    Write-Host "  ===== PC_SetupKit  $ver ====="
    Write-Host "    1) PC name + wallpaper"
    Write-Host "    2) Dev environment (Git, Node.js, Python, VS Code, Claude Code ...)"
    Write-Host "    3) Both (1, then 2)"
    Write-Host "    4) Backup check (unpushed commits, unsaved changes, secrets in git)"
    Write-Host "    5) Claude Code auto commit+push hook (on / off)"
    Write-Host "    6) Add standard CLAUDE.md + NOTES.md to repositories"
    Write-Host "    0) Exit"
    $c = (Read-Host "  Choose").Trim()
    switch ($c) {
        '1' { Invoke-Kit 'PC_Setup.ps1' }
        '2' { Invoke-Kit 'DevSetup.ps1' }
        '3' { Invoke-Kit 'PC_Setup.ps1'; Invoke-Kit 'DevSetup.ps1'; $c = '0' }
        '4' { Invoke-Kit 'BackupCheck.ps1' }
        '5' {
            $a = (Read-Host "  Turn the hook ON or OFF? (on/off)").Trim()
            if ($a -match '^on$') { & (Join-Path $PSScriptRoot 'HookSetup.ps1') }
            elseif ($a -match '^off$') { & (Join-Path $PSScriptRoot 'HookSetup.ps1') -Remove }
        }
        '6' { Invoke-Kit 'ClaudeMdSetup.ps1' }
    }
    if ($c -eq '0' -or $c -eq '') { break }
}
