# Kit_Core.ps1 - shared functions for PC_SetupKit (this file is UTF-8 with BOM; keep the BOM).
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
if (-not ('KitNative' -as [type])) {
Add-Type @"
using System.Runtime.InteropServices;
public class KitNative {
    [DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern int SystemParametersInfo(int a, int b, string c, int d);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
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
function Install-DevTool($t) {
    if ($t.id) {
        $proc = Start-Process winget -PassThru -WindowStyle Hidden -ArgumentList 'install', '--id', $t.id, '-e', '--silent', '--accept-package-agreements', '--accept-source-agreements'
    } else {
        $proc = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-Command', 'irm https://claude.ai/install.ps1 | iex'
    }
    while (-not $proc.HasExited) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 200 }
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
        Get-ChildItem $src.FullName -File | Where-Object { $_.Extension -in '.ps1', '.bat' -and $_.Name -ne 'Build_Installer.ps1' } |
            ForEach-Object { Copy-Item $_.FullName (Join-Path $TargetDir $_.Name) -Force }
        foreach ($o in $script:ObsoleteFiles) { Remove-Item (Join-Path $TargetDir $o) -Force -ErrorAction SilentlyContinue }
        [IO.File]::WriteAllText((Join-Path $TargetDir 'version.txt'), $info.id, $script:Utf8NoBom)
    } finally { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}
