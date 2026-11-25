# 24/11 — rà lối vào: mở từng mục của "Công cụ học tập", chụp màn, ghi lại nếu màn báo lỗi / trống bất thường.
# Đọc kết quả bằng mắt từ ảnh (script chỉ đánh dấu nghi vấn). Dùng: SV đã đăng nhập, đang ở Tổng quan.
param([string]$Out = 'D:\DLU-LMS\RealData\screens\24-11-sweep', [string]$Serial = 'emulator-5554', [string]$Login = '2212472')
. (Join-Path $PSScriptRoot 'AdbUi.ps1'); $script:Serial = $Serial
. (Join-Path $PSScriptRoot 'Session.ps1')
New-Item -ItemType Directory -Force $Out | Out-Null
$tools = 'Lịch hạn nộp', 'Kế hoạch tuần', 'Mục tiêu học tập', 'Nhắc nhở', 'Học tập trung', 'Thẻ ôn tập', 'Phân tích học tập', 'Thành tích', 'Điểm danh'
$rows = @()
foreach ($t in $tools) {
    Ensure-App
    if (-not (Find-Ui '^Công cụ học tập$')) {
        for ($k = 0; $k -lt 3 -and -not (Find-Ui '^Tổng quan$'); $k++) { Back; Start-Sleep 1 }
        $n = Scroll-To '^Công cụ học tập'
        Tap-Node (@(Find-Ui '^Tất cả$' -Clickable)[-1]); Start-Sleep 2
    }
    $n = Scroll-To ("^" + [regex]::Escape($t))
    $node = @(Find-Ui ("^" + [regex]::Escape($t)) -Clickable)[0]
    if (-not $node) { $rows += [pscustomobject]@{ tool = $t; opened = $false; suspect = 'không tìm thấy lối vào' }; continue }
    $sw = [Diagnostics.Stopwatch]::StartNew(); Tap-Node $node
    Start-Sleep 4
    $labels = (Get-UiNodes | ForEach-Object Label) -join ' | '
    $suspect = if ($labels -match 'Không thể tải|Chưa tải được|Lỗi|Exception|lỗi') { 'có thông báo lỗi' } else { '' }
    $file = ($t -replace '[^\w]', '_')
    Save-Screen (Join-Path $Out "$file.png")
    $rows += [pscustomobject]@{ tool = $t; opened = $true; suspect = $suspect }
    Back; Start-Sleep 2
    if (Find-Ui 'Phiên học đang chạy|chưa lưu') { Tap-Ui '^Rời màn hình$|^Ở lại$' 3 -Clickable | Out-Null; Back; Start-Sleep 1 }
}
$rows | Format-Table -AutoSize | Out-String
$rows | ConvertTo-Json | Set-Content (Join-Path $Out 'sweep.json') -Encoding utf8
