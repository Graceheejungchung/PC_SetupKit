# PC_Setup.ps1 - PC name = install year (2 digits) + CPU (i5/i7/...) + RAM (GB) + "g"
# Renames the computer (asks for admin) and sets a black spec wallpaper.
# Keep this file ASCII only (Windows PowerShell 5.1 reads it as ANSI).
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @"
using System.Runtime.InteropServices;
public class Wall {
    [DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern int SystemParametersInfo(int a, int b, string c, int d);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
}
"@
# report real (physical) pixels, not DPI-scaled ones
[Wall]::SetProcessDPIAware() | Out-Null

$cs  = Get-CimInstance Win32_ComputerSystem
$os  = Get-CimInstance Win32_OperatingSystem
$cpuName = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
$gpuName = (Get-CimInstance Win32_VideoController | Select-Object -First 1).Name
$diskBytes = (Get-CimInstance Win32_DiskDrive | Measure-Object Size -Sum).Sum

# ---- build the name -------------------------------------------------------
# Win32_OperatingSystem.InstallDate is reset by every Windows feature upgrade,
# so collect several clues and use the EARLIEST sane one:
#   1) first Windows install (registry history of upgrades)  2) current OS install date
#   3) BIOS release date (factory)  4) oldest user profile folder
$now = Get-Date
$cands = @{}
$cands['Windows install (current)'] = $os.InstallDate
try {
    $hist = Get-ChildItem 'HKLM:\SYSTEM\Setup' -ErrorAction Stop | Where-Object { $_.PSChildName -like 'Source OS*' }
    foreach ($k in $hist) {
        $t = (Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue).InstallTime
        if ($t) { $cands["Windows install ($($k.PSChildName))"] = [DateTime]::FromFileTime([int64]$t) }
    }
} catch {}
try {
    $bd = (Get-CimInstance Win32_BIOS | Select-Object -First 1).ReleaseDate
    if ($bd) { $cands['BIOS release'] = $bd }
} catch {}
try {
    $pf = Get-ChildItem 'C:\Users' -Directory -Force -ErrorAction Stop |
        Where-Object { $_.Name -notmatch '^(Public|Default.*|All Users)$' } |
        Sort-Object CreationTime | Select-Object -First 1
    if ($pf) { $cands['Oldest user profile'] = $pf.CreationTime }
} catch {}
$sane = $cands.GetEnumerator() | Where-Object { $_.Value.Year -ge 2005 -and $_.Value -le $now.AddDays(1) }
$earliest = $sane | Sort-Object Value | Select-Object -First 1
if ($earliest) { $yy = $earliest.Value.ToString('yy') } else { $yy = $os.InstallDate.ToString('yy') }

$cpuCode = 'pc'
if     ($cpuName -match 'Core\(TM\)\s+Ultra\s+([3579])') { $cpuCode = 'u' + $Matches[1] }
elseif ($cpuName -match 'Core\(TM\)\s+(i[3579])')        { $cpuCode = $Matches[1] }
elseif ($cpuName -match 'Ryzen\s+(?:AI\s+)?([3579])')    { $cpuCode = 'r' + $Matches[1] }
elseif ($cpuName -match 'Celeron|Pentium')               { $cpuCode = 'cp' }

$ramGB = [math]::Round($cs.TotalPhysicalMemory / 1GB)
$baseName = ("{0}{1}{2}g" -f $yy, $cpuCode, $ramGB).ToLower()

$curName = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters' -ErrorAction SilentlyContinue).Hostname
if (-not $curName) { $curName = [System.Net.Dns]::GetHostName() }

$screens = [System.Windows.Forms.Screen]::AllScreens
$resList = @()
foreach ($sc in $screens) { $resList += ("{0}x{1}" -f $sc.Bounds.Width, $sc.Bounds.Height) }
$resText = $resList -join ' + '

Write-Host ""
Write-Host "  Year clues (earliest is used):"
foreach ($c in ($cands.GetEnumerator() | Sort-Object Value)) {
    Write-Host ("    {0:yyyy-MM-dd}  {1}" -f $c.Value, $c.Key)
}
Write-Host "  Current name : $curName"
Write-Host "  Year used    : 20$yy"
Write-Host "  Display      : $resText"
Write-Host "  CPU          : $cpuName"
Write-Host "  RAM          : $ramGB GB"
Write-Host "  New name     : $baseName"
Write-Host ""
Write-Host "  If several PCs on the same network would get the same name,"
Write-Host "  add a number (example: 2 -> $baseName-2)."
$yIn = (Read-Host "  Year to use, 2 digits (blank = $yy)").Trim()
if ($yIn -match '^\d\d$') { $yy = $yIn; $baseName = ("{0}{1}{2}g" -f $yy, $cpuCode, $ramGB).ToLower() }
elseif ($yIn) { Write-Host "  Need 2 digits. Ignored." }
Write-Host "  Name         : $baseName"
$suf = (Read-Host "  Number to add (blank = none)").Trim()
if ($suf -notmatch '^[A-Za-z0-9]*$') { Write-Host "  Letters/digits only. Ignored."; $suf = '' }
$newName = $baseName
if ($suf) { $newName = "$baseName-$suf" }

# ---- rename (needs admin) -------------------------------------------------
$renamed = $false
if ($curName -cne $newName) {
    $ans = Read-Host "  Rename this PC to '$newName'? (Y/N)"
    if ($ans -match '^[Yy]') {
        try {
            $cmd = "Rename-Computer -NewName '$newName' -Force -ErrorAction Stop"
            $p = Start-Process powershell -Verb RunAs -Wait -PassThru -ArgumentList '-NoProfile', '-Command', $cmd
            if ($p.ExitCode -eq 0) { $renamed = $true; Write-Host "  Rename done. Restart needed." }
            else { Write-Host "  Rename failed (exit $($p.ExitCode))." }
        } catch { Write-Host "  Rename cancelled or failed: $($_.Exception.Message)" }
    } else { Write-Host "  Rename skipped." }
} else { Write-Host "  Name already '$newName'." }

# the wallpaper shows the new name only if the rename went through (or was already set)
$showName = $curName
if ($renamed -or $curName -ceq $newName) { $showName = $newName }

# ---- wallpaper color (saved in config.json next to this script) ------------
$palette = @(
    @{ n = 'Deep navy';  c = @(22, 32, 54) },
    @{ n = 'Slate';      c = @(44, 54, 70) },
    @{ n = 'Forest';     c = @(26, 46, 40) },
    @{ n = 'Teal';       c = @(21, 48, 54) },
    @{ n = 'Plum';       c = @(44, 34, 56) },
    @{ n = 'Warm gray';  c = @(56, 54, 52) },
    @{ n = 'Burgundy';   c = @(58, 32, 38) },
    @{ n = 'Black';      c = @(0, 0, 0) }
)
$cfgPath = Join-Path $PSScriptRoot 'config.json'
$cfg = New-Object psobject
if (Test-Path $cfgPath) { try { $cfg = Get-Content $cfgPath -Raw | ConvertFrom-Json } catch {} }
$bgRgb = $palette[0].c; $bgName = $palette[0].n
if ($cfg.PSObject.Properties['color'] -and $cfg.color -match '^#?([0-9A-Fa-f]{6})$') {
    $hx = $Matches[1]
    $bgRgb = @([Convert]::ToInt32($hx.Substring(0, 2), 16), [Convert]::ToInt32($hx.Substring(2, 2), 16), [Convert]::ToInt32($hx.Substring(4, 2), 16))
    $bgName = "#$hx"
}
Write-Host ""
Write-Host "  Wallpaper color (current: $bgName):"
for ($i = 0; $i -lt $palette.Count; $i++) { Write-Host ("    {0}) {1}" -f ($i + 1), $palette[$i].n) }
$pick = (Read-Host "  Number, or #RRGGBB (blank = keep current)").Trim()
if ($pick -match '^[1-8]$') { $bgRgb = $palette[[int]$pick - 1].c; $bgName = $palette[[int]$pick - 1].n }
elseif ($pick -match '^#?([0-9A-Fa-f]{6})$') {
    $hx = $Matches[1]
    $bgRgb = @([Convert]::ToInt32($hx.Substring(0, 2), 16), [Convert]::ToInt32($hx.Substring(2, 2), 16), [Convert]::ToInt32($hx.Substring(4, 2), 16))
    $bgName = "#$hx"
}
elseif ($pick) { Write-Host "  Not recognized. Keeping $bgName." }
$bgHex = '{0:X2}{1:X2}{2:X2}' -f $bgRgb[0], $bgRgb[1], $bgRgb[2]
$cfg | Add-Member -NotePropertyName color -NotePropertyValue $bgHex -Force
try { $cfg | ConvertTo-Json | Set-Content $cfgPath -Encoding ASCII } catch { Write-Host "  (Could not save color: $($_.Exception.Message))" }

# ---- wallpaper ------------------------------------------------------------
$cpuShort = ($cpuName -replace '\(R\)|\(TM\)', '' -replace '@.*$', '' -replace '\s+', ' ').Trim()
$gpuShort = ($gpuName -replace '\(R\)|\(TM\)', '' -replace '\s+', ' ').Trim()
$diskGB = $diskBytes / 1e9
if ($diskGB -ge 900) { $diskText = ("{0:0.#} TB" -f ($diskGB / 1000)) } else { $diskText = ("{0:0} GB" -f $diskGB) }
$osText = ($os.Caption -replace 'Microsoft ', '').Trim()
$ip = (Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -notmatch '^(127|169\.254)' } |
    Select-Object -First 1).IPAddress
$model = $cs.Model -replace '\s*PCI Desktop PC', ''
if ($model -notlike "$($cs.Manufacturer)*") { $model = "$($cs.Manufacturer) $model" }
$dot = [string][char]0x00B7

$lines = @($model.Trim(), $cpuShort, "$ramGB GB RAM   $dot   $diskText", $gpuShort, "Display  $resText", $osText)
if ($ip) { $lines += "IP  $ip" }

$b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$W = $b.Width; $H = $b.Height
$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = 'AntiAlias'
$g.TextRenderingHint = 'AntiAliasGridFit'
$g.Clear([System.Drawing.Color]::FromArgb($bgRgb[0], $bgRgb[1], $bgRgb[2]))

$gold  = [System.Drawing.Color]::FromArgb(201, 169, 110)
$white = [System.Drawing.Color]::FromArgb(245, 245, 245)
$gray  = [System.Drawing.Color]::FromArgb(185, 188, 195)
$fBig   = New-Object System.Drawing.Font('Segoe UI Light', ($H * 0.085), [System.Drawing.FontStyle]::Regular, 'Pixel')
$fSmall = New-Object System.Drawing.Font('Segoe UI', ($H * 0.024), [System.Drawing.FontStyle]::Regular, 'Pixel')

$right = New-Object System.Drawing.StringFormat
$right.Alignment = 'Far'
$x = $W * 0.94
$bigH = $fBig.Height
$lineH = $fSmall.Height * 1.35
$blockH = $bigH + ($H * 0.03) + ($lines.Count * $lineH)
$y = ($H - $blockH) / 2

$g.DrawString($showName, $fBig, (New-Object System.Drawing.SolidBrush $white), $x, $y, $right)
$y += $bigH + ($H * 0.008)
$pen = New-Object System.Drawing.Pen $gold, ([math]::Max(2, $H * 0.002))
$g.DrawLine($pen, $x - ($W * 0.12), $y, $x, $y)
$y += $H * 0.022
foreach ($l in $lines) {
    $g.DrawString($l, $fSmall, (New-Object System.Drawing.SolidBrush $gray), $x, $y, $right)
    $y += $lineH
}
$g.Dispose()

$path = Join-Path (Join-Path $env:USERPROFILE 'Pictures') 'pc_info_wallpaper.png'
$bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()

Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name WallpaperStyle -Value '10'
Set-ItemProperty 'HKCU:\Control Panel\Desktop' -Name TileWallpaper -Value '0'
[Wall]::SystemParametersInfo(20, 0, $path, 3) | Out-Null
Write-Host "  Wallpaper set: $path"

if ($renamed) {
    $r = Read-Host "  Restart now to apply the new name? (Y/N)"
    if ($r -match '^[Yy]') { shutdown /r /t 5 }
}
