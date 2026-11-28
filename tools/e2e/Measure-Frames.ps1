<#
  25/11 — Đo khung hình trên BẢN PROFILE (lib/core/frame_stats.dart in "DLU_FRAMES ..." ra logcat; bản debug/release không in).
  Thao tác bằng ADB, đọc số của engine Flutter (FrameTiming: thời gian build UI và raster của từng khung), không dùng thời gian dump UI.
  Khởi động: `am start -W` (TotalTime = tới khung đầu của Activity) + thời điểm thấy màn đăng nhập qua UI dump (ghi riêng, chỉ tham khảo).
  Dùng: pwsh tools\e2e\Measure-Frames.ps1 -Out D:\DLU-LMS\RealData\perf\25-11 [-Teacher GV4] [-Student 2212472]
#>
param([string]$Out = 'D:\DLU-LMS\RealData\perf\25-11', [string]$Serial = 'emulator-5554', [string]$Teacher = (Get-Content (Join-Path $PSScriptRoot '..\..\.local\demo-teachers.txt'))[3], [string]$Student = '2212472', [int]$Runs = 3)
$ErrorActionPreference = 'Stop'
$script:Serial = $Serial
. (Join-Path $PSScriptRoot 'AdbUi.ps1')
. (Join-Path $PSScriptRoot 'Session.ps1')
New-Item -ItemType Directory -Force $Out | Out-Null
$rows = [Collections.Generic.List[object]]::new()
$skipped = [Collections.Generic.List[string]]::new()
function Try-Step([string]$what, [scriptblock]$b) { try { & $b } catch { $skipped.Add("${what}: $($_.Exception.Message)"); Write-Host "SKIP ${what}: $($_.Exception.Message)" } }
function Frames([string]$what) {
    Start-Sleep 4   # để bộ thu đóng cửa sổ 3 s
    $lines = @((Adb logcat -d -s flutter:I) | Select-String 'DLU_FRAMES' | ForEach-Object { $_.Line -replace '^.*DLU_FRAMES ', '' })
    Adb logcat -c | Out-Null
    foreach ($l in $lines) {
        $o = [ordered]@{ step = $what }
        foreach ($kv in ($l -split ' ')) { $p = $kv -split '='; if ($p.Count -eq 2) { $o[$p[0]] = [double]$p[1] } }
        $rows.Add([pscustomobject]$o)
    }
}
$load = (Adb shell cat /proc/loadavg) -join ''
$mem = [int]((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1024)
# Khởi động nguội ($Runs lần).
$starts = @()
for ($i = 1; $i -le $Runs; $i++) {
    Adb-Ok shell am force-stop $script:package | Out-Null; Start-Sleep 2
    $w = (Adb shell am start -W -n "$($script:package)/.MainActivity") -join "`n"
    $tt = [regex]::Match($w, 'TotalTime: (\d+)').Groups[1].Value
    $starts += [int]$tt
    Wait-Ui '^Đăng nhập$|Lớp tôi dạy|Tổng quan' 60 | Out-Null
}
Adb logcat -c | Out-Null
Try-Step 'GV' { Quick-SignIn $Teacher 'lượt ghi danh'; Frames 'GV đăng nhập → Lớp tôi dạy' }
Try-Step 'cuộn Lớp tôi dạy' { for ($k = 0; $k -lt 4; $k++) { Swipe-Up 1200; Start-Sleep -Milliseconds 300 }; Frames 'cuộn Lớp tôi dạy (4 lần vuốt)'; Swipe-Down 3000 }
Try-Step 'So sánh' { Tap-Ui '^So sánh tiến độ các lớp$' 10 -Clickable | Out-Null; Wait-Ui 'lớp · dữ liệu LMS' 60 | Out-Null; Frames 'mở So sánh tiến độ'
    for ($k = 0; $k -lt 4; $k++) { Swipe-Up 1200; Start-Sleep -Milliseconds 300 }; Frames 'cuộn So sánh (4 lần vuốt)'; Back; Start-Sleep 1 }
Try-Step 'lớp nhiều SV' {
    $api = 'http://127.0.0.1:8081/api/v1'
    $s = Invoke-RestMethod "$api/auth/login" -Method Post -ContentType 'application/json' -Body (@{ login = $Teacher; password = $env:DLU_TEST_PASSWORD } | ConvertTo-Json)
    $items = @(); $off = 0
    do { $p = Invoke-RestMethod "$api/dev/teachers/$($s.userId)/classes?groupBy=term&offset=$off&limit=100" -Headers @{ Authorization = "Bearer $($s.token)" }
         $items += @($p.items); $off += 100 } while ($off -lt $p.total)
    $big = @($items | Where-Object { $_.dataScope -eq 'DAY_DU' } | Sort-Object studentCount -Descending)[0]
    $e = Wait-Ui 'Tìm lớp' 10; if (-not $e) { $e = @(Get-UiNodes | Where-Object Editable)[0] }
    Tap-Node $e; Start-Sleep -Milliseconds 400; Clear-Field; Send-Text "$($big.courseId)"; Hide-Keyboard
    Tap-Node (Wait-Ui ("^" + [regex]::Escape(($big.courseName -split '\s+')[0])) 20 -Clickable); Wait-Ui '^Điểm danh' 60 | Out-Null
    Frames "mở lớp nhiều SV ($($big.studentCount) SV)"
    for ($k = 0; $k -lt 4; $k++) { Swipe-Up 1200; Start-Sleep -Milliseconds 300 }; Frames 'cuộn chi tiết lớp (4 lần vuốt)'; Back; Start-Sleep 1 }
Try-Step 'SV' { Quick-SignIn $Student 'Tổng quan'; Frames 'SV đăng nhập → Tổng quan' }
Try-Step 'Việc cần làm' { Tap-Node (@(Get-UiNodes | Where-Object { $_.Y -gt 2150 -and $_.Clickable -and $_.Label -match 'Thẻ 3 trong 5' })[0]); Start-Sleep 3; Frames 'mở Việc cần làm'
    for ($k = 0; $k -lt 4; $k++) { Swipe-Up 1200; Start-Sleep -Milliseconds 300 }; Frames 'cuộn Việc cần làm (4 lần vuốt)' }
$res = [ordered]@{ takenAt = (Get-Date).ToString('s'); serial = $Serial; build = 'profile'; emulatorLoadavg = $load; hostFreeMB = $mem
    coldStartTotalTimeMs = $starts; frames = $rows; skipped = $skipped }
$res | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $Out 'frames.json') -Encoding utf8
"cold start TotalTime (ms): $($starts -join ', ')"
$rows | Format-Table -AutoSize | Out-String -Width 250
