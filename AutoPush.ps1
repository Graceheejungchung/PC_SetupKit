# AutoPush.ps1 - called by the Claude Code "Stop" hook. Never prompts, always exits 0.
# Commits and pushes the CURRENT WORK BRANCH only (never main/master), and refuses if
# secret-looking files are among the changes. Keep this file ASCII only.
try {
    $top = (git rev-parse --show-toplevel 2>$null)
    if (-not $top) { exit 0 }
    $branch = (git -C $top rev-parse --abbrev-ref HEAD 2>$null)
    if (-not $branch -or $branch -in 'main', 'master', 'HEAD') { exit 0 }
    if (-not (git -C $top remote 2>$null)) { exit 0 }
    $secret = '(^|[\s/])\.env($|\.)|\.pem$|\.pfx$|\.key$|id_rsa|credential|secret|token|service-account'
    $changes = @(git -C $top status --porcelain 2>$null)
    if ($changes.Count -gt 0) {
        $bad = $changes | Where-Object { $_ -match $secret }
        if ($bad) { [Console]::Error.WriteLine("AutoPush skipped: secret-looking files changed: " + ($bad -join '; ')); exit 0 }
        git -C $top add -A 2>$null | Out-Null
        $msg = "auto-save {0} ({1})" -f (Get-Date -Format 'yyyy-MM-dd HH:mm'), $env:COMPUTERNAME
        git -C $top commit -q -m $msg 2>$null | Out-Null
    }
    git -C $top push -q -u origin $branch 2>$null | Out-Null
} catch {}
exit 0
