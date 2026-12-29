# Kit_Core.ps1 - shared functions for PC_SetupKit (this file is UTF-8 with BOM; keep the BOM).
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
if (-not ('KitNative' -as [type])) {
Add-Type @"
using System.Runtime.InteropServices;
public class KitNative {
    [DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern int SystemParametersInfo(int a, int b, string c, int d);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool ShowWindow(System.IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(System.IntPtr h);
}
"@
}
[KitNative]::SetProcessDPIAware() | Out-Null
[System.Windows.Forms.Application]::EnableVisualStyles()
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$script:KitDir = $PSScriptRoot

# MessageBox that always appears in front (this app runs without a console window)
$MB = New-Object psobject
$MB | Add-Member -MemberType ScriptMethod -Name Show -Value {
    param([string]$text, [string]$title = '', [string]$buttons = 'OK', [string]$icon = 'None')
    $o = New-Object System.Windows.Forms.Form
    $o.TopMost = $true; $o.ShowInTaskbar = $false; $o.StartPosition = 'CenterScreen'; $o.Size = New-Object System.Drawing.Size(1, 1)
    $o.Show(); $o.Activate()
    try { return [System.Windows.Forms.MessageBox]::Show($o, $text, $title, $buttons, $icon) } finally { $o.Dispose() }
}
function Show-KitSplash([string]$text) {
    $f = New-Object System.Windows.Forms.Form
    $f.FormBorderStyle = 'None'; $f.StartPosition = 'Manual'; $f.TopMost = $true; $f.ShowInTaskbar = $false
    $f.Size = New-Object System.Drawing.Size(320, 90); $f.BackColor = [System.Drawing.Color]::FromArgb(22, 32, 54)
    $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $f.Location = New-Object System.Drawing.Point(($wa.Left + ($wa.Width - 320) / 2), ($wa.Top + ($wa.Height - 90) / 2))
    $l = New-Object System.Windows.Forms.Label; $l.Text = $text; $l.Dock = 'Fill'; $l.TextAlign = 'MiddleCenter'
    $l.ForeColor = [System.Drawing.Color]::White; $l.Font = New-Object System.Drawing.Font('Malgun Gothic', 11)
    $f.Controls.Add($l); $f.Show(); [System.Windows.Forms.Application]::DoEvents()
    return $f
}
function Move-KitToPrimary($form) {
    $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $form.StartPosition = 'Manual'
    $form.Location = New-Object System.Drawing.Point([math]::Max($wa.Left, $wa.Left + ($wa.Width - $form.Width) / 2), [math]::Max($wa.Top, $wa.Top + ($wa.Height - $form.Height) / 2))
}
function Set-KitFront($form) {
    $form.Add_Shown({ param($sender, $e) $sender.TopMost = $true; $sender.Activate(); $sender.TopMost = $false })
}
$script:KitRepo = 'Graceheejungchung/PC_SetupKit'
$script:Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# ---------- config ----------
function Get-KitConfig {
    $p = Join-Path $script:KitDir 'config.json'
    $c = $null
    if (Test-Path $p) { try { $c = Get-Content $p -Raw | ConvertFrom-Json } catch {} }
    if ($null -eq $c) { $c = New-Object psobject }
    return $c
}
function Get-KitValue([string]$Name, $Default) {
    $c = Get-KitConfig
    if ($c.PSObject.Properties[$Name] -and "$($c.$Name)" -ne '') { return $c.$Name }
    return $Default
}
function Set-KitValue([string]$Name, $Value) {
    $c = Get-KitConfig
    $c | Add-Member -NotePropertyName $Name -NotePropertyValue $Value -Force
    try { [IO.File]::WriteAllText((Join-Path $script:KitDir 'config.json'), ($c | ConvertTo-Json), $script:Utf8NoBom) } catch {}
}
function Get-KitDisplayVersion {
    $p = Join-Path $script:KitDir 'VERSION'
    if (Test-Path $p) { $v = (Get-Content $p -Raw).Trim(); if ($v) { return $v } }
    $v = Get-KitVersion
    if ($v -match '^release:(.+)$') { return $Matches[1] }
    return 'dev'
}
$script:KitProduct = 'PC이름짓기 및 환경조성'
function Sync-KitShortcut([bool]$Create) {
    $desk = [Environment]::GetFolderPath('Desktop')
    $ver = Get-KitDisplayVersion
    $want = Join-Path $desk ("{0} v{1}.lnk" -f $script:KitProduct, $ver)
    $old = @(Get-ChildItem $desk -Filter ($script:KitProduct + '*.lnk') -ErrorAction SilentlyContinue)
    Remove-Item (Join-Path $desk 'PC Setup.lnk') -Force -ErrorAction SilentlyContinue
    if ($old.Count -eq 0 -and -not $Create) { return }
    foreach ($o in $old) { if ($o.FullName -ne $want) { Remove-Item $o.FullName -Force -ErrorAction SilentlyContinue } }
    $w = New-Object -ComObject WScript.Shell
    $s = $w.CreateShortcut($want)
    $s.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $s.Arguments = '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "' + (Join-Path $script:KitDir 'PC_SetupKit.ps1') + '"'
    $s.WorkingDirectory = $script:KitDir; $s.WindowStyle = 7
    $s.Description = "PC_SetupKit v$ver"
    $s.IconLocation = "$env:SystemRoot\System32\imageres.dll,109"
    $s.Save()
    return $want
}
function Get-KitVersion {
    $p = Join-Path $script:KitDir 'version.txt'
    if (Test-Path $p) { return (Get-Content $p -Raw).Trim() }
    return ''
}

# ---------- system info ----------
function Get-KitSystemInfo {
    $cs = Get-CimInstance Win32_ComputerSystem
    $os = Get-CimInstance Win32_OperatingSystem
    $cpuName = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
    $gpuName = (Get-CimInstance Win32_VideoController | Select-Object -First 1).Name
    $diskBytes = (Get-CimInstance Win32_DiskDrive | Where-Object { $_.InterfaceType -ne 'USB' -and $_.MediaType -notmatch 'Removable' } | Measure-Object Size -Sum).Sum
    $cpuCode = 'pc'
    if     ($cpuName -match 'Core\(TM\)\s+Ultra\s+([3579])') { $cpuCode = 'u' + $Matches[1] }
    elseif ($cpuName -match 'Core\(TM\)\s+(i[3579])')        { $cpuCode = $Matches[1] }
    elseif ($cpuName -match 'Ryzen\s+(?:AI\s+)?([3579])')    { $cpuCode = 'r' + $Matches[1] }
    elseif ($cpuName -match 'Celeron|Pentium')               { $cpuCode = 'cp' }
    $ramGB = [math]::Round($cs.TotalPhysicalMemory / 1GB)
    $diskGB = $diskBytes / 1e9
    if ($diskGB -ge 900) { $diskText = ("{0:0.#} TB" -f ($diskGB / 1000)) } else { $diskText = ("{0:0} GB" -f $diskGB) }
    $ip = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notmatch '^(127|169\.254)' } | Select-Object -First 1).IPAddress
    $model = $cs.Model -replace '\s*PCI Desktop PC', ''
    if ($model -notlike "$($cs.Manufacturer)*") { $model = "$($cs.Manufacturer) $model" }
    $res = @(); foreach ($sc in [System.Windows.Forms.Screen]::AllScreens) { $res += ("{0}x{1}" -f $sc.Bounds.Width, $sc.Bounds.Height) }
    $curName = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' -ErrorAction SilentlyContinue).Hostname
    if (-not $curName) { $curName = [System.Net.Dns]::GetHostName() }
    [pscustomobject]@{
        Model = $model.Trim(); CpuName = $cpuName; CpuCode = $cpuCode
        CpuShort = ($cpuName -replace '\(R\)|\(TM\)', '' -replace '@.*$', '' -replace '\s+', ' ').Trim()
        GpuShort = ($gpuName -replace '\(R\)|\(TM\)', '' -replace '\s+', ' ').Trim()
        RamGB = $ramGB; DiskText = $diskText; Resolution = ($res -join ' + ')
        OsText = ($os.Caption -replace 'Microsoft ', '').Trim(); Ip = $ip
        CurrentName = $curName; OsInstall = $os.InstallDate; Bios = (Get-CimInstance Win32_BIOS | Select-Object -First 1).ReleaseDate
    }
}

function Get-KitYearClues($info) {
    $c = @()
    $c += [pscustomobject]@{ Label = 'Windows 현재 설치'; Date = $info.OsInstall }
    try {
        foreach ($k in (Get-ChildItem 'HKLM:\SYSTEM\Setup' -ErrorAction Stop | Where-Object { $_.PSChildName -like 'Source OS*' })) {
            $t = (Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue).InstallTime
            if ($t) { $c += [pscustomobject]@{ Label = 'Windows 이전 설치 기록'; Date = [DateTime]::FromFileTime([int64]$t) } }
        }
    } catch {}
    if ($info.Bios) { $c += [pscustomobject]@{ Label = 'BIOS 출시일'; Date = $info.Bios } }
    try {
        $pf = Get-ChildItem 'C:\Users' -Directory -Force -ErrorAction Stop |
            Where-Object { $_.Name -notmatch '^(Public|Default.*|All Users)$' } | Sort-Object CreationTime | Select-Object -First 1
        if ($pf) { $c += [pscustomobject]@{ Label = '가장 오래된 사용자 폴더'; Date = $pf.CreationTime } }
    } catch {}
    $now = Get-Date
    return @($c | Where-Object { $_.Date.Year -ge 2005 -and $_.Date -le $now.AddDays(1) } | Sort-Object Date)
}

function Get-KitBaseName([string]$yy, $info) { return ("{0}{1}{2}g" -f $yy, $info.CpuCode, $info.RamGB).ToLower() }

function Test-PcName([string]$n) {
    if (-not $n) { return '이름을 입력하세요.' }
    if ($n.Length -gt 15) { return "이름은 15자 이하여야 합니다. (현재 $($n.Length)자)" }
    if ($n -notmatch '^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?$') { return '영문, 숫자, 하이픈(-)만 쓸 수 있고 하이픈으로 시작하거나 끝날 수 없습니다.' }
    if ($n -match '^\d+$') { return '숫자만으로는 만들 수 없습니다.' }
    return $null
}

function Rename-KitPc([string]$NewName) {
    $cmd = "Rename-Computer -NewName '$NewName' -Force -ErrorAction Stop"
    $p = Start-Process powershell -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-Command', $cmd
    return $p.ExitCode
}

# ---------- wallpaper ----------
$script:KitPalette = @(
    @{ n = '짙은 네이비'; c = @(22, 32, 54) },
    @{ n = '슬레이트';    c = @(44, 54, 70) },
    @{ n = '포레스트';    c = @(26, 46, 40) },
    @{ n = '틸';          c = @(21, 48, 54) },
    @{ n = '플럼';        c = @(44, 34, 56) },
    @{ n = '웜 그레이';   c = @(56, 54, 52) },
    @{ n = '버건디';      c = @(58, 32, 38) },
    @{ n = '검정';        c = @(0, 0, 0) }
)
function ConvertFrom-KitHex([string]$hex) {
    if ($hex -match '^#?([0-9A-Fa-f]{6})$') {
        $h = $Matches[1]
        return @([Convert]::ToInt32($h.Substring(0, 2), 16), [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16))
    }
    return $null
}

function New-KitWallpaperBitmap([int]$W, [int]$H, [string]$name, [string]$label, [int[]]$rgb, $info) {
    $dot = [string][char]0x00B7
    $lines = @($info.Model, $info.CpuShort, "$($info.RamGB) GB RAM   $dot   $($info.DiskText)", $info.GpuShort, $info.OsText)
    if ($info.Ip) { $lines += "IP  $($info.Ip)" }
    $bmp = New-Object System.Drawing.Bitmap $W, $H
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'
    $g.Clear([System.Drawing.Color]::FromArgb($rgb[0], $rgb[1], $rgb[2]))
    $gold  = [System.Drawing.Color]::FromArgb(201, 169, 110)
    $white = [System.Drawing.Color]::FromArgb(245, 245, 245)
    $gray  = [System.Drawing.Color]::FromArgb(185, 188, 195)
    $fBig   = New-Object System.Drawing.Font('Segoe UI Light', ($H * 0.085), [System.Drawing.FontStyle]::Regular, 'Pixel')
    $fSmall = New-Object System.Drawing.Font('Segoe UI', ($H * 0.024), [System.Drawing.FontStyle]::Regular, 'Pixel')
    $fLabel = New-Object System.Drawing.Font('Segoe UI', ($H * 0.03), [System.Drawing.FontStyle]::Regular, 'Pixel')
    $right = New-Object System.Drawing.StringFormat; $right.Alignment = 'Far'
    $x = $W * 0.94
    $bigH = $fBig.Height; $lineH = $fSmall.Height * 1.35
    $labelH = 0; if ($label) { $labelH = $fLabel.Height + ($H * 0.012) }
    $blockH = $labelH + $bigH + ($H * 0.03) + ($lines.Count * $lineH)
    $y = ($H - $blockH) / 2
    if ($label) { $g.DrawString($label, $fLabel, (New-Object System.Drawing.SolidBrush $gold), $x, $y, $right); $y += $labelH }
    $g.DrawString($name, $fBig, (New-Object System.Drawing.SolidBrush $white), $x, $y, $right)
    $y += $bigH + ($H * 0.008)
    $pen = New-Object System.Drawing.Pen $gold, ([math]::Max(2, $H * 0.002))
    $g.DrawLine($pen, $x - ($W * 0.12), $y, $x, $y)
    $y += $H * 0.022
    foreach ($l in $lines) { $g.DrawString($l, $fSmall, (New-Object System.Drawing.SolidBrush $gray), $x, $y, $right); $y += $lineH }
    $g.Dispose()
    return $bmp
}

function Set-KitWallpaper([string]$name, [string]$label, [int[]]$rgb, $info) {
    $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $bmp = New-KitWallpaperBitmap $b.Width $b.Height $name $label $rgb $info
    $path = Join-Path (Join-Path $env:USERPROFILE 'Pictures') 'pc_info_wallpaper.png'
    New-Item -ItemType Directory (Split-Path $path) -Force | Out-Null
    $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name WallpaperStyle -Value '10'
    Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name TileWallpaper -Value '0'
    [KitNative]::SystemParametersInfo(20, 0, $path, 3) | Out-Null
    return $path
}

# ---------- dev environment ----------
$script:DevTools = @(
    @{ n = 'Git';                cmd = 'git';    id = 'Git.Git' },
    @{ n = 'GitHub CLI (gh)';    cmd = 'gh';     id = 'GitHub.cli' },
    @{ n = 'Node.js LTS';        cmd = 'node';   id = 'OpenJS.NodeJS.LTS' },
    @{ n = 'Python 3';           cmd = 'python'; id = 'Python.Python.3.12' },
    @{ n = 'Visual Studio Code'; cmd = 'code';   id = 'Microsoft.VisualStudioCode' },
    @{ n = 'Claude Code';        cmd = 'claude'; id = '' }
)
function Test-DevTool($t) {
    if (Get-Command $t.cmd -ErrorAction SilentlyContinue) { return $true }
    if ($t.cmd -eq 'claude' -and (Test-Path (Join-Path $env:USERPROFILE '.local\bin\claude.exe'))) { return $true }
    if ($t.cmd -eq 'code' -and (Test-Path (Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\Code.exe'))) { return $true }
    return $false
}
function Install-DevTool($t, [scriptblock]$OnTick) {
    if ($t.id) {
        $proc = Start-Process winget -PassThru -WindowStyle Hidden -ArgumentList 'install', '--id', $t.id, '-e', '--silent', '--accept-package-agreements', '--accept-source-agreements'
    } else {
        $proc = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-Command', 'irm https://claude.ai/install.ps1 | iex'
    }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while (-not $proc.HasExited) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 200; if ($OnTick) { & $OnTick $sw.Elapsed } }
    return $proc.ExitCode
}

# ---------- backup check ----------
$script:SecretPattern = '(^|[\s/])\.env($|\.)|\.pem$|\.pfx$|\.key$|id_rsa|credential|secret|token|service-account'
function Find-KitRepos([string]$root) {
    return @(Get-ChildItem -Path $root -Directory -Recurse -Depth 4 -Force -Filter .git -ErrorAction SilentlyContinue | ForEach-Object { $_.Parent.FullName })
}
function Get-KitRepoStatus([string]$r) {
    $branch = (git -C $r rev-parse --abbrev-ref HEAD 2>$null)
    $dirty = @(git -C $r status --porcelain 2>$null).Count
    $notes = @()
    if (-not (git -C $r remote 2>$null)) { $notes += 'GitHub에 연결되지 않음 (원격 저장소 없음)' }
    else {
        $up = (git -C $r rev-parse --abbrev-ref '@{u}' 2>$null)
        if (-not $up) { $notes += '이 브랜치가 아직 푸시되지 않음' }
        else { $ahead = [int](git -C $r rev-list --count '@{u}..HEAD' 2>$null); if ($ahead -gt 0) { $notes += "푸시하지 않은 커밋 $ahead 개" } }
    }
    if ($dirty -gt 0) { $notes += "저장(커밋)하지 않은 변경 $dirty 개" }
    $tracked = @(git -C $r ls-files 2>$null | Where-Object { $_ -match $script:SecretPattern })
    if ($tracked.Count -gt 0) { $notes += ('비밀 파일로 보이는 파일이 Git에 포함됨: ' + (($tracked | Select-Object -First 3) -join ', ')) }
    [pscustomobject]@{ Path = $r; Branch = $branch; Notes = $notes; Ok = ($notes.Count -eq 0) }
}

# ---------- Claude Code hook ----------
function Get-ClaudeSettingsPath { Join-Path (Join-Path $env:USERPROFILE '.claude') 'settings.json' }
function Test-AutoPushHook {
    $p = Get-ClaudeSettingsPath
    if (-not (Test-Path $p)) { return $false }
    return ((Get-Content $p -Raw) -match 'AutoPush\.ps1')
}
function Set-AutoPushHook([bool]$On) {
    $dir = Split-Path (Get-ClaudeSettingsPath); $settings = Get-ClaudeSettingsPath
    $cmd = 'powershell -NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $script:KitDir 'AutoPush.ps1') + '"'
    New-Item -ItemType Directory $dir -Force | Out-Null
    $cfg = New-Object psobject
    if (Test-Path $settings) {
        Copy-Item $settings ($settings + '.bak') -Force
        try { $cfg = Get-Content $settings -Raw | ConvertFrom-Json } catch { throw 'settings.json 형식이 올바르지 않아 중단했습니다.' }
        if ($null -eq $cfg) { $cfg = New-Object psobject }
    }
    if (-not $cfg.PSObject.Properties['hooks']) { $cfg | Add-Member -NotePropertyName hooks -NotePropertyValue (New-Object psobject) }
    $stop = @(); if ($cfg.hooks.PSObject.Properties['Stop']) { $stop = @($cfg.hooks.Stop) }
    $stop = @($stop | Where-Object { -not (($_.hooks | ForEach-Object { $_.command }) -match 'AutoPush\.ps1') })
    if ($On) { $stop += [pscustomobject]@{ hooks = @([pscustomobject]@{ type = 'command'; command = $cmd }) } }
    if ($cfg.hooks.PSObject.Properties['Stop']) { $cfg.hooks.Stop = $stop } else { $cfg.hooks | Add-Member -NotePropertyName Stop -NotePropertyValue $stop }
    [IO.File]::WriteAllText($settings, ($cfg | ConvertTo-Json -Depth 12), $script:Utf8NoBom)
}

# ---------- CLAUDE.md rules ----------
$script:RulesMarker = '<!-- PC_SetupKit rules -->'
$script:RulesText = @'
# 작업 규칙 (PC_SetupKit 표준)

## Git 규칙
- 작업 단위(기능 하나, 버그 하나)가 끝날 때마다 커밋하고 작업 브랜치에 푸시한다.
- `main`에는 직접 푸시하지 않는다. 브랜치 이름은 `<PC이름>/<작업>` 형식을 쓴다.
- 비밀 값(`.env`, 토큰, API 키)과 환자정보, 병원 내부 자료는 절대 커밋하지 않는다.
- 푸시하지 않은 커밋은 그 PC가 고장나면 사라진다. 작업을 멈추기 전에 반드시 푸시한다.

## 인계 메모
- 작업을 마칠 때 `NOTES.md`의 "현재 상태"와 "다음 할 일"을 갱신한다.
- 다른 PC나 클라우드 세션이 `NOTES.md`만 읽고 이어서 작업할 수 있게 쓴다.
'@
$script:NotesText = @'
# 인계 메모

## 현재 상태
- (여기에 지금까지 한 일을 적는다)

## 다음 할 일
- (다음 작업을 적는다)
'@
function Add-KitClaudeRules([string]$repo) {
    if (-not (Test-Path (Join-Path $repo '.git'))) { return "Git 저장소가 아님: $repo" }
    $out = @()
    $cm = Join-Path $repo 'CLAUDE.md'
    $text = $script:RulesMarker + "`r`n" + $script:RulesText
    if (Test-Path $cm) {
        $cur = [IO.File]::ReadAllText($cm)
        if ($cur.Contains($script:RulesMarker)) { $out += 'CLAUDE.md에 이미 규칙이 있음' }
        else { [IO.File]::WriteAllText($cm, $cur.TrimEnd() + "`r`n`r`n" + $text, $script:Utf8NoBom); $out += 'CLAUDE.md에 규칙을 추가함' }
    } else { [IO.File]::WriteAllText($cm, $text, $script:Utf8NoBom); $out += 'CLAUDE.md를 만듦' }
    $nt = Join-Path $repo 'NOTES.md'
    if (-not (Test-Path $nt)) { [IO.File]::WriteAllText($nt, $script:NotesText, $script:Utf8NoBom); $out += 'NOTES.md를 만듦' }
    return ($repo + ' : ' + ($out -join ', '))
}

# ---------- update ----------
$script:ObsoleteFiles = 'PC_Setup.ps1', 'DevSetup.ps1', 'BackupCheck.ps1', 'HookSetup.ps1', 'ClaudeMdSetup.ps1', 'Update.ps1'
function Get-KitUpdateInfo {
    try {
        $hdr = @{ 'User-Agent' = 'PC_SetupKit' }
        try {
            $rel = Invoke-RestMethod "https://api.github.com/repos/$($script:KitRepo)/releases/latest" -Headers $hdr -TimeoutSec 8
            $r = @{ id = "release:$($rel.tag_name)"; label = "릴리스 $($rel.tag_name)"; zip = $rel.zipball_url }
        } catch {
            $c = Invoke-RestMethod "https://api.github.com/repos/$($script:KitRepo)/commits/main" -Headers $hdr -TimeoutSec 8
            $r = @{ id = "commit:$($c.sha)"; label = "커밋 $($c.sha.Substring(0, 7))"; zip = "https://api.github.com/repos/$($script:KitRepo)/zipball/$($c.sha)" }
        }
        if ($r.id -eq (Get-KitVersion)) { return $null }
        return $r
    } catch { return $null }
}
function Install-KitUpdate($info, [string]$TargetDir) {
    $hdr = @{ 'User-Agent' = 'PC_SetupKit' }
    $tmp = Join-Path $env:TEMP ('pcsetupkit_' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory $tmp | Out-Null
    try {
        $zip = Join-Path $tmp 'u.zip'
        Invoke-WebRequest $info.zip -Headers $hdr -OutFile $zip -UseBasicParsing
        Expand-Archive $zip -DestinationPath (Join-Path $tmp 'x') -Force
        $src = Get-ChildItem (Join-Path $tmp 'x') -Directory | Select-Object -First 1
        Get-ChildItem $src.FullName -File | Where-Object { ($_.Extension -in '.ps1', '.bat' -and $_.Name -ne 'Build_Installer.ps1') -or $_.Name -eq 'VERSION' } |
            ForEach-Object { Copy-Item $_.FullName (Join-Path $TargetDir $_.Name) -Force }
        foreach ($o in $script:ObsoleteFiles) { Remove-Item (Join-Path $TargetDir $o) -Force -ErrorAction SilentlyContinue }
        [IO.File]::WriteAllText((Join-Path $TargetDir 'version.txt'), $info.id, $script:Utf8NoBom)
    } finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}

# ---------- common Claude Code skill ----------
$script:SkillText = @'
---
name: versioned-releases
description: 프로그램, 설치 파일, 바로가기, 스크립트 도구, 화면(UI)을 만들거나 버전업·배포(release)할 때 사용한다. 화면은 가시성·가독성·직관성·통일성·간결함 원칙으로 만든다. 버전을 아이콘(바로가기) 이름, 배포 파일 이름, 창 제목, UI 화면에 모두 표시하고, 옛 버전의 바로가기와 파일이 남지 않게 정리하며, 실제 진입점으로 실행해 확인한 뒤 GitHub Release로 배포한다. Use whenever creating, bumping or releasing a versioned app, installer, script or shortcut.
---

# 버전 표시 · 배포 규칙

## 1. 버전의 기준은 한 곳
- 저장소 맨 위의 `VERSION` 파일(예: `1.6.0`)이 유일한 기준이다. 코드에 버전 숫자를 따로 적지 않는다.
- Git 태그와 GitHub Release 이름은 `VERSION`과 같게 쓴다. 버전을 올리지 않고 배포하지 않는다.

## 2. 버전이 보여야 하는 곳 (모두)
| 위치 | 예 |
|---|---|
| 아이콘(바로가기) 이름과 설명 | `프로그램이름 v1.6.0` |
| 배포 파일 이름 | `Name_Installer_v1.6.0.exe` |
| 프로그램을 열었을 때 창 제목 | `프로그램이름 v1.6.0` |
| 화면(UI) 안, 하단 상태줄 또는 정보 영역 | `v1.6.0` |
| 설치 마법사 제목 | `... 설치 v1.6.0` |

## 3. 옛 버전 정리
- 설치와 업데이트 때, 같은 프로그램의 다른 버전 이름 바로가기와 옛 파일을 지우고 새 이름으로 바꾼다.
- 사용자가 지운 바로가기를 업데이트가 멋대로 다시 만들지 않는다. (없으면 만들지 않고, 있으면 이름만 바꾼다.)

## 4. 배포 순서
1. `VERSION`을 올리고 README와 변경 내용을 고친다.
2. 파일 이름에 버전이 들어가도록 빌드한다.
3. **실제 진입점**(바탕화면 바로가기를 더블클릭하는 것과 같은 방식)으로 실행해 창이 눈에 보이는지 확인한다. 스크립트를 직접 돌린 결과만 믿지 않는다.
4. 변경을 `main`에 병합하고, 같은 버전 이름으로 GitHub Release를 만들고, 배포 파일을 첨부한다.
5. 시험에 쓴 임시 파일과 폴더를 지운다.

## 5. UI 원칙 (화면이 있는 모든 프로그램)
- **가시성**: 현재 상태, 결과, 주의할 것은 한눈에 보이게 한다. 글자와 배경의 대비를 충분히 두고, 알림 창은 항상 맨 앞에 띄운다.
- **가독성**: 글꼴 9pt 이상(한글은 맑은 고딕), 여백과 줄 간격을 넉넉히, 한 화면에 정보를 너무 많이 넣지 않는다. 쉬운 말을 쓴다.
- **직관성**: 한 화면은 한 목적. 버튼 이름은 눌렀을 때 일어나는 일을 동사로 쓴다(예: "바탕화면 적용"). 기본값은 안전한 쪽으로 두고, 되돌리기 어려운 동작은 확인 창을 거친다. 설치는 "다음 > 설치 > 마침" 흐름을 따른다.
- **고급스러움과 통일성**: 모든 화면에서 같은 글꼴, 간격, 색 규칙을 쓴다. 색은 주조색 하나와 강조색 하나 정도로 절제하고 장식은 최소로 한다.
- **간결함과 무중복**: 같은 정보는 한 곳에만 보여준다. 안내문은 한 문장으로 쓴다. 설명이 길어지는 옵션은 설명을 늘리지 말고 옵션을 줄이거나 없앤다.
- **점검**: 화면을 이미지로 캡처해 직접 보고 잘림, 겹침, 중복 문구가 없는지 확인한 뒤 배포한다.

## 6. 함정 (겪은 사례)
- 콘솔 없이 숨겨 시작하는 프로그램은 알림 창이 다른 창 뒤에 숨는다. 알림은 항상 맨 앞(TopMost)으로 띄우고 오류는 파일에도 남긴다.
- 자동 업데이트 확인을 시작 단계에 넣으면 창이 안 뜨는 원인이 된다. 업데이트는 버튼으로 한다.
- 개발자 PC에서 `Start-Process -WindowStyle Hidden`으로 시험하면 창까지 숨겨져 잘못 판단한다.
- GitHub의 "최신 릴리스" 응답은 새 Release 직후 잠시 이전 값을 줄 수 있다. 설치 시험은 응답이 바뀐 것을 확인하고 한다.
- 한글이 들어간 PowerShell 스크립트는 UTF-8 BOM으로 저장한다.
- AI 앱(샌드박스) 안에서 한 설치 시험은 `AppData` 쓰기가 앱 전용 폴더로 돌려져 실제 사용자 경로와 다를 수 있다. 마지막 확인은 사용자가 직접 받은 설치 파일로 한다.
'@
function Get-KitSkillPath { Join-Path (Join-Path (Join-Path (Join-Path $env:USERPROFILE '.claude') 'skills') 'versioned-releases') 'SKILL.md' }
function Test-KitSkill { Test-Path (Get-KitSkillPath) }
function Install-KitSkill {
    $p = Get-KitSkillPath
    New-Item -ItemType Directory (Split-Path $p) -Force | Out-Null
    [IO.File]::WriteAllText($p, $script:SkillText, $script:Utf8NoBom)
    return $p
}
