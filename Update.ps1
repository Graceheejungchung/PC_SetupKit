# Update.ps1 - checks GitHub for a newer release (or, if none, newer commit on main)
# and applies it. Keep this file ASCII only.
# Usage: Update.ps1 [-Mode ask|auto|off]   (default: value in config.json, else ask)
param([string]$Mode)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$repo = 'Graceheejungchung/PC_SetupKit'
$dir  = $PSScriptRoot
$cfgPath = Join-Path $dir 'config.json'
$verPath = Join-Path $dir 'version.txt'

$cfg = @{ update = 'ask' }
if (Test-Path $cfgPath) { try { $cfg = Get-Content $cfgPath -Raw | ConvertFrom-Json } catch {} }
if (-not $Mode) { $Mode = $cfg.update }
if ($Mode -eq 'off') { return }

try {
    $hdr = @{ 'User-Agent' = 'PC_Setup-Updater' }
    $remote = $null
    try {
        $rel = Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -Headers $hdr -TimeoutSec 8
        $remote = @{ id = "release:$($rel.tag_name)"; label = "release $($rel.tag_name)"; zip = $rel.zipball_url }
    } catch {
        $c = Invoke-RestMethod "https://api.github.com/repos/$repo/commits/main" -Headers $hdr -TimeoutSec 8
        $remote = @{ id = "commit:$($c.sha)"; label = "commit $($c.sha.Substring(0,7))"; zip = "https://api.github.com/repos/$repo/zipball/$($c.sha)" }
    }
    $local = ''
    if (Test-Path $verPath) { $local = (Get-Content $verPath -Raw).Trim() }
    if ($local -eq $remote.id) { return }

    Write-Host ""
    Write-Host "  Update available: $($remote.label)"
    if ($Mode -ne 'auto') {
        $a = Read-Host "  Update now? (Y/N)"
        if ($a -notmatch '^[Yy]') { return }
    }

    $tmp = Join-Path $env:TEMP ("pcsetup_" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory $tmp | Out-Null
    $zip = Join-Path $tmp 'u.zip'
    Invoke-WebRequest $remote.zip -Headers $hdr -OutFile $zip -UseBasicParsing
    Expand-Archive $zip -DestinationPath (Join-Path $tmp 'x') -Force
    $src = Get-ChildItem (Join-Path $tmp 'x') -Directory | Select-Object -First 1
    $skip = 'Update.ps1', 'Build_Installer.ps1'
    Get-ChildItem $src.FullName -File | Where-Object { $_.Extension -in '.ps1', '.bat' -and $skip -notcontains $_.Name } |
        ForEach-Object { Copy-Item $_.FullName (Join-Path $dir $_.Name) -Force }
    $remote.id | Set-Content $verPath -Encoding ASCII
    # Update.ps1 last (this script is running)
    $self = Join-Path $src.FullName 'Update.ps1'
    if (Test-Path $self) { Copy-Item $self (Join-Path $dir 'Update.ps1') -Force }
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "  Updated to $($remote.label)."
} catch {
    Write-Host "  (Update check skipped: $($_.Exception.Message))"
}
