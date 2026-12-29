# ClaudeMdSetup.ps1 - adds the standard rules (CLAUDE.md) and a NOTES.md handoff file to a repo.
# Text is embedded as base64 (UTF-8) so this file stays ASCII.
$tpl   = 'IyDsnpHsl4Ug6rec7LmZIChQQ19TZXR1cEtpdCDtkZzspIApCgojIyBHaXQg6rec7LmZCi0g7J6R7JeFIOuLqOychCjquLDriqUg7ZWY64KYLCDrsoTqt7gg7ZWY64KYKeqwgCDrgZ3rgqAg65WM66eI64ukIOy7pOuwi+2VmOqzoCDsnpHsl4Ug67iM656c7LmY7JeQIO2RuOyLnO2VnOuLpC4KLSBgbWFpbmDsl5DripQg7KeB7KCRIO2RuOyLnO2VmOyngCDslYrripTri6QuIOu4jOuenOy5mCDsnbTrpoTsnYAgYDxQQ+ydtOumhD4vPOyekeyXhT5gIO2YleyLneydhCDsk7Tri6QuCi0g67mE67CAIOqwkihgLmVudmAsIO2GoO2BsCwgQVBJIO2CpCnqs7wg7ZmY7J6Q7KCV67O0LCDrs5Hsm5Ag64K067aAIOyekOujjOuKlCDsoIjrjIAg7Luk67CL7ZWY7KeAIOyViuuKlOuLpC4KLSDtkbjsi5ztlZjsp4Ag7JWK7J2AIOy7pOuwi+ydgCDqt7ggUEPqsIAg6rOg7J6l64KY66m0IOyCrOudvOynhOuLpC4g7J6R7JeF7J2EIOupiOy2lOq4sCDsoITsl5Ag67CY65Oc7IucIO2RuOyLnO2VnOuLpC4KCiMjIOyduOqzhCDrqZTrqqgKLSDsnpHsl4XsnYQg66eI7LmgIOuVjCBgTk9URVMubWRg7J2YICLtmITsnqwg7IOB7YOcIuyZgCAi64uk7J2MIO2VoCDsnbwi7J2EIOqwseyLoO2VnOuLpC4KLSDri6TrpbggUEPrgpgg7YG065287Jqw65OcIOyEuOyFmOydtCBgTk9URVMubWRg66eMIOydveqzoCDsnbTslrTshJwg7J6R7JeF7ZWgIOyImCDsnojqsowg7JO064ukLgoKIyMg7ZmY6rK9Ci0g7Iqk7YGs66a97Yq4IO2MjOydvChgLnBzMWAsIGAuYmF0YCnsnYAgQVNDSUnroZzrp4wg7J6R7ISx7ZWc64ukLiDtlZzquIDsnYAg64Sj7KeAIOyViuuKlOuLpC4K'
$notes = 'IyDsnbjqs4Qg66mU66qoCgojIyDtmITsnqwg7IOB7YOcCi0gKOyXrOq4sOyXkCDsp4DquIjquYzsp4Ag7ZWcIOydvOydhCDsoIHripTri6QpCgojIyDri6TsnYwg7ZWgIOydvAotICjri6TsnYwg7J6R7JeF7J2EIOyggeuKlOuLpCkK'
$marker = '<!-- PC_SetupKit rules -->'
$enc = New-Object System.Text.UTF8Encoding($false)

$dir = (Read-Host "  Repository folder (blank = scan work folder and apply to all)").Trim().Trim('"')
$targets = @()
if ($dir) { $targets = @($dir) } else {
    $root = (Read-Host "  Folder to scan for repositories").Trim().Trim('"')
    if (-not $root -or -not (Test-Path $root)) { Write-Host "  Folder not found."; return }
    $targets = Get-ChildItem -Path $root -Directory -Recurse -Depth 4 -Force -Filter .git -ErrorAction SilentlyContinue | ForEach-Object { $_.Parent.FullName }
}
foreach ($t in $targets) {
    if (-not (Test-Path (Join-Path $t '.git'))) { Write-Host "  Not a git repo: $t"; continue }
    $cm = Join-Path $t 'CLAUDE.md'
    $text = $marker + "`n" + $enc.GetString([Convert]::FromBase64String($tpl))
    if (Test-Path $cm) {
        $cur = [IO.File]::ReadAllText($cm)
        if ($cur.Contains($marker)) { Write-Host "  CLAUDE.md already has the rules: $t" }
        else { [IO.File]::WriteAllText($cm, $cur.TrimEnd() + "`n`n" + $text, $enc); Write-Host "  Rules appended to CLAUDE.md: $t" }
    } else { [IO.File]::WriteAllText($cm, $text, $enc); Write-Host "  CLAUDE.md created: $t" }
    $nt = Join-Path $t 'NOTES.md'
    if (-not (Test-Path $nt)) { [IO.File]::WriteAllText($nt, $enc.GetString([Convert]::FromBase64String($notes)), $enc); Write-Host "  NOTES.md created: $t" }
}
Write-Host ""
Write-Host "  Review and commit these files in each repository."
