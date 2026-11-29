<#
  28/11 (P6.2, P6.4) — Quay video dự phòng các luồng chính theo kịch bản bảo vệ, đồng thời bấm giờ từng bước (tổng duyệt
  tự động). Phía sinh viên: tài khoản của chủ dự án (chỉ hiện MSSV của chính chủ). Phía giảng viên: BẬT chế độ trình chiếu
  ("SV nn") trước khi mở bất kỳ danh sách nào. Không bấm Gửi nhắc / Nhắc N SV / Xuất CSV.
  Video có dữ liệu thật → chỉ ở D:\DLU-LMS\RealData\video-bao-ve\ (ngoài Git). Mật khẩu thử: $env:DLU_TEST_PASSWORD.
#>
param([string]$Out = 'D:\DLU-LMS\RealData\video-bao-ve', [string]$Serial = 'emulator-5554',
      [string]$Student = '2212472', [string]$Teacher = (Get-Content (Join-Path $PSScriptRoot '..\..\.local\demo-teachers.txt'))[0])
$ErrorActionPreference = 'Stop'
$script:Serial = $Serial
. (Join-Path $PSScriptRoot 'AdbUi.ps1')
. (Join-Path $PSScriptRoot 'Session.ps1')
New-Item -ItemType Directory -Force $Out | Out-Null
$adbExe = 'D:\DLU-LMS\Android\Sdk\platform-tools\adb.exe'
$times = [Collections.Generic.List[object]]::new()
$clock = [Diagnostics.Stopwatch]::new()
function Mark([string]$part, [string]$step) { $times.Add([pscustomobject]@{ phan = $part; buoc = $step; giay = [math]::Round($clock.Elapsed.TotalSeconds, 1) }) }
function Nav([int]$i) { @(Get-UiNodes | Where-Object { $_.Y -gt 1900 -and $_.Clickable -and $_.Label -match "Thẻ $($i + 1) trong \d+" })[0] }
function Start-Rec([string]$name) {
    $script:recName = $name
    Start-Process -FilePath $adbExe -ArgumentList @('-s', $Serial, 'shell', 'screenrecord', '--time-limit', '180', '--bit-rate', '4000000', "/sdcard/$name.mp4") -WindowStyle Hidden | Out-Null
    Start-Sleep 2; $clock.Restart()
}
function Stop-Rec {
    Adb shell pkill -INT screenrecord | Out-Null; Start-Sleep 3
    & $adbExe -s $Serial pull "/sdcard/$($script:recName).mp4" (Join-Path $Out "$($script:recName).mp4") 2>$null | Out-Null
    Adb shell rm -f "/sdcard/$($script:recName).mp4" | Out-Null
}
function Try-Step([string]$part, [string]$step, [scriptblock]$b) {
    try { & $b; Mark $part $step } catch { $times.Add([pscustomobject]@{ phan = $part; buoc = "LỖI ${step}: $($_.Exception.Message)"; giay = [math]::Round($clock.Elapsed.TotalSeconds, 1) }) }
}
function Fresh {
    Adb-Ok shell am force-stop $script:package | Out-Null
    Adb-Ok shell monkey -p $script:package -c android.intent.category.LAUNCHER 1 | Out-Null
    Wait-Ui '^Đăng nhập$' 60 -Clickable | Out-Null
}
try {
    Adb shell settings put system font_scale 1.0 | Out-Null
    # ---------------- Phần 1: sinh viên (Tổng quan → lý do mức → điểm cần đạt → kế hoạch tuần)
    Fresh; Quick-SignIn $Student 'Tổng quan'
    Start-Rec 'phan-1-sinh-vien'
    Try-Step 'SV' 'Tổng quan' { Tap-Node (Nav 0); Wait-Ui 'Số liệu tính đến' 20 | Out-Null; Start-Sleep 4 }
    Try-Step 'SV' 'Vì sao ở mức này' {
        Tap-Node (@(Find-Ui 'Cảnh báo cao nhất')[0]); Start-Sleep 3
        Scroll-To 'Vì sao ở mức này|Làm gì để lên mức' 6 | Out-Null; Start-Sleep 5; Back; Start-Sleep 2 }
    Try-Step 'SV' 'Điểm cần đạt' { Tap-Node (Nav 3); Start-Sleep 6 }
    Try-Step 'SV' 'Kế hoạch tuần' {
        Tap-Node (@(Find-Ui '^Cá nhân$' -Clickable)[0]); Start-Sleep 1
        Tap-Ui '^Công cụ học tập' 10 -Clickable | Out-Null; Start-Sleep 1
        Scroll-To '^Kế hoạch tuần' 6 | Out-Null; Tap-Node (@(Find-Ui '^Kế hoạch tuần' -Clickable)[0])
        Wait-Ui 'Đã học \d+/\d+ phút' 20 | Out-Null; Start-Sleep 6
        Back; Start-Sleep 1; Back; Start-Sleep 1 }
    Stop-Rec
    # ---------------- Phần 2: giảng viên ở chế độ trình chiếu (lớp đang dạy → cần hỗ trợ → dự báo qua môn → điểm danh)
    Fresh; Quick-SignIn $Teacher 'lượt ghi danh'
    Tap-Ui '^Tài khoản$' 10 -Clickable | Out-Null; Start-Sleep 2
    $sw = @(Get-UiNodes | Where-Object { $_.Label -match 'Chế độ trình chiếu' })[0]
    if (-not $sw) { throw 'không thấy công tắc chế độ trình chiếu: dừng, không quay màn giảng viên' }
    if (-not ($sw.Checked -or $sw.Selected)) { Tap-Node $sw; Start-Sleep 1 }
    Back; Start-Sleep 1
    Start-Rec 'phan-2-giang-vien'
    Try-Step 'GV' 'Lớp tôi dạy' { Start-Sleep 4 }
    Try-Step 'GV' 'Mở một lớp' {
        # Dòng LỚP ("… · 124 SV"), không phải dòng tổng của học kỳ ("… 360 sinh viên", bấm vào chỉ mở/thu nhóm).
        $row = @(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -match '\d+ SV' -and $_.Y -gt 600 -and $_.Y -lt 2000 } | Sort-Object Y)[0]
        Tap-Node $row; Start-Sleep 5 }
    Try-Step 'GV' 'Điểm danh (chỉ xem)' {
        Tap-Ui '^Điểm danh' 10 -Clickable | Out-Null; Start-Sleep 5; Back; Start-Sleep 1; Back; Start-Sleep 1 }
    Try-Step 'GV' 'Cần hỗ trợ' {
        Tap-Node (Nav 1); Wait-Ui 'sinh viên cần hỗ trợ|Không có sinh viên cần hỗ trợ' 90 | Out-Null; Start-Sleep 4
        $s = @(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -match '^SV \d+' } | Sort-Object Y)[0]
        if ($s) { Tap-Node $s; Start-Sleep 6; Back; Start-Sleep 1 } }
    Try-Step 'GV' 'Dự báo qua môn' { Tap-Node (Nav 2); Start-Sleep 8 }
    Stop-Rec
} finally {
    Adb shell pkill -INT screenrecord | Out-Null
    $times | Export-Csv (Join-Path $Out 'bam-gio.csv') -Encoding utf8
}
$times | Format-Table -AutoSize | Out-String -Width 200
Get-ChildItem $Out -Filter *.mp4 | Select-Object Name, Length | Format-Table | Out-String
