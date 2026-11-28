<#
  25/11 — Ảnh giao diện sau đăng nhập cho mục E: cỡ màn (wm size/density), cỡ chữ (font_scale), sáng/tối (cmd uimode night).
  Mỗi cấu hình: SV (Tổng quan, Việc cần làm, Kế hoạch tuần, Học phần, Học vụ) và GV (Lớp tôi dạy, chi tiết lớp, Cần hỗ trợ, So sánh).
  Ảnh chứa dữ liệu thật → chỉ lưu dưới D:\DLU-LMS\RealData\ (ngoài Git). Cuối lượt trả cấu hình gốc của emulator.
  1080 px ngang: density 480 ≈ 360 dp; 420 ≈ 411 dp (gốc); 443 ≈ 390 dp; 402 ≈ 430 dp.
#>
param([string]$Out = 'D:\DLU-LMS\RealData\screens\25-11-ui', [string]$Serial = 'emulator-5554',
      [string[]]$Configs = @('360dp-1.0-light', '360dp-1.3-light', '390dp-1.0-dark', '430dp-1.3-dark'),
      [string]$Student = '2212472', [string]$Teacher = (Get-Content (Join-Path $PSScriptRoot '..\..\.local\demo-teachers.txt'))[0])
$ErrorActionPreference = 'Stop'
$script:Serial = $Serial
. (Join-Path $PSScriptRoot 'AdbUi.ps1')
. (Join-Path $PSScriptRoot 'Session.ps1')
New-Item -ItemType Directory -Force $Out | Out-Null
$dens = @{ '360dp' = 480; '390dp' = 443; '411dp' = 420; '430dp' = 402 }
$log = [Collections.Generic.List[object]]::new()
if ($Configs.Count -eq 1 -and $Configs[0] -match ',') { $Configs = $Configs[0] -split ',' | ForEach-Object { $_.Trim(" '") } }
function Part([string]$cfg, [string]$what, [scriptblock]$b) {
    try { & $b } catch { $log.Add([pscustomobject]@{ config = $cfg; screen = "BỎ QUA $what"; drawn = $_.Exception.Message }) }
}
function Snap([string]$cfg, [string]$name) {
    Start-Sleep 2
    $p = Join-Path $Out "$cfg-$name.png"; Save-Screen $p
    $log.Add([pscustomobject]@{ config = $cfg; screen = $name; drawn = (Test-ScreenDrawn $p 5) })
}
# Đổi tài khoản để chụp: tắt hẳn rồi mở lại (app không lưu phiên) — dùng được cho cả bản gọn và bản đầy đủ.
function Fresh-SignIn([string]$login, [string]$ready) {
    Adb-Ok shell am force-stop $script:package | Out-Null
    Adb-Ok shell monkey -p $script:package -c android.intent.category.LAUNCHER 1 | Out-Null
    Wait-Ui '^Đăng nhập$' 60 -Clickable | Out-Null
    Quick-SignIn $login $ready
}
function Nav([int]$i) { @(Get-UiNodes | Where-Object { $_.Y -gt 1900 -and $_.Clickable -and $_.Label -match "Thẻ $($i + 1) trong \d+" })[0] }
try {
    foreach ($c in $Configs) {
        $size, $font, $mode = $c -split '-'
        Adb shell wm density $dens[$size] | Out-Null
        Adb shell settings put system font_scale $font | Out-Null
        Adb shell cmd uimode night ($(if ($mode -eq 'dark') { 'yes' } else { 'no' })) | Out-Null
        Adb-Ok shell am force-stop $script:package | Out-Null
        Adb-Ok shell monkey -p $script:package -c android.intent.category.LAUNCHER 1 | Out-Null
        Wait-Ui '^Đăng nhập$|Tổng quan|Lớp tôi dạy' 60 | Out-Null
        Fresh-SignIn $Student 'Tổng quan|Trang chủ'; Snap $c 'sv-tong-quan'
        Part $c 'sv-viec' { $n = Nav 2; if ($n) { Tap-Node $n; Snap $c 'sv-viec-can-lam'; Swipe-Up 900; Snap $c 'sv-viec-can-lam-cuon' } }
        Part $c 'sv-hoc-phan' { $n = Nav 1; if ($n) { Tap-Node $n; Snap $c 'sv-hoc-phan'
            $first = @(Get-UiNodes | Where-Object { $_.Clickable -and $_.Y -gt 700 -and $_.Y -lt 1800 -and -not $_.Editable -and $_.Label -match '\S{4,}' } | Sort-Object Y)[0]
            if ($first) { Tap-Node $first; Snap $c 'sv-chi-tiet-hoc-phan'; Back; Start-Sleep 1 } } }
        Part $c 'sv-hoc-vu' { $n = Nav 4; if ($n) { Tap-Node $n; Snap $c 'sv-hoc-vu' } }
        Part $c 'sv-ke-hoach' { $n = Nav 0; if ($n) { Tap-Node $n; Start-Sleep 1
            Tap-Node (@(Find-Ui '^Cá nhân$' -Clickable)[0]); Start-Sleep 1
            Tap-Ui '^Công cụ học tập' 10 -Clickable | Out-Null; Start-Sleep 1
            if (Scroll-To '^Kế hoạch tuần' 6) { Tap-Node (@(Find-Ui '^Kế hoạch tuần' -Clickable)[0]); Snap $c 'sv-ke-hoach'
                $add = @(Find-Ui '^Thêm việc học$' -Clickable)[0]
                if ($add) { Tap-Node $add; Start-Sleep 1; $e = @(Get-UiNodes | Where-Object Editable)[0]; if ($e) { Tap-Node $e }; Snap $c 'sv-them-viec-ban-phim'; Back; Start-Sleep 1; Back; Start-Sleep 1 }
                Back; Start-Sleep 1 }
            Back; Start-Sleep 1; Back; Start-Sleep 1 } }
        Fresh-SignIn $Teacher 'lượt ghi danh|Lớp tôi dạy|Trang chủ'; Snap $c 'gv-lop-toi-day'
        Part $c 'gv-lop' { $row = @(Get-UiNodes | Where-Object { $_.Clickable -and $_.Y -gt 900 -and $_.Y -lt 1900 -and $_.Label -match 'SV|sinh viên' } | Sort-Object Y)[0]
        if ($row) { Tap-Node $row; Wait-Ui '^Điểm danh' 40 | Out-Null; Snap $c 'gv-chi-tiet-lop'
            $att = @(Find-Ui '^Điểm danh' -Clickable)[0]; if ($att) { Tap-Node $att; Wait-Ui 'Trên LMS' 30 | Out-Null; Snap $c 'gv-diem-danh'; Back; Start-Sleep 1 }
            Back; Start-Sleep 1 } }
        Part $c 'gv-so-sanh' { $cmp = @(Find-Ui '^So sánh tiến độ các lớp$' -Clickable)[0]
        if ($cmp) { Tap-Node $cmp; Wait-Ui 'lớp · dữ liệu LMS' 60 | Out-Null; Snap $c 'gv-so-sanh'; Back; Start-Sleep 1 } }
        Part $c 'gv-can-ho-tro' { $n = Nav 1; if ($n) { Tap-Node $n; Wait-Ui 'sinh viên cần hỗ trợ|Không có sinh viên cần hỗ trợ' 90 | Out-Null; Snap $c 'gv-can-ho-tro' } }
        Adb-Ok shell am force-stop $script:package | Out-Null
    }
} finally {
    Adb shell wm density reset | Out-Null
    Adb shell settings put system font_scale 1.0 | Out-Null
    Adb shell cmd uimode night no | Out-Null
    $log | Export-Csv (Join-Path $Out 'shots.csv') -Encoding utf8
}
$log | Format-Table -AutoSize | Out-String
