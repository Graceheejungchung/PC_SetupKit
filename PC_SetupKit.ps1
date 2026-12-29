# PC_SetupKit.ps1 - main window (UTF-8 with BOM; keep the BOM).
param([string]$ScreenshotDir)
. (Join-Path $PSScriptRoot 'Kit_Core.ps1')
$font = New-Object System.Drawing.Font('Malgun Gothic', 9)
$bold = New-Object System.Drawing.Font('Malgun Gothic', 9, [System.Drawing.FontStyle]::Bold)

function New-Ctl($type, $text, $x, $y, $w, $h) {
    $c = New-Object "System.Windows.Forms.$type"
    if ($null -ne $text) { $c.Text = $text }
    $c.Location = New-Object System.Drawing.Point($x, $y); $c.Size = New-Object System.Drawing.Size($w, $h); $c.Font = $font
    return $c
}
function Add-Log($box, [string]$msg) { $box.AppendText($msg + "`r`n") }

# ---------- startup update check ----------
if (-not $ScreenshotDir) {
    $mode = Get-KitValue 'update' 'ask'
    if ($mode -ne 'off') {
        $upd = Get-KitUpdateInfo
        if ($upd) {
            $go = ($mode -eq 'auto')
            if (-not $go) {
                $a = [System.Windows.Forms.MessageBox]::Show("새 버전이 있습니다: $($upd.label)`r`n지금 업데이트할까요?", 'PC_SetupKit 업데이트', 'YesNo', 'Question')
                $go = ($a -eq 'Yes')
            }
            if ($go) {
                try {
                    Install-KitUpdate $upd $PSScriptRoot
                    Start-Process powershell -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden', '-File', (Join-Path $PSScriptRoot 'PC_SetupKit.ps1')
                    return
                } catch { [System.Windows.Forms.MessageBox]::Show("업데이트 실패: $($_.Exception.Message)", 'PC_SetupKit', 'OK', 'Warning') | Out-Null }
            }
        }
    }
}

$info = Get-KitSystemInfo
$clues = Get-KitYearClues $info

$form = New-Object System.Windows.Forms.Form
$form.Text = 'PC이름짓기 및 환경조성'
$form.Size = New-Object System.Drawing.Size(820, 770)
$form.StartPosition = 'CenterScreen'; $form.Font = $font
$ver = Get-KitVersion
$status = New-Object System.Windows.Forms.StatusStrip
$sl = New-Object System.Windows.Forms.ToolStripStatusLabel; $sl.Text = "PC_SetupKit  $ver"; [void]$status.Items.Add($sl)
$tabs = New-Object System.Windows.Forms.TabControl; $tabs.Dock = 'Fill'; $tabs.Font = $font
$form.Controls.Add($tabs); $form.Controls.Add($status)
function New-Tab($title) { $t = New-Object System.Windows.Forms.TabPage; $t.Text = $title; $t.Padding = New-Object System.Windows.Forms.Padding(8); [void]$tabs.TabPages.Add($t); return $t }

# =============== TAB 1: name + wallpaper ===============
$t1 = New-Tab 'PC 이름 · 바탕화면'
$gInfo = New-Ctl GroupBox '이 PC 정보' 10 8 770 92
$gInfo.Controls.Add((New-Ctl Label "모델: $($info.Model)     OS: $($info.OsText)" 12 22 745 20))
$gInfo.Controls.Add((New-Ctl Label "CPU: $($info.CpuShort)" 12 42 745 20))
$gInfo.Controls.Add((New-Ctl Label "RAM $($info.RamGB) GB   ·   디스크 $($info.DiskText)   ·   모니터 $($info.Resolution)" 12 62 745 20))
$t1.Controls.Add($gInfo)

$gYear = New-Ctl GroupBox '연도 단서 (가장 이른 날짜를 기본으로 사용합니다)' 10 106 770 118
$lbClues = New-Ctl ListBox $null 12 22 480 88
foreach ($c in $clues) { [void]$lbClues.Items.Add(("{0:yyyy-MM-dd}   {1}" -f $c.Date, $c.Label)) }
$gYear.Controls.Add($lbClues)
$gYear.Controls.Add((New-Ctl Label '사용할 연도 (2자리)' 510 26 240 20))
$cbYear = New-Ctl ComboBox $null 510 48 100 24
$years = @($clues | ForEach-Object { $_.Date.ToString('yy') } | Select-Object -Unique)
foreach ($y in $years) { [void]$cbYear.Items.Add($y) }
if ($years.Count -gt 0) { $cbYear.Text = $years[0] } else { $cbYear.Text = (Get-Date).ToString('yy') }
$gYear.Controls.Add($cbYear)
$gYear.Controls.Add((New-Ctl Label '실제 구매 연도와 다르면 직접 입력하세요.' 510 78 250 32))
$t1.Controls.Add($gYear)

$gName = New-Ctl GroupBox '이름 만들기' 10 230 770 128
$gName.Controls.Add((New-Ctl Label '접두어' 12 24 80 20)); $gName.Controls.Add((New-Ctl Label '기본 이름(자동)' 172 24 140 20)); $gName.Controls.Add((New-Ctl Label '접미어' 352 24 80 20))
$cbPrefix = New-Ctl ComboBox $null 12 46 150 24
foreach ($p in '', 'OSC-', 'OSC') { [void]$cbPrefix.Items.Add($p) }
$cbPrefix.Text = [string](Get-KitValue 'prefix' '')
$txBase = New-Ctl TextBox $null 172 46 170 24; $txBase.ReadOnly = $true
$txSuffix = New-Ctl TextBox $null 352 46 100 24; $txSuffix.Text = [string](Get-KitValue 'suffix' '')
$gName.Controls.AddRange(@($cbPrefix, $txBase, $txSuffix))
$gName.Controls.Add((New-Ctl Label '예: OSC- + 20i764g + -2 → OSC-20i764g-2' 462 48 300 20))
$ckDirect = New-Ctl CheckBox '이름을 직접 입력' 12 78 150 22
$txFinal = New-Ctl TextBox $null 172 76 280 24; $txFinal.ReadOnly = $true
$lbValid = New-Ctl Label '' 462 78 300 40; $lbValid.ForeColor = [System.Drawing.Color]::Firebrick
$gName.Controls.AddRange(@($ckDirect, $txFinal, $lbValid))
$gName.Controls.Add((New-Ctl Label "현재 이름: $($info.CurrentName)" 12 104 440 20))
$t1.Controls.Add($gName)

$gWall = New-Ctl GroupBox '바탕화면' 10 364 770 190
$gWall.Controls.Add((New-Ctl Label '상단 라벨 (예: PC 1)' 12 24 150 20))
$txLabel = New-Ctl TextBox $null 12 46 150 24; $txLabel.Text = [string](Get-KitValue 'label' '')
$gWall.Controls.Add($txLabel)
$gWall.Controls.Add((New-Ctl Label '바탕 색' 12 82 150 20))
$cbColor = New-Ctl ComboBox $null 12 104 150 24; $cbColor.DropDownStyle = 'DropDownList'
foreach ($p in $script:KitPalette) { [void]$cbColor.Items.Add($p.n) }
[void]$cbColor.Items.Add('직접 선택...')
$gWall.Controls.Add($cbColor)
$script:bgRgb = $script:KitPalette[0].c
$saved = ConvertFrom-KitHex ([string](Get-KitValue 'color' ''))
$cbColor.SelectedIndex = 0
if ($saved) {
    $script:bgRgb = $saved
    $match = -1
    for ($i = 0; $i -lt $script:KitPalette.Count; $i++) { if (($script:KitPalette[$i].c -join ',') -eq ($saved -join ',')) { $match = $i } }
    if ($match -ge 0) { $cbColor.SelectedIndex = $match }
    else { [void]$cbColor.Items.Add('저장된 색'); $cbColor.SelectedIndex = $cbColor.Items.Count - 1 }
}
$pic = New-Object System.Windows.Forms.PictureBox; $pic.Location = New-Object System.Drawing.Point(190, 22); $pic.Size = New-Object System.Drawing.Size(284, 160)
$pic.SizeMode = 'Zoom'; $pic.BorderStyle = 'FixedSingle'; $gWall.Controls.Add($pic)
$gWall.Controls.Add((New-Ctl Label '(미리보기)' 484 24 100 20))
$t1.Controls.Add($gWall)

$btnRename = New-Ctl Button '이름 변경 적용 (관리자 권한)' 10 566 250 36
$btnWall   = New-Ctl Button '바탕화면 적용' 270 566 160 36
$btnBoth   = New-Ctl Button '둘 다 적용' 440 566 160 36
$btnRename.Font = $bold; $btnWall.Font = $bold; $btnBoth.Font = $bold
$t1.Controls.AddRange(@($btnRename, $btnWall, $btnBoth))
$txLog1 = New-Ctl TextBox $null 10 608 770 60; $txLog1.Multiline = $true; $txLog1.ReadOnly = $true; $txLog1.ScrollBars = 'Vertical'
$t1.Controls.Add($txLog1)

function Get-FinalName {
    if ($ckDirect.Checked) { return $txFinal.Text.Trim() }
    return ($cbPrefix.Text.Trim() + $txBase.Text + $txSuffix.Text.Trim())
}
function Update-Preview {
    $yy = $cbYear.Text.Trim()
    if ($yy -match '^\d\d$') { $txBase.Text = Get-KitBaseName $yy $info } else { $txBase.Text = '' }
    if (-not $ckDirect.Checked) { $txFinal.Text = ($cbPrefix.Text.Trim() + $txBase.Text + $txSuffix.Text.Trim()) }
    $err = Test-PcName (Get-FinalName)
    $lbValid.Text = $err
    $ok = (-not $err)
    $btnRename.Enabled = $ok; $btnBoth.Enabled = $ok
    $nm = Get-FinalName; if (-not $nm) { $nm = $info.CurrentName }
    $old = $pic.Image
    $pic.Image = New-KitWallpaperBitmap 640 360 $nm $txLabel.Text.Trim() $script:bgRgb $info
    if ($old) { $old.Dispose() }
}
foreach ($c in @($cbYear, $cbPrefix)) { $c.Add_TextChanged({ Update-Preview }) }
$txSuffix.Add_TextChanged({ Update-Preview }); $txFinal.Add_TextChanged({ if ($ckDirect.Checked) { Update-Preview } })
$txLabel.Add_TextChanged({ Update-Preview })
$ckDirect.Add_CheckedChanged({ $txFinal.ReadOnly = (-not $ckDirect.Checked); $cbPrefix.Enabled = (-not $ckDirect.Checked); $txSuffix.Enabled = (-not $ckDirect.Checked); Update-Preview })
$cbColor.Add_SelectedIndexChanged({
    $i = $cbColor.SelectedIndex
    if ($i -ge 0 -and $i -lt $script:KitPalette.Count) { $script:bgRgb = $script:KitPalette[$i].c }
    elseif ($i -eq $script:KitPalette.Count) {
        $dlg = New-Object System.Windows.Forms.ColorDialog; $dlg.FullOpen = $true
        if ($dlg.ShowDialog() -eq 'OK') { $script:bgRgb = @($dlg.Color.R, $dlg.Color.G, $dlg.Color.B) }
    }
    Update-Preview
})
function Save-NameSettings {
    Set-KitValue 'prefix' $cbPrefix.Text.Trim(); Set-KitValue 'suffix' $txSuffix.Text.Trim(); Set-KitValue 'label' $txLabel.Text.Trim()
    Set-KitValue 'color' ('{0:X2}{1:X2}{2:X2}' -f $script:bgRgb[0], $script:bgRgb[1], $script:bgRgb[2])
}
function Invoke-Rename {
    $nm = Get-FinalName
    if ($nm -ceq $info.CurrentName) { Add-Log $txLog1 "이미 '$nm' 입니다."; return $true }
    $a = [System.Windows.Forms.MessageBox]::Show("이 PC의 이름을 '$nm' (으)로 바꿀까요?`r`n`r`n병원 네트워크 등에서 PC 이름으로 접근 권한을 등록했다면 변경 후 접속이 막힐 수 있습니다.`r`n변경은 재부팅 후 적용됩니다.", '이름 변경', 'YesNo', 'Question')
    if ($a -ne 'Yes') { Add-Log $txLog1 '이름 변경을 취소했습니다.'; return $false }
    try {
        $code = Rename-KitPc $nm
        if ($code -eq 0) { Add-Log $txLog1 "이름 변경 완료: $nm (재부팅 후 적용)"; return $true }
        Add-Log $txLog1 "이름 변경 실패 (코드 $code)"
    } catch { Add-Log $txLog1 "이름 변경 취소 또는 실패: $($_.Exception.Message)" }
    return $false
}
function Invoke-Wallpaper([string]$nm) {
    try { $p = Set-KitWallpaper $nm $txLabel.Text.Trim() $script:bgRgb $info; Add-Log $txLog1 "바탕화면을 적용했습니다: $p" }
    catch { Add-Log $txLog1 "바탕화면 적용 실패: $($_.Exception.Message)" }
}
$btnRename.Add_Click({ Save-NameSettings; [void](Invoke-Rename) })
$btnWall.Add_Click({ Save-NameSettings; $nm = Get-FinalName; if (Test-PcName $nm) { $nm = $info.CurrentName }; Invoke-Wallpaper $nm })
$btnBoth.Add_Click({ Save-NameSettings; $nm = Get-FinalName; $ok = Invoke-Rename; if ($ok) { Invoke-Wallpaper $nm } else { Invoke-Wallpaper $info.CurrentName } })

# =============== TAB 2: dev environment ===============
$t2 = New-Tab '개발 환경'
$t2.Controls.Add((New-Ctl Label 'Claude Code 작업에 필요한 프로그램입니다. 이미 설치된 것은 건너뜁니다.' 10 10 760 20))
$clb = New-Ctl CheckedListBox $null 10 40 500 150; $clb.CheckOnClick = $true; $t2.Controls.Add($clb)
$btnDevRefresh = New-Ctl Button '상태 새로 고침' 520 40 160 32
$btnDevInstall = New-Ctl Button '선택 항목 설치' 520 80 160 36; $btnDevInstall.Font = $bold
$t2.Controls.AddRange(@($btnDevRefresh, $btnDevInstall))
$txLog2 = New-Ctl TextBox $null 10 200 770 300; $txLog2.Multiline = $true; $txLog2.ReadOnly = $true; $txLog2.ScrollBars = 'Vertical'; $t2.Controls.Add($txLog2)
$t2.Controls.Add((New-Ctl Label '설치 후에는 새 창을 열어 `gh auth login` 과 `claude` 로 로그인하세요. 일부 설치는 관리자 승인 창이 뜹니다.' 10 510 770 36))
function Update-DevList {
    $clb.Items.Clear()
    foreach ($t in $script:DevTools) {
        $ok = Test-DevTool $t
        $label = $t.n + $(if ($ok) { '   — 설치됨' } else { '   — 설치 필요' })
        [void]$clb.Items.Add($label, (-not $ok))
    }
}
$btnDevRefresh.Add_Click({ Update-DevList })
$btnDevInstall.Add_Click({
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Add-Log $txLog2 'winget를 찾을 수 없습니다. Microsoft Store에서 "앱 설치 관리자"를 업데이트하세요.'; return }
    $btnDevInstall.Enabled = $false
    for ($i = 0; $i -lt $script:DevTools.Count; $i++) {
        if (-not $clb.GetItemChecked($i)) { continue }
        $t = $script:DevTools[$i]
        if (Test-DevTool $t) { Add-Log $txLog2 "$($t.n): 이미 설치됨"; continue }
        Add-Log $txLog2 "$($t.n) 설치 중..."
        $code = Install-DevTool $t
        if ($code -eq 0) { Add-Log $txLog2 "$($t.n): 완료" } else { Add-Log $txLog2 "$($t.n): 종료 코드 $code (이미 최신이거나 실패했을 수 있음)" }
    }
    Update-DevList; Add-Log $txLog2 '끝났습니다. 새 창을 열어야 새 프로그램이 인식됩니다.'
    $btnDevInstall.Enabled = $true
})
Update-DevList

# =============== TAB 3: backup check ===============
$t3 = New-Tab '백업 점검'
$t3.Controls.Add((New-Ctl Label '작업 폴더를 훑어서 GitHub에 안전하게 올라가지 않은 것을 찾습니다. (읽기만 하며 아무것도 바꾸지 않습니다)' 10 10 770 20))
$txRoot = New-Ctl TextBox $null 10 40 560 24; $txRoot.Text = [string](Get-KitValue 'workRoot' '')
$btnBrowse3 = New-Ctl Button '찾아보기' 580 38 90 28; $btnScan = New-Ctl Button '점검 시작' 680 38 100 28; $btnScan.Font = $bold
$t3.Controls.AddRange(@($txRoot, $btnBrowse3, $btnScan))
$lv = New-Ctl ListView $null 10 78 770 460; $lv.View = 'Details'; $lv.FullRowSelect = $true; $lv.GridLines = $true
[void]$lv.Columns.Add('상태', 60); [void]$lv.Columns.Add('폴더', 330); [void]$lv.Columns.Add('브랜치', 110); [void]$lv.Columns.Add('내용', 260)
$t3.Controls.Add($lv)
$lbScan = New-Ctl Label '' 10 546 770 22; $lbScan.Font = $bold; $t3.Controls.Add($lbScan)
$btnBrowse3.Add_Click({ $d = New-Object System.Windows.Forms.FolderBrowserDialog; if ($d.ShowDialog() -eq 'OK') { $txRoot.Text = $d.SelectedPath } })
$btnScan.Add_Click({
    $root = $txRoot.Text.Trim().Trim('"')
    if (-not $root -or -not (Test-Path $root)) { [System.Windows.Forms.MessageBox]::Show('폴더를 찾을 수 없습니다.', '백업 점검') | Out-Null; return }
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { [System.Windows.Forms.MessageBox]::Show('git이 없습니다. "개발 환경" 탭에서 먼저 설치하세요.', '백업 점검') | Out-Null; return }
    Set-KitValue 'workRoot' $root
    $lv.Items.Clear(); $lbScan.Text = '점검 중...'; [System.Windows.Forms.Application]::DoEvents()
    $repos = Find-KitRepos $root; $warn = 0
    foreach ($r in $repos) {
        $s = Get-KitRepoStatus $r
        $text = $(if ($s.Ok) { '정상' } else { '주의' })
        $it = New-Object System.Windows.Forms.ListViewItem($text)
        [void]$it.SubItems.Add($s.Path); [void]$it.SubItems.Add([string]$s.Branch); [void]$it.SubItems.Add(($s.Notes -join ' / '))
        if (-not $s.Ok) { $warn++; $it.BackColor = [System.Drawing.Color]::MistyRose }
        [void]$lv.Items.Add($it); [System.Windows.Forms.Application]::DoEvents()
    }
    $lbScan.Text = "저장소 $($repos.Count)개 중 $warn 개에 주의가 필요합니다.  (해결: 커밋 후 푸시. 비밀 파일은 Git에서 제거하고 키를 새로 발급)"
})

# =============== TAB 4: Claude settings ===============
$t4 = New-Tab 'Claude Code 설정'
$g41 = New-Ctl GroupBox '자동 커밋 · 푸시 (Claude Code가 작업을 끝낼 때마다)' 10 10 770 150
$g41.Controls.Add((New-Ctl Label '작업 브랜치에만 자동으로 커밋하고 푸시합니다. main/master에는 올리지 않고, 비밀 파일(.env, 토큰 등)이 바뀌면 건너뜁니다.' 12 24 745 40))
$lbHook = New-Ctl Label '' 12 70 300 24; $lbHook.Font = $bold
$btnHookOn = New-Ctl Button '켜기' 12 100 120 32; $btnHookOff = New-Ctl Button '끄기' 142 100 120 32
$g41.Controls.AddRange(@($lbHook, $btnHookOn, $btnHookOff)); $t4.Controls.Add($g41)
function Update-HookState { if (Test-AutoPushHook) { $lbHook.Text = '현재: 켜짐' } else { $lbHook.Text = '현재: 꺼짐' } }
$btnHookOn.Add_Click({ try { Set-AutoPushHook $true; [System.Windows.Forms.MessageBox]::Show('켰습니다. Claude Code를 다시 시작하면 적용됩니다.', '자동 푸시') | Out-Null } catch { [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, '자동 푸시') | Out-Null }; Update-HookState })
$btnHookOff.Add_Click({ try { Set-AutoPushHook $false } catch { [System.Windows.Forms.MessageBox]::Show($_.Exception.Message, '자동 푸시') | Out-Null }; Update-HookState })
Update-HookState

$g42 = New-Ctl GroupBox 'CLAUDE.md 표준 규칙 + NOTES.md 인계 메모 넣기' 10 170 770 250
$g42.Controls.Add((New-Ctl Label '"작업 단위마다 커밋·푸시, 인계 메모 갱신" 규칙을 저장소에 넣습니다. 넣은 뒤 각 저장소에서 커밋하세요.' 12 24 745 20))
$txRepo = New-Ctl TextBox $null 12 52 540 24; $btnBrowse4 = New-Ctl Button '찾아보기' 562 50 90 28
$ckAll = New-Ctl CheckBox '이 폴더 아래의 모든 저장소에 적용' 12 84 300 22
$btnRules = New-Ctl Button '적용' 12 112 120 32; $btnRules.Font = $bold
$txLog4 = New-Ctl TextBox $null 12 152 745 88; $txLog4.Multiline = $true; $txLog4.ReadOnly = $true; $txLog4.ScrollBars = 'Vertical'
$g42.Controls.AddRange(@($txRepo, $btnBrowse4, $ckAll, $btnRules, $txLog4)); $t4.Controls.Add($g42)
$btnBrowse4.Add_Click({ $d = New-Object System.Windows.Forms.FolderBrowserDialog; if ($d.ShowDialog() -eq 'OK') { $txRepo.Text = $d.SelectedPath } })
$btnRules.Add_Click({
    $p = $txRepo.Text.Trim().Trim('"')
    if (-not $p -or -not (Test-Path $p)) { [System.Windows.Forms.MessageBox]::Show('폴더를 찾을 수 없습니다.', 'CLAUDE.md') | Out-Null; return }
    $targets = @($p); if ($ckAll.Checked) { $targets = Find-KitRepos $p }
    if ($targets.Count -eq 0) { Add-Log $txLog4 '저장소를 찾지 못했습니다.' }
    foreach ($t in $targets) { Add-Log $txLog4 (Add-KitClaudeRules $t) }
})

# =============== TAB 5: settings ===============
$t5 = New-Tab '설정 · 업데이트'
$g51 = New-Ctl GroupBox 'GitHub 업데이트' 10 10 770 150
$rbAsk = New-Ctl RadioButton '실행할 때마다 물어보기 (기본)' 14 26 400 22
$rbAuto = New-Ctl RadioButton '자동으로 업데이트' 14 52 400 22
$rbOff = New-Ctl RadioButton '업데이트하지 않음' 14 78 400 22
$g51.Controls.AddRange(@($rbAsk, $rbAuto, $rbOff))
switch ([string](Get-KitValue 'update' 'ask')) { 'auto' { $rbAuto.Checked = $true } 'off' { $rbOff.Checked = $true } default { $rbAsk.Checked = $true } }
$btnCheck = New-Ctl Button '지금 업데이트 확인' 14 106 180 32
$g51.Controls.Add($btnCheck); $t5.Controls.Add($g51)
$t5.Controls.Add((New-Ctl Label "설치된 버전: $ver" 10 170 500 22))
foreach ($rb in @($rbAsk, $rbAuto, $rbOff)) { $rb.Add_CheckedChanged({ if ($rbAuto.Checked) { Set-KitValue 'update' 'auto' } elseif ($rbOff.Checked) { Set-KitValue 'update' 'off' } else { Set-KitValue 'update' 'ask' } }) }
$btnCheck.Add_Click({
    $u = Get-KitUpdateInfo
    if (-not $u) { [System.Windows.Forms.MessageBox]::Show('최신 버전입니다. (또는 GitHub에 연결할 수 없습니다)', '업데이트') | Out-Null; return }
    if ([System.Windows.Forms.MessageBox]::Show("새 버전: $($u.label)`r`n업데이트하고 다시 시작할까요?", '업데이트', 'YesNo') -eq 'Yes') {
        try { Install-KitUpdate $u $PSScriptRoot; Start-Process powershell -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-WindowStyle', 'Hidden', '-File', (Join-Path $PSScriptRoot 'PC_SetupKit.ps1'); $form.Close() }
        catch { [System.Windows.Forms.MessageBox]::Show("업데이트 실패: $($_.Exception.Message)", '업데이트') | Out-Null }
    }
})

Update-Preview

if ($ScreenshotDir) {
    $form.Show(); [System.Windows.Forms.Application]::DoEvents()
    New-Item -ItemType Directory $ScreenshotDir -Force | Out-Null
    for ($i = 0; $i -lt $tabs.TabPages.Count; $i++) {
        $tabs.SelectedIndex = $i; [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 300; [System.Windows.Forms.Application]::DoEvents()
        $bmp = New-Object System.Drawing.Bitmap $form.Width, $form.Height
        $form.DrawToBitmap($bmp, (New-Object System.Drawing.Rectangle 0, 0, $form.Width, $form.Height))
        $bmp.Save((Join-Path $ScreenshotDir ("tab{0}.png" -f ($i + 1))), [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
    }
    $form.Close(); return
}
[void]$form.ShowDialog()
