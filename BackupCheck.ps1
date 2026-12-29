# BackupCheck.ps1 - scans a work folder for git repos and shows what is NOT safely on GitHub.
# Read-only: it changes nothing. Keep this file ASCII only.
$cfgPath = Join-Path $PSScriptRoot 'config.json'
$cfg = New-Object psobject
if (Test-Path $cfgPath) { try { $cfg = Get-Content $cfgPath -Raw | ConvertFrom-Json } catch {} }
$last = ''
if ($cfg.PSObject.Properties['workRoot']) { $last = $cfg.workRoot }
$prompt = "  Folder to scan"; if ($last) { $prompt += " (blank = $last)" }
$root = (Read-Host $prompt).Trim().Trim('"')
if (-not $root) { $root = $last }
if (-not $root -or -not (Test-Path $root)) { Write-Host "  Folder not found."; return }
$cfg | Add-Member -NotePropertyName workRoot -NotePropertyValue $root -Force
try { $cfg | ConvertTo-Json | Set-Content $cfgPath -Encoding ASCII } catch {}

if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Write-Host "  git not found. Install it from the dev environment menu."; return }
$secret = '(^|[\s/])\.env($|\.)|\.pem$|\.pfx$|\.key$|id_rsa|credential|secret|token|service-account'
Write-Host "  Scanning $root (up to 4 levels deep) ..."
$repos = Get-ChildItem -Path $root -Directory -Recurse -Depth 4 -Force -Filter .git -ErrorAction SilentlyContinue | ForEach-Object { $_.Parent.FullName }
if (-not $repos) { Write-Host "  No git repositories found."; return }

$warn = 0
foreach ($r in $repos) {
    $branch = (git -C $r rev-parse --abbrev-ref HEAD 2>$null)
    $dirty = @(git -C $r status --porcelain 2>$null).Count
    $remote = (git -C $r remote 2>$null)
    $notes = @()
    if (-not $remote) { $notes += 'NO REMOTE (not on GitHub)' }
    else {
        $up = (git -C $r rev-parse --abbrev-ref '@{u}' 2>$null)
        if (-not $up) { $notes += 'branch not pushed' }
        else { $ahead = [int](git -C $r rev-list --count '@{u}..HEAD' 2>$null); if ($ahead -gt 0) { $notes += "$ahead unpushed commit(s)" } }
    }
    if ($dirty -gt 0) { $notes += "$dirty unsaved change(s)" }
    $tracked = @(git -C $r ls-files 2>$null | Where-Object { $_ -match $secret })
    if ($tracked.Count -gt 0) { $notes += ('SECRET-LOOKING FILE IN GIT: ' + (($tracked | Select-Object -First 3) -join ', ')) }
    if ($notes.Count -eq 0) { Write-Host ("  [ OK ] {0}  ({1})" -f $r, $branch) }
    else { $warn++; Write-Host ("  [WARN] {0}  ({1})" -f $r, $branch); foreach ($n in $notes) { Write-Host "         - $n" } }
}
Write-Host ""
Write-Host ("  {0} repositories, {1} need attention." -f @($repos).Count, $warn)
Write-Host "  Fix: commit and push (git add -A; git commit; git push). Secrets: remove from git and rotate the key."
