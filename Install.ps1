# Install.ps1 - installer wizard for PC_SetupKit (UTF-8 with BOM; keep the BOM).
param([switch]$Silent, [string]$UpdateMode = 'ask', [string]$ScreenshotDir)
$src = $PSScriptRoot
. (Join-Path $src 'Kit_Core.ps1')
$target = Join-Path $env:LOCALAPPDATA 'PC_SetupKit'
$script:KitDir = $target
$shortcutName = 'PC이름짓기 및 환경조성'

function Invoke-KitInstall([string]$mode, [bool]$makeShortcut, [scriptblock]$Log) {
    New-Item -ItemType Directory $target -Force | Out-Null
    & $Log "설치 폴더: $target"
    Get-ChildItem $src -File | Where-Object { $_.Extension -in '.ps1', '.bat' -and $_.Name -ne 'Build_Installer.ps1' } | ForEach-Object {
        $d = Join-Path $target $_.Name
        if ($_.FullName -ne $d) { Copy-Item $_.FullName $d -Force }
    }
    & $Log '프로그램 파일을 복사했습니다.'
    $old = Join-Path $env:LOCALAPPDATA 'PC_Setup'
    $cfgNew = Join-Path $target 'config.json'
    if ((Test-Path (Join-Path $old 'config.json')) -and -not (Test-Path $cfgNew)) { Copy-Item (Join-Path $old 'config.json') $cfgNew; & $Log '이전 버전 설정을 가져왔습니다.' }
    $desk = [Environment]::GetFolderPath('Desktop')
    Remove-Item (Join-Path $desk 'PC Setup.lnk') -Force -ErrorAction SilentlyContinue
    if (Test-Path $old) { Remove-Item $old -Recurse -Force -ErrorAction SilentlyContinue }
    foreach ($o in $script:ObsoleteFiles) { Remove-Item (Join-Path $target $o) -Force -ErrorAction SilentlyContinue }
    Set-KitValue 'update' $mode
    if ($mode -ne 'off') {
        & $Log 'GitHub에서 최신 버전을 확인하는 중...'
        Remove-Item (Join-Path $target 'version.txt') -ErrorAction SilentlyContinue
        $u = Get-KitUpdateInfo
        if ($u) { try { Install-KitUpdate $u $target; & $Log "최신 버전을 적용했습니다: $($u.label)" } catch { & $Log "업데이트를 건너뜀: $($_.Exception.Message)" } }
        else { & $Log '최신 버전을 확인하지 못해 포함된 버전을 사용합니다.' }
    }
    if ($makeShortcut) {
        $w = New-Object -ComObject WScript.Shell
        $s = $w.CreateShortcut((Join-Path $desk ($shortcutName + '.lnk')))
        $s.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $s.Arguments = '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "' + (Join-Path $target 'PC_SetupKit.ps1') + '"'
        $s.WorkingDirectory = $target; $s.WindowStyle = 7
        $s.IconLocation = "$env:SystemRoot\System32\imageres.dll,109"
        $s.Save()
        & $Log "바탕화면에 '$shortcutName' 바로가기를 만들었습니다."
    }
    & $Log '설치가 끝났습니다.'
}

if ($Silent) { Invoke-KitInstall $UpdateMode $true { param($m) Write-Host $m }; return }

# ---------------- wizard ----------------
$font = New-Object System.Drawing.Font('Malgun Gothic', 9.5)
$big = New-Object System.Drawing.Font('Malgun Gothic', 14, [System.Drawing.FontStyle]::Bold)
function New-Ctl($type, $text, $x, $y, $w, $h) {
    $c = New-Object "System.Windows.Forms.$type"; if ($null -ne $text) { $c.Text = $text }
    $c.Location = New-Object System.Drawing.Point($x, $y); $c.Size = New-Object System.Drawing.Size($w, $h); $c.Font = $font; return $c
}
$form = New-Object System.Windows.Forms.Form
$form.Text = 'PC이름짓기 및 환경조성 설치'; $form.ClientSize = New-Object System.Drawing.Size(600, 400)
Set-KitFront $form
$form.StartPosition = 'CenterScreen'; $form.FormBorderStyle = 'FixedDialog'; $form.MaximizeBox = $false; $form.Font = $font

$head = New-Object System.Windows.Forms.Panel; $head.Location = New-Object System.Drawing.Point(0, 0); $head.Size = New-Object System.Drawing.Size(600, 64); $head.BackColor = [System.Drawing.Color]::White
$lbTitle = New-Ctl Label '' 20 16 560 32; $lbTitle.Font = $big; $head.Controls.Add($lbTitle); $form.Controls.Add($head)
$line = New-Object System.Windows.Forms.Label; $line.Location = New-Object System.Drawing.Point(0, 64); $line.Size = New-Object System.Drawing.Size(600, 2); $line.BorderStyle = 'Fixed3D'; $form.Controls.Add($line)

function New-Page { $p = New-Object System.Windows.Forms.Panel; $p.Location = New-Object System.Drawing.Point(20, 80); $p.Size = New-Object System.Drawing.Size(560, 250); $p.Visible = $false; $form.Controls.Add($p); return $p }
$p1 = New-Page; $p2 = New-Page; $p3 = New-Page; $p4 = New-Page
$p1.Controls.Add((New-Ctl Label ("이 프로그램은 여러 PC를 구분하고 작업 환경을 갖추는 데 도움을 줍니다.`r`n`r`n  •  PC 이름 만들기 (연도 + CPU + RAM, 접두어/접미어 지원)`r`n  •  PC 사양을 보여주는 바탕화면 만들기`r`n  •  Claude Code 개발 환경 설치`r`n  •  GitHub 백업 점검, 자동 커밋·푸시`r`n`r`n설치를 계속하려면 [다음]을 누르세요.") 0 10 560 200))

$p2.Controls.Add((New-Ctl Label '업데이트 방식을 고르세요. (나중에 프로그램 안에서 바꿀 수 있습니다)' 0 6 560 22))
$rbAsk = New-Ctl RadioButton '실행할 때마다 물어보기 (기본)' 10 38 500 24; $rbAsk.Checked = $true
$rbAuto = New-Ctl RadioButton '자동으로 업데이트' 10 66 500 24
$rbOff = New-Ctl RadioButton '업데이트하지 않음' 10 94 500 24
$ckShort = New-Ctl CheckBox '바탕화면에 바로가기 만들기' 10 136 500 24; $ckShort.Checked = $true
$p2.Controls.AddRange(@($rbAsk, $rbAuto, $rbOff, $ckShort))
$p2.Controls.Add((New-Ctl Label "설치 위치: $target" 10 180 540 40))

$txLog = New-Ctl TextBox $null 0 30 560 190; $txLog.Multiline = $true; $txLog.ReadOnly = $true; $txLog.ScrollBars = 'Vertical'
$bar = New-Object System.Windows.Forms.ProgressBar; $bar.Location = New-Object System.Drawing.Point(0, 4); $bar.Size = New-Object System.Drawing.Size(560, 20); $bar.Style = 'Marquee'
$p3.Controls.AddRange(@($bar, $txLog))
$lbDone = New-Ctl Label '' 0 10 560 60; $lbDone.Font = $big
$ckRun = New-Ctl CheckBox '지금 PC이름짓기 및 환경조성 실행' 10 90 400 26; $ckRun.Checked = $true
$p4.Controls.AddRange(@($lbDone, $ckRun))

$btnBack = New-Ctl Button '< 뒤로' 330 350 80 30; $btnNext = New-Ctl Button '다음 >' 416 350 80 30; $btnCancel = New-Ctl Button '취소' 506 350 80 30
$form.Controls.AddRange(@($btnBack, $btnNext, $btnCancel)); $form.AcceptButton = $btnNext
$pages = @($p1, $p2, $p3, $p4); $titles = '설치를 시작합니다', '설치 옵션', '설치 중', '설치 완료'
$script:page = 0; $script:installed = $false
function Show-Page([int]$i) {
    $script:page = $i
    for ($k = 0; $k -lt 4; $k++) { $pages[$k].Visible = ($k -eq $i) }
    $lbTitle.Text = $titles[$i]
    $btnBack.Enabled = ($i -eq 1); $btnCancel.Enabled = ($i -lt 2)
    switch ($i) { 1 { $btnNext.Text = '설치' } 3 { $btnNext.Text = '마침'; $btnBack.Visible = $false; $btnCancel.Visible = $false } default { $btnNext.Text = '다음 >' } }
    $btnNext.Enabled = ($i -ne 2)
}
$btnBack.Add_Click({ Show-Page ($script:page - 1) })
$btnCancel.Add_Click({ $form.Close() })
$btnNext.Add_Click({
    switch ($script:page) {
        0 { Show-Page 1 }
        1 {
            Show-Page 2; [System.Windows.Forms.Application]::DoEvents()
            $mode = 'ask'; if ($rbAuto.Checked) { $mode = 'auto' } elseif ($rbOff.Checked) { $mode = 'off' }
            try {
                Invoke-KitInstall $mode $ckShort.Checked { param($m) $txLog.AppendText($m + "`r`n"); [System.Windows.Forms.Application]::DoEvents() }
                $script:installed = $true; $lbDone.Text = '설치가 끝났습니다.'
            } catch { $lbDone.Text = '설치 중 문제가 생겼습니다.'; $txLog.AppendText("오류: $($_.Exception.Message)`r`n"); $ckRun.Checked = $false; $ckRun.Enabled = $false }
            $bar.Style = 'Continuous'; $bar.Value = 100
            Show-Page 3
        }
        3 {
            if ($ckRun.Checked -and $script:installed) {
                Start-Process (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden', '-File', (Join-Path $target 'PC_SetupKit.ps1')
            }
            $form.Close()
        }
    }
})
Show-Page 0
if ($ScreenshotDir) {
    $form.Show(); New-Item -ItemType Directory $ScreenshotDir -Force | Out-Null
    foreach ($i in 0, 1) {
        Show-Page $i; [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 300; [System.Windows.Forms.Application]::DoEvents()
        $bmp = New-Object System.Drawing.Bitmap $form.Width, $form.Height
        $form.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle 0, 0, $form.Width, $form.Height))
        $bmp.Save((Join-Path $ScreenshotDir ("wizard{0}.png" -f ($i + 1))), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    }
    $form.Close(); return
}
[void]$form.ShowDialog()
