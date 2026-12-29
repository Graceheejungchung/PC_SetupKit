# DevSetup.ps1 - installs tools for Claude Code work using winget. Keep this file ASCII only.
# Usage: DevSetup.ps1 [-CheckOnly]   (CheckOnly lists what is installed and changes nothing)
param([switch]$CheckOnly)

$tools = @(
    @{ n = 'Git';                 cmd = 'git';    id = 'Git.Git' },
    @{ n = 'GitHub CLI (gh)';     cmd = 'gh';     id = 'GitHub.cli' },
    @{ n = 'Node.js LTS';         cmd = 'node';   id = 'OpenJS.NodeJS.LTS' },
    @{ n = 'Python 3';            cmd = 'python'; id = 'Python.Python.3.12' },
    @{ n = 'Visual Studio Code';  cmd = 'code';   id = 'Microsoft.VisualStudioCode' },
    @{ n = 'Claude Code';         cmd = 'claude'; id = '' }
)

function Test-Tool($t) {
    if (Get-Command $t.cmd -ErrorAction SilentlyContinue) { return $true }
    if ($t.cmd -eq 'claude' -and (Test-Path (Join-Path $env:USERPROFILE '.local\bin\claude.exe'))) { return $true }
    if ($t.cmd -eq 'code' -and (Test-Path (Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\Code.exe'))) { return $true }
    return $false
}

Write-Host ""
Write-Host "  Dev environment status:"
$missing = @()
for ($i = 0; $i -lt $tools.Count; $i++) {
    $ok = Test-Tool $tools[$i]
    $tag = 'MISSING'; if ($ok) { $tag = 'installed' }
    Write-Host ("    {0}) {1,-20} {2}" -f ($i + 1), $tools[$i].n, $tag)
    if (-not $ok) { $missing += $i }
}
if ($CheckOnly) { return }
if ($missing.Count -eq 0) { Write-Host "  Everything is already installed."; return }

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Host "  winget not found. Update 'App Installer' from the Microsoft Store and try again."
    return
}

$ans = (Read-Host "  Install all missing tools? (Y = all, N = cancel, or numbers like 1,3)").Trim()
if ($ans -match '^[Nn]' -or $ans -eq '') { Write-Host "  Cancelled."; return }
$todo = $missing
if ($ans -match '^[\d,\s]+$') {
    $todo = @(); foreach ($p in ($ans -split '[,\s]+' | Where-Object { $_ })) { $k = [int]$p - 1; if ($missing -contains $k) { $todo += $k } }
}

foreach ($k in $todo) {
    $t = $tools[$k]
    Write-Host ""
    Write-Host "  Installing $($t.n) ..."
    if ($t.id) {
        winget install --id $t.id -e --silent --accept-package-agreements --accept-source-agreements
    } else {
        try { Invoke-RestMethod 'https://claude.ai/install.ps1' | Invoke-Expression }
        catch { Write-Host "  Claude Code install failed: $($_.Exception.Message)" }
    }
}

Write-Host ""
Write-Host "  Done. Open a NEW terminal window so the new tools are found, then:"
Write-Host "    gh auth login     (sign in to GitHub)"
Write-Host "    claude            (sign in to Claude Code)"
