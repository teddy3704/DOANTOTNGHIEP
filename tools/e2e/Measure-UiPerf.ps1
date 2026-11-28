# 24/11 — đo hiệu năng giao diện trên emulator cho GV nhiều lớp (không phải thời gian SQL).
# (1) Thời gian từ lúc bấm đến khi số liệu hiện trên màn (đo bằng vòng chờ UI; có cộng độ trễ dump ~0,5–2 s — ghi rõ).
# (2) Khung hình khi cuộn: `dumpsys gfxinfo <pkg> reset` → 8 lần vuốt → đọc tổng khung, khung giật, phân vị 50/90/99.
param([string]$Login = (Get-Content (Join-Path $PSScriptRoot '..\..\.local\demo-teachers.txt'))[0], [string]$Out = 'D:\DLU-LMS\RealData\perf\24-11', [string]$Serial = 'emulator-5554')
. (Join-Path $PSScriptRoot 'AdbUi.ps1'); $script:Serial = $Serial
. (Join-Path $PSScriptRoot 'Session.ps1')
New-Item -ItemType Directory -Force $Out | Out-Null
$pkg = 'com.example.lms_mobile_app'
function Frames([string]$what) {
    Adb shell dumpsys gfxinfo $pkg reset | Out-Null
    for ($i = 0; $i -lt 8; $i++) { Swipe-Up 1100; Start-Sleep -Milliseconds 400 }
    $g = (Adb shell dumpsys gfxinfo $pkg) -join "`n"
    $m = @{}
    foreach ($k in 'Total frames rendered', 'Janky frames', '50th percentile', '90th percentile', '99th percentile') {
        $x = [regex]::Match($g, [regex]::Escape($k) + ':\s*([^\n]+)'); if ($x.Success) { $m[$k] = $x.Groups[1].Value.Trim() }
    }
    [pscustomobject]@{ screen = $what; frames = $m['Total frames rendered']; janky = $m['Janky frames']; p50 = $m['50th percentile']; p90 = $m['90th percentile']; p99 = $m['99th percentile'] }
}
$rows = @()
Quick-SignOut
$ed = @(); for ($w = 0; $w -lt 20 -and $ed.Count -lt 2; $w++) { $ed = @(Get-UiNodes | Where-Object Editable); if ($ed.Count -lt 2) { Start-Sleep 1 } }
Tap-Node $ed[0]; Clear-Field; Send-Text $Login; Hide-Keyboard; Start-Sleep -Milliseconds 400
$ed = @(Get-UiNodes | Where-Object Editable); Tap-Node $ed[1]; Clear-Field; Send-Text $env:DLU_TEST_PASSWORD; Hide-Keyboard; Start-Sleep -Milliseconds 400
$sw = [Diagnostics.Stopwatch]::StartNew(); Tap-Ui '^Đăng nhập$' 10 -Clickable | Out-Null
$n = Wait-Ui 'lượt ghi danh' 90; $t1 = $sw.ElapsedMilliseconds
$rows += [pscustomobject]@{ screen = 'Đăng nhập → Lớp tôi dạy (số tổng hiện)'; ms = $t1 }
Save-Screen (Join-Path $Out 'lop-toi-day.png')
$f1 = Frames 'Lớp tôi dạy (cuộn 8 lần)'
Swipe-Down 6000; Start-Sleep 1
$sw = [Diagnostics.Stopwatch]::StartNew(); Tap-Ui '^So sánh tiến độ các lớp$' 10 -Clickable | Out-Null
$n = Wait-Ui 'lớp · dữ liệu LMS' 90; $rows += [pscustomobject]@{ screen = 'So sánh tiến độ (số liệu hiện)'; ms = $sw.ElapsedMilliseconds }
Save-Screen (Join-Path $Out 'so-sanh.png')
$f2 = Frames 'So sánh tiến độ (cuộn 8 lần)'
Back; Start-Sleep 1
$rows | Format-Table -AutoSize | Out-String
@($f1, $f2) | Format-Table -AutoSize | Out-String
@{ timings = $rows; frames = @($f1, $f2); note = 'ms gồm độ trễ dump UI (~0,5–2 s mỗi lần thăm dò)' } | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $Out 'perf.json') -Encoding utf8
