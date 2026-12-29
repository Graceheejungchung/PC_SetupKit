# HookSetup.ps1 - installs (or removes) the Claude Code auto commit+push hook in the user settings.
# Usage: HookSetup.ps1 [-Remove]. Keep this file ASCII only.
param([switch]$Remove)
$settingsDir = Join-Path $env:USERPROFILE '.claude'
$settings = Join-Path $settingsDir 'settings.json'
$script = Join-Path $PSScriptRoot 'AutoPush.ps1'
$cmd = 'powershell -NoProfile -ExecutionPolicy Bypass -File "' + $script + '"'

New-Item -ItemType Directory $settingsDir -Force | Out-Null
$cfg = New-Object psobject
if (Test-Path $settings) {
    Copy-Item $settings ($settings + '.bak') -Force
    try { $cfg = Get-Content $settings -Raw | ConvertFrom-Json } catch { Write-Host "  settings.json is not valid JSON. Aborting."; return }
    if ($null -eq $cfg) { $cfg = New-Object psobject }
}
if (-not $cfg.PSObject.Properties['hooks']) { $cfg | Add-Member -NotePropertyName hooks -NotePropertyValue (New-Object psobject) }
$stop = @()
if ($cfg.hooks.PSObject.Properties['Stop']) { $stop = @($cfg.hooks.Stop) }
# drop any earlier AutoPush entry
$stop = @($stop | Where-Object { -not (($_.hooks | ForEach-Object { $_.command }) -match 'AutoPush\.ps1') })
if (-not $Remove) {
    $entry = [pscustomobject]@{ hooks = @([pscustomobject]@{ type = 'command'; command = $cmd }) }
    $stop += $entry
}
if ($cfg.hooks.PSObject.Properties['Stop']) { $cfg.hooks.Stop = $stop } else { $cfg.hooks | Add-Member -NotePropertyName Stop -NotePropertyValue $stop }
[IO.File]::WriteAllText($settings, ($cfg | ConvertTo-Json -Depth 12), (New-Object System.Text.UTF8Encoding($false)))
if ($Remove) { Write-Host "  Auto commit+push hook removed." }
else {
    Write-Host "  Auto commit+push hook installed (settings: $settings)."
    Write-Host "  Whenever Claude Code finishes a turn on a work branch it commits and pushes."
    Write-Host "  It never pushes main/master and skips when secret-looking files changed."
    Write-Host "  Restart Claude Code for the hook to take effect."
}
