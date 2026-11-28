<#
  25/11 — Mục D: tình huống lỗi trên GIAO DIỆN THẬT (emulator) bằng proxy gây lỗi có kiểm soát (tools\e2e\FaultProxy.ps1).
  Không sửa APK/backend; proxy chỉ chặn đường dẫn được chỉ định (trả 500, máy chủ không nhận yêu cầu).
  D1 Mục tiêu: tải học phần lỗi → nội dung đang nhập được giữ → Thử lại khôi phục → tạo lỗi không báo thành công → tạo thật.
  D2 GPA dự kiến: chọn điểm giả định → tải lại lỗi → giữ dữ liệu + lựa chọn, có banner → Thử lại khôi phục.
  D3 Nhắc nhở: một nguồn lỗi → báo đúng nguồn, nhắc cũ giữ nguyên (dumpsys alarm) → đổi tài khoản: nhắc của tài khoản trước bị hủy.
  D4 Kế hoạch: đánh dấu đã học khi máy chủ lỗi → không giữ dấu "đã học", API không đổi.
  Dữ liệu thử: mục tiêu tạo ra được xóa ở cuối; mục kế hoạch không bị đổi (lỗi chặn trước máy chủ).
#>
param(
    [string]$RunLabel = ('faults-' + (Get-Date -Format 'yyyyMMdd-HHmmss')),
    [string]$Serial = 'emulator-5554',
    [string]$SvA = '2212472',
    [string]$SvB = '',
    [string]$Api = 'http://127.0.0.1:8081/api/v1',
    [int]$ProxyPort = 8091,
    # Chỉ chạy các bước này (chạy lại một bước); để trống = tất cả.
    [string[]]$Only = @()
)
$ErrorActionPreference = 'Stop'
$script:Serial = $Serial
. (Join-Path $PSScriptRoot 'AdbUi.ps1')
. (Join-Path $PSScriptRoot 'Session.ps1')
$out = "D:\DLU-LMS\RealData\e2e\$RunLabel"; New-Item -ItemType Directory -Force $out | Out-Null
$rules = 'D:\DLU-LMS\Temp\fault-rules.json'
$results = [ordered]@{}; $notes = [ordered]@{}
function Assert([bool]$c, [string]$what) { if (-not $c) { throw "ASSERT: $what" } }
function Login-Api([string]$login) {
    Invoke-RestMethod "$Api/auth/login" -Method Post -ContentType 'application/json; charset=utf-8' -TimeoutSec 30 `
        -Body (@{ login = $login; password = $env:DLU_TEST_PASSWORD } | ConvertTo-Json -Compress)
}
function Get-Api([string]$path, $s) { Invoke-RestMethod "$Api$path" -Headers @{ Authorization = "Bearer $($s.token)" } -TimeoutSec 120 }
function Fault([object[]]$r) { if ($r) { ConvertTo-Json -InputObject @($r) -Depth 3 | Set-Content -LiteralPath $rules -Encoding utf8 } else { Set-Content -LiteralPath $rules '' } }
function Shot([string]$n) { Save-Screen (Join-Path $out "$n.png") }
# Chỉ đếm nhắc ĐANG CHỜ của app: phần "N pending alarms:" của dumpsys, dừng trước "App Alarm history"/"Removal history"
# (phần lịch sử còn liệt kê nhắc đã hủy với Reason=alarm_cancelled — không được tính).
function Alarms {
    $l = @(Adb shell dumpsys alarm); $in = $false; $n = 0
    foreach ($x in $l) {
        if ($x -match '^\s*\d+ pending alarms:') { $in = $true; continue }
        if ($in -and $x -match '^\s*(App Alarm history|Allow while idle|Removal history)') { break }
        if ($in -and $x -match 'tag=\*walarm\*:com\.example\.lms_mobile_app/') { $n++ }
    }
    $n
}
# Về màn chính của SV (có thanh điều hướng dưới) trước mỗi bước, để một bước lỗi không kéo theo bước sau.
function Go-Home {
    for ($k = 0; $k -lt 5; $k++) {
        if (@(Get-UiNodes | Where-Object { $_.Y -gt 2150 -and $_.Clickable -and $_.Label -match 'Thẻ \d+ trong \d+' }).Count -ge 4) { return }
        Back; Start-Sleep 1
    }
    Ensure-App
}
function Open-Tool([string]$pattern) {
    # Cá nhân → Công cụ học tập → công cụ cần mở.
    Tap-Node (@(Find-Ui '^Cá nhân$' -Clickable)[0]); Start-Sleep 2
    Tap-Ui '^Công cụ học tập' 10 -Clickable | Out-Null; Start-Sleep 2
    $t = Scroll-To $pattern 6
    Assert ([bool]$t) "có công cụ $pattern"
    Tap-Node (@(Find-Ui $pattern -Clickable)[0])
}
function Step([string]$id, [scriptblock]$body) {
    if ($Only -and $id -notin $Only) { return }
    Write-Host "[$id]" -ForegroundColor Cyan
    try { & $body; $results[$id] = 'PASS'; Write-Host '  PASS' -ForegroundColor Green }
    catch { $results[$id] = 'FAIL'; $notes[$id] = $_.Exception.Message; Write-Host "  FAIL: $($_.Exception.Message)" -ForegroundColor Red; try { Shot "$id-fail" } catch { } }
    finally { Fault @() }
}

# Proxy + adb reverse qua proxy.
Fault @()
$proxy = Start-Process pwsh -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot 'FaultProxy.ps1'), '-Port', $ProxyPort) -WindowStyle Minimized -PassThru
Start-Sleep 3
Adb reverse tcp:8081 "tcp:$ProxyPort" | Out-Null
try {
    Ensure-App
    Quick-SignIn $SvA 'Tổng quan'
    $sa = Login-Api $SvA
    if (-not $SvB) {
        # Sinh viên thứ hai (khác A) có MSSV, lấy từ danh sách lớp đủ dữ liệu của GV GV1 — chỉ dùng để đăng nhập thử.
        $g = Login-Api ((Get-Content (Join-Path $PSScriptRoot '..\..\.local\demo-teachers.txt'))[0])
        $cls = @((Get-Api "/dev/teachers/$($g.userId)/classes?groupBy=term&limit=100" $g).items | Where-Object { $_.dataScope -eq 'DAY_DU' })[0]
        $st = Get-Api "/dev/teachers/$($g.userId)/classes/$($cls.courseId)/students?limit=50" $g
        $SvB = @(@($st.items) + @($st.students) | Where-Object { $_.student_code -match '^\d{7}$' -and $_.student_code -ne $SvA } | ForEach-Object { $_.student_code })[0]
    }

    Step 'D1-muc-tieu' {
        Go-Home
        Fault @(@{ method = 'GET'; path = '/courses$'; status = 500 })
        Open-Tool '^Mục tiêu'
        Assert ([bool](Wait-Ui '^Mục tiêu học tập$' 20)) 'mở Mục tiêu'
        $before = @((Get-Api "/dev/students/$($sa.userId)/goals" $sa) | ForEach-Object { $_ }).Count
        Tap-Ui '^Thêm mục tiêu$' 20 -Clickable | Out-Null
        Assert ([bool](Wait-Ui 'Chưa tải được danh sách học phần' 20)) 'học phần lỗi: báo rõ, vẫn tạo được mục tiêu chung'
        # Không gửi ESC (Hide-Keyboard): trong Flutter ESC đóng luôn hộp thoại.
        $f = @(Get-UiNodes | Where-Object Editable)[-1]; Tap-Node $f; Clear-Field; Send-Text '8'; Start-Sleep 1
        Shot 'D1-hoc-phan-loi'
        Fault @()
        Tap-Ui '^Thử lại$' 10 -Clickable | Out-Null
        Assert ([bool](Wait-Ui 'Tất cả học phần' 20)) 'Thử lại: danh sách học phần tải được'
        Assert (-not (Find-Ui 'Chưa tải được danh sách học phần')) 'Thử lại: hết báo lỗi'
        Assert (@(Get-UiNodes | Where-Object { $_.Editable -and $_.Label -match '(^|\| )8$' }).Count -eq 1) 'giá trị đang nhập (8) được giữ sau Thử lại'
        Fault @(@{ method = 'POST'; path = '/goals$'; status = 500 })
        Tap-Ui '^Tạo mới$' 10 -Clickable | Out-Null
        Assert ([bool](Wait-Ui 'Chưa tạo được mục tiêu' 20)) 'máy chủ lỗi: báo chưa tạo'
        Assert (-not (Find-Ui 'Tạo mục tiêu thành công')) 'không báo thành công'
        Assert (@((Get-Api "/dev/students/$($sa.userId)/goals" $sa) | ForEach-Object { $_ }).Count -eq $before) 'API: không có mục tiêu mới'
        Assert (@(Get-UiNodes | Where-Object { $_.Editable -and $_.Label -match '(^|\| )8$' }).Count -eq 1) 'sau lỗi lưu: hộp thoại còn, giá trị giữ'
        Shot 'D1-tao-loi'
        Fault @()
        Tap-Ui '^Tạo mới$' 10 -Clickable | Out-Null
        Assert ([bool](Wait-Ui 'Tạo mục tiêu thành công' 20)) 'có mạng lại: tạo thành công'
        $after = @((Get-Api "/dev/students/$($sa.userId)/goals" $sa) | ForEach-Object { $_ })
        Assert ($after.Count -eq $before + 1) 'API: đúng một mục tiêu mới'
        $new = @($after | Sort-Object { [long]$_.id } -Descending)[0]
        # Dọn: API chỉ có "hủy" → xóa đúng bản ghi do lượt này tạo (theo id) trên cụm thử.
        & 'D:\DLU-LMS\Toolchains\pgsql-18-verified\bin\psql.exe' -h 127.0.0.1 -p 55499 -U postgres -d $(if ($env:DLU_E2E_DBNAME) { $env:DLU_E2E_DBNAME } else { 'lms_mobile_group_real_v3' }) -q -At `
            -c "DELETE FROM app.learning_goals WHERE id = $([long]$new.id) AND user_id = $([long]$sa.userId)" | Out-Null
        Assert (@((Get-Api "/dev/students/$($sa.userId)/goals" $sa) | ForEach-Object { $_ }).Count -eq $before) 'dọn: xóa mục tiêu thử'
        Back; Start-Sleep 1; Back; Start-Sleep 1
    }

    Step 'D2-gpa-tai-lai-loi' {
        Go-Home
        Tap-Node (@(Get-UiNodes | Where-Object { $_.Y -gt 2150 -and $_.Clickable -and $_.Label -match 'Thẻ 5 trong 5' })[0]); Start-Sleep 3
        $sec = Scroll-To '^GPA dự kiến' 12
        Assert ([bool]$sec) 'mục GPA dự kiến'
        $chip = $null
        for ($k = 0; $k -lt 8 -and -not $chip; $k++) {
            $chip = @(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -eq 'B' -and -not ($_.Checked -or $_.Selected) -and $_.Y -gt 400 -and $_.Y -lt 2000 })[0]
            if (-not $chip) { Swipe-Up 600; Start-Sleep 1 }
        }
        Assert ([bool]$chip) 'có học phần để chọn điểm giả định'
        Tap-Node $chip; Start-Sleep 1
        # Chọn điểm làm thẻ tóm tắt phía trên đổi chiều cao → chip dịch chỗ: tìm theo trạng thái, không theo vị trí.
        $sel = @(Get-UiNodes | Where-Object { $_.Label -eq 'B' -and ($_.Checked -or $_.Selected) })[0]
        Assert ([bool]$sel) 'đã chọn B'
        Fault @(@{ method = 'GET'; path = '/portal/gpa-simulation$'; status = 500 })
        Swipe-Down 3000; Start-Sleep 1; Swipe-Down 1200; Start-Sleep 4
        Assert ([bool](Wait-Ui 'Chưa cập nhật được' 20)) 'tải lại lỗi: banner giữ dữ liệu cũ'
        $sec = Scroll-To '^GPA dự kiến' 12
        $kept = $null
        for ($k = 0; $k -lt 8 -and -not $kept; $k++) {
            $kept = @(Get-UiNodes | Where-Object { $_.Label -eq 'B' -and ($_.Checked -or $_.Selected) })[0]
            if (-not $kept) { Swipe-Up 600; Start-Sleep 1 }
        }
        Assert ([bool]$kept) 'lựa chọn B được giữ sau tải lại lỗi'
        Shot 'D2-gpa-loi'
        Fault @()
        Swipe-Down 3000; Start-Sleep 1
        Tap-Ui '^Thử lại$' 15 -Clickable | Out-Null; Start-Sleep 4
        Assert (-not (Find-Ui 'Chưa cập nhật được')) 'Thử lại: hết banner'
        $kept = $null
        for ($k = 0; $k -lt 10 -and -not $kept; $k++) {
            $kept = @(Get-UiNodes | Where-Object { $_.Label -eq 'B' -and ($_.Checked -or $_.Selected) })[0]
            if (-not $kept) { Swipe-Up 600; Start-Sleep 1 }
        }
        Assert ([bool]$kept) 'sau Thử lại: lựa chọn B vẫn còn'
        Tap-Node $kept; Start-Sleep 1   # bỏ chọn, trả về như cũ
        Shot 'D2-gpa-thu-lai'
    }

    Step 'D3-nhac-mot-nguon-loi' {
        Go-Home
        Tap-Node (@(Find-Ui '^Cá nhân$' -Clickable)[0]); Start-Sleep 2
        if (-not (Find-Ui '^Nhắc nhở' -Clickable)) { Scroll-To '^Nhắc nhở' | Out-Null }
        Tap-Node (@(Find-Ui '^Nhắc nhở' -Clickable)[0])
        Assert ([bool](Wait-Ui 'Nhắc hạn nộp bài tập' 20)) 'mở Nhắc nhở'
        Start-Sleep 4
        $n0 = Alarms
        Fault @(@{ method = 'GET'; path = '/study-plan$'; status = 500 })
        Back; Start-Sleep 1
        Tap-Node (@(Find-Ui '^Nhắc nhở' -Clickable)[0])
        Assert ([bool](Wait-Ui 'Chưa (cập nhật|tải) được kế hoạch học' 30)) 'một nguồn lỗi: báo đúng nguồn (kế hoạch học)'
        Assert (-not (Find-Ui 'Chưa (cập nhật|tải) được hạn nộp bài')) 'nguồn còn lại không bị báo lỗi'
        Start-Sleep 3
        $n1 = Alarms
        Assert ($n1 -ge $n0 -or $n0 -eq 0) "nhắc cũ không bị xóa khi một nguồn lỗi ($n0 → $n1)"
        $notes['D3-nhac-mot-nguon-loi'] = "dòng alarm của app: trước $n0, khi lỗi $n1"
        Shot 'D3-nhac-loi-mot-nguon'
        Fault @()
        Back; Start-Sleep 1
    }

    # 28/11 (P3.3): như D3 nhưng CÓ nhắc cũ thật. Tạo trước một mục kế hoạch NGÀY MAI (dữ liệu thử, ghi chú định danh,
    # xóa ở cuối) → app đặt nhắc "Hôm nay học gì?"; nguồn kế hoạch học lỗi → nhắc đó phải còn (đếm dumpsys alarm).
    Step 'D3b-nhac-cu-giu-nguyen' {
        $tomorrow = (Get-Date).AddDays(1).ToString('yyyy-MM-dd')
        Invoke-RestMethod "$Api/dev/students/$($sa.userId)/study-plan/items" -Method Post -ContentType 'application/json; charset=utf-8' `
            -Headers @{ Authorization = "Bearer $($sa.token)" } -Body (@{ date = $tomorrow; minutes = 20; title = "E2E $RunLabel nhac"; note = "E2E $RunLabel nhac" } | ConvertTo-Json -Compress) | Out-Null
        try {
            Go-Home
            Tap-Node (@(Find-Ui '^Cá nhân$' -Clickable)[0]); Start-Sleep 2
            if (-not (Find-Ui '^Nhắc nhở' -Clickable)) { Scroll-To '^Nhắc nhở' | Out-Null }
            Tap-Node (@(Find-Ui '^Nhắc nhở' -Clickable)[0])
            Assert ([bool](Wait-Ui 'Nhắc hạn nộp bài tập' 20)) 'mở Nhắc nhở'
            Start-Sleep 5
            $n0 = Alarms
            Assert ($n0 -gt 0) "có nhắc cũ trước khi gây lỗi (đếm được $n0)"
            Fault @(@{ method = 'GET'; path = '/study-plan$'; status = 500 })
            Back; Start-Sleep 1
            Tap-Node (@(Find-Ui '^Nhắc nhở' -Clickable)[0])
            Assert ([bool](Wait-Ui 'Chưa (cập nhật|tải) được kế hoạch học' 30)) 'nguồn kế hoạch học lỗi: báo đúng nguồn'
            Start-Sleep 4
            $n1 = Alarms
            Assert ($n1 -ge $n0) "nhắc cũ không bị xóa khi nguồn kế hoạch học lỗi ($n0 → $n1)"
            $notes['D3b-nhac-cu-giu-nguyen'] = "nhắc đang chờ của app: trước khi lỗi $n0, khi nguồn kế hoạch học lỗi $n1"
            Shot 'D3b-nhac-cu-giu-nguyen'
            Fault @()
            Back; Start-Sleep 1
        } finally {
            Fault @()
            foreach ($o in @((Get-Api "/dev/students/$($sa.userId)/study-plan" $sa).days | ForEach-Object { $_.items } | Where-Object { $_.note -eq "E2E $RunLabel nhac" })) {
                Invoke-RestMethod "$Api/dev/students/$($sa.userId)/study-plan/items/$($o.id)" -Method Delete -Headers @{ Authorization = "Bearer $($sa.token)" } | Out-Null }
        }
    }

    Step 'D4-danh-dau-khi-loi' {
        # Mục thử hôm nay (việc riêng, ghi chú định danh), xóa ở cuối bước.
        $today = (Get-Date).ToString('yyyy-MM-dd')
        $mine = Invoke-RestMethod "$Api/dev/students/$($sa.userId)/study-plan/items" -Method Post -ContentType 'application/json; charset=utf-8' `
            -Headers @{ Authorization = "Bearer $($sa.token)" } -Body (@{ date = $today; minutes = 15; title = "E2E $RunLabel"; note = "E2E $RunLabel" } | ConvertTo-Json -Compress)
        $plan = Get-Api "/dev/students/$($sa.userId)/study-plan" $sa
        Go-Home
        Open-Tool '^Kế hoạch tuần'
        Assert ([bool](Wait-Ui 'Đã học \d+/\d+ phút' 30)) 'mở Kế hoạch tuần'
        $cb = @(Get-UiNodes | Where-Object { $_.Class -match 'CheckBox' -and -not $_.Checked -and $_.Label -match [regex]::Escape("E2E $RunLabel") })[0]
        if (-not $cb) { $notes['D4-danh-dau-khi-loi'] = 'hôm nay không có mục chưa đánh dấu: NOT_RUN'; throw 'NOT_RUN: không có mục để đánh dấu' }
        $items = @($plan.days | ForEach-Object { $_.items })
        $snapshot = ($items | ForEach-Object { "$($_.id)=$($_.status)" }) -join ','
        Fault @(@{ method = 'PUT'; path = '/study-plan/items/\d+/status$'; status = 500 })
        Tap-Node $cb; Start-Sleep 4
        $again = @(Get-UiNodes | Where-Object { $_.Class -match 'CheckBox' -and [math]::Abs($_.Y - $cb.Y) -lt 40 })[0]
        Assert ([bool]$again -and -not $again.Checked) 'máy chủ lỗi: dấu "đã học" không được giữ'
        $snap2 = ((Get-Api "/dev/students/$($sa.userId)/study-plan" $sa).days | ForEach-Object { $_.items } | ForEach-Object { "$($_.id)=$($_.status)" }) -join ','
        Assert ($snap2 -eq $snapshot) 'API: không mục nào đổi trạng thái'
        Shot 'D4-danh-dau-loi'
        Fault @()
        foreach ($o in @((Get-Api "/dev/students/$($sa.userId)/study-plan" $sa).days | ForEach-Object { $_.items } | Where-Object { $_.note -eq "E2E $RunLabel" })) {
            Invoke-RestMethod "$Api/dev/students/$($sa.userId)/study-plan/items/$($o.id)" -Method Delete -Headers @{ Authorization = "Bearer $($sa.token)" } | Out-Null }
        Back; Start-Sleep 1; Back; Start-Sleep 1
    }

    Step 'D5-doi-tai-khoan-nhac' {
        Go-Home
        $nA = Alarms
        Quick-SignOut
        Start-Sleep 3
        $nOut = Alarms
        Assert ($nOut -eq 0) "đăng xuất: không còn nhắc nào của tài khoản trước (còn $nOut dòng)"
        if ($SvB) {
            Quick-SignIn $SvB 'Tổng quan'
            Start-Sleep 8
            $nB = Alarms
            $notes['D5-doi-tai-khoan-nhac'] = "nhắc đang chờ: A $nA → đăng xuất $nOut → B $nB"
            Quick-SignOut; Start-Sleep 3
            Assert ((Alarms) -eq 0) 'đăng xuất B: không còn nhắc'
        } else { $notes['D5-doi-tai-khoan-nhac'] = "alarm: A $nA → đăng xuất $nOut" }
    }
} finally {
    Fault @()
    Adb reverse tcp:8081 tcp:8081 | Out-Null
    try { Stop-Process -Id $proxy.Id -Force } catch { }
    [ordered]@{ run = $RunLabel; finishedAt = (Get-Date).ToString('s'); results = $results; notes = $notes; uiDump = $script:DumpStats } |
        ConvertTo-Json -Depth 4 | Set-Content (Join-Path $out 'result.json') -Encoding utf8
    $pass = @($results.Values | Where-Object { $_ -eq 'PASS' }).Count
    Write-Host "Faults ${RunLabel}: $pass/$($results.Count) PASS"
}
