[CmdletBinding()]
param(
    [string]$RunLabel = ('v3-' + (Get-Date -Format 'yyyyMMdd-HHmmss')),
    # Giảng viên của hành trình chính: số thứ tự trong thư mục đáp án (gv-*-courses.json, ngoài Git).
    [int]$TeacherIndex = 1,
    # Đăng nhập UI và đối chiếu số tổng cho MỌI giảng viên trong thư mục đáp án.
    [switch]$AllTeachers,
    [string]$ExpectedDir = 'D:\DLU-LMS\RealData\doi-chieu-20-11',
    [string]$Serial = 'emulator-5554'
)
$ErrorActionPreference = 'Stop'
# 21/11 — E2E bản gọn trên emulator, dữ liệu real_v3 (cụm thử 55499), backend chạy -AttendanceTestData.
# Kịch bản (ma trận mới, docs/NGHIEM_THU_21-11.md):
#   G1 GV đăng nhập → Lớp tôi dạy: số tổng trên màn = API summary (cùng bộ lọc)
#   G2 tìm một lớp đủ dữ liệu đang học → chi tiết lớp → Điểm danh: LMS chỉ đọc + tạo buổi (dữ liệu thử)
#   G3 ghi 4 trạng thái, Lưu nháp → API đọc lại đúng; Chốt với "giữ chưa ghi nhận" → API FINAL, chưa ghi nhận không thành vắng
#   G4 Cần hỗ trợ: chọn lớp → tiêu đề = tổng API của đúng lớp đó
#   G5 khởi động lại app, đăng nhập lại → buổi vẫn còn (API) ; đăng xuất
#   S1 SV trong danh sách buổi đăng nhập → Học phần (theo học kỳ), Việc cần làm, Điểm cần đạt, GPA dự kiến
#   S2 SV mở học phần → Chuyên cần: thấy buổi đã chốt với trạng thái của mình; API của SV khác bị 403
#   A* (-AllTeachers) mỗi GV: đăng nhập UI, số tổng = API, đăng xuất
# Bằng chứng: D:\DLU-LMS\RealData\e2e\<RunLabel>\ (JSON kết quả) và D:\DLU-LMS\RealData\screens\v3\<RunLabel>\ (ảnh).
# Không in mã đăng nhập/MSSV; mật khẩu thử từ $env:DLU_TEST_PASSWORD.
. (Join-Path $PSScriptRoot 'e2e\AdbUi.ps1')
$script:Serial = $Serial
$Api = 'http://127.0.0.1:8081/api/v1'
$package = 'com.example.lms_mobile_app'
if ([string]::IsNullOrEmpty($env:DLU_TEST_PASSWORD)) { throw 'DLU_TEST_PASSWORD chưa đặt.' }
$out = Join-Path 'D:\DLU-LMS\RealData\e2e' $RunLabel
$shots = Join-Path 'D:\DLU-LMS\RealData\screens\v3' $RunLabel
if (Test-Path -LiteralPath $out) { throw "Run folder exists: $out" }
New-Item -ItemType Directory -Force $out, $shots | Out-Null
$files = @(Get-ChildItem -LiteralPath $ExpectedDir -Filter 'gv-*-courses.json' | Sort-Object Name)
function LoginOf($f) { $f.Name -replace '^gv-(.+)-courses\.json$', '$1' }
$results = [ordered]@{}; $notes = [ordered]@{}
$timings = [Collections.Generic.List[object]]::new()
$state = @{}
$apkPath = ((Adb shell pm path $package) -join '') -replace '^package:', ''
$apkSha = (((Adb shell sha256sum $apkPath.Trim()) -join '') -split '\s+')[0]
$meta = [ordered]@{ run = $RunLabel; startedAt = (Get-Date).ToString('s'); serial = $Serial; apkSha256 = $apkSha
    runnerCommit = (git -C (Split-Path $PSScriptRoot) rev-parse --short HEAD); db = 'lms_mobile_group_real_v3 (55499)'; profile = 'real, attendance test data' }

function Assert([bool]$c, [string]$what) { if (-not $c) { throw "ASSERT: $what" } }
function Login-Api([string]$login) {
    Invoke-RestMethod "$Api/auth/login" -Method Post -ContentType 'application/json; charset=utf-8' -TimeoutSec 30 `
        -Body (@{ login = $login; password = $env:DLU_TEST_PASSWORD } | ConvertTo-Json -Compress)
}
function Get-Api([string]$path, $s) { Invoke-RestMethod "$Api$path" -Headers @{ Authorization = "Bearer $($s.token)" } -TimeoutSec 120 }
function Status-Api([string]$path, $s) { [int](Invoke-WebRequest "$Api$path" -Headers @{ Authorization = "Bearer $($s.token)" } -SkipHttpErrorCheck -TimeoutSec 60).StatusCode }
$script:lastShot = $null
function Shot([string]$name) {
    $p = Join-Path $shots "$name.png"
    Save-Screen $p
    $h = (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash
    if ($h -eq $script:lastShot) { throw "SCREENSHOT_STALE: $name" }
    if (-not (Test-ScreenDrawn $p 5)) { throw "SCREENSHOT_BLANK: $name" }
    $script:lastShot = $h
}
function Timed([string]$what, [scriptblock]$act, [string]$ready, [int]$timeout = 60) {
    $sw = [Diagnostics.Stopwatch]::StartNew(); & $act
    $n = Wait-Ui $ready $timeout
    if (-not $n) { throw "TIMEOUT ${timeout}s: $what" }
    $timings.Add([pscustomobject]@{ step = $what; ms = [int]$sw.Elapsed.TotalMilliseconds }); return $n
}
function Nav([int]$i) { (Get-UiNodes | Where-Object { $_.Y -gt 2150 -and $_.Clickable } | Sort-Object X)[$i] }
function Scenario([string]$id, [scriptblock]$body) {
    Write-Host "[$id]" -ForegroundColor Cyan
    try { & $body; $results[$id] = 'PASS'; Write-Host '  PASS' -ForegroundColor Green }
    catch {
        $results[$id] = 'FAIL'; $notes[$id] = $_.Exception.Message
        Write-Host "  FAIL: $($_.Exception.Message)" -ForegroundColor Red
        try { Save-Screen (Join-Path $out "$id-fail.png") } catch { }
    }
}
function Restart-App {
    Adb-Ok shell am force-stop $package | Out-Null
    Adb-Ok shell monkey -p $package -c android.intent.category.LAUNCHER 1 | Out-Null
    $n = Wait-Ui '^Đăng nhập$|Lớp tôi dạy|Tổng quan' 40
    Assert ([bool]$n) 'app started'
}
function Sign-Out {
    $acc = @(Find-Ui '^Tài khoản$|^Cá nhân$' -Clickable)
    if ($acc.Count -eq 0) { return }
    $opened = $false
    for ($t = 1; $t -le 3 -and -not $opened; $t++) {
        Tap-Node (@(Find-Ui '^Tài khoản$|^Cá nhân$' -Clickable)[0])
        $opened = [bool](Wait-Ui '^Đăng xuất$|Giao diện' 8)
    }
    Assert $opened 'trang tài khoản mở'
    if (-not (Find-Ui '^Đăng xuất$' -Clickable)) { Scroll-To '^Đăng xuất$' | Out-Null }
    Tap-Node (@(Find-Ui '^Đăng xuất$' -Clickable)[-1]); Start-Sleep -Milliseconds 800
    $c = @(Find-Ui '^Đăng xuất$' -Clickable); if ($c.Count -gt 0) { Tap-Node $c[-1] }
    Assert ([bool](Wait-Ui '^Đăng nhập$' 30 -Clickable)) 'back at sign-in after sign-out'
}
function Sign-In([string]$login, [string]$ready, [string]$what) {
    if (-not (Find-Ui '^Đăng nhập$' -Clickable)) { Sign-Out }
    $ed = @(Get-UiNodes | Where-Object Editable)
    Assert ($ed.Count -ge 2) 'two input fields on sign-in'
    $typed = $false
    for ($t = 1; $t -le 3 -and -not $typed; $t++) {
        Tap-Node $ed[0]; Start-Sleep -Milliseconds 500; Clear-Field; Send-Text $login; Start-Sleep -Milliseconds 400
        $ed = @(Get-UiNodes | Where-Object Editable)
        $typed = ($ed[0].Label -replace '^.*\| ', '').Trim() -eq $login
    }
    Assert $typed 'login field holds the account'
    Tap-Node $ed[1]; Start-Sleep -Milliseconds 300; Clear-Field; Send-Text $env:DLU_TEST_PASSWORD
    Hide-Keyboard; Start-Sleep -Milliseconds 600
    Timed $what { Tap-Ui '^Đăng nhập$' 10 -Clickable | Out-Null } "$ready|^Bỏ qua$" 60 | Out-Null
    if (Find-Ui '^Bỏ qua$' -Clickable) { Tap-Ui '^Bỏ qua$' 5 -Clickable | Out-Null; Assert ([bool](Wait-Ui $ready 40)) "$what (after intro)" }
}
function TotalsText($s) { '{0} lớp · {1} sinh viên · {2} lượt ghi danh' -f $s.totals.classes, $s.totals.uniqueStudents, $s.totals.enrolments }

Write-Host "E2E $RunLabel on $Serial, APK $($apkSha.Substring(0,8))"
$tf = $files[$TeacherIndex - 1]
$tLogin = LoginOf $tf

Scenario 'G1-lop-toi-day' {
    Restart-App
    Sign-In $tLogin 'lượt ghi danh' 'GV đăng nhập → Lớp tôi dạy'
    $state.gv = Login-Api $tLogin
    $sum = Get-Api "/dev/teachers/$($state.gv.userId)/classes/summary?groupBy=term" $state.gv
    Assert ([bool](Find-Ui ([regex]::Escape((TotalsText $sum))))) 'số tổng trên màn = API summary'
    $want = @((Get-Content -Raw $tf.FullName | ConvertFrom-Json).course_ids).Count
    Assert ($sum.totals.classes -eq $want) "API classes = CSV gốc ($want)"
    Shot 'G1-lop-toi-day'
}

Scenario 'G2-tao-buoi' {
    # Lớp đủ dữ liệu, đang học, 5–200 SV, có SV đăng nhập được (MSSV 7 số).
    $page = Get-Api "/dev/teachers/$($state.gv.userId)/classes?groupBy=term&limit=100" $state.gv
    $cls = @($page.items | Where-Object { $_.dataScope -eq 'DAY_DU' -and $_.studentCount -ge 5 -and $_.studentCount -le 200 } |
        Sort-Object @{ e = { $_.inProgress }; Descending = $true }, studentCount)[0]
    Assert ([bool]$cls) 'có lớp đủ dữ liệu để điểm danh'
    $state.cls = $cls
    $search = @(Get-UiNodes | Where-Object Editable)[0]
    Tap-Node $search; Start-Sleep -Milliseconds 400; Send-Text "$($cls.courseId)"; Hide-Keyboard
    $row = Wait-Ui ("^" + [regex]::Escape(($cls.courseName -split '\s+')[0])) 20 -Clickable
    Assert ([bool]$row) 'lớp tìm được theo mã'
    Timed 'mở chi tiết lớp' { Tap-Node $row } '^Điểm danh' 30 | Out-Null
    Shot 'G2-chi-tiet-lop'
    Timed 'mở Điểm danh lớp' { Tap-Ui '^Điểm danh' 10 -Clickable | Out-Null } 'Trên LMS \(chỉ đọc\)' 30 | Out-Null
    $before = @((Get-Api "/dev/teachers/$($state.gv.userId)/classes/$($cls.courseId)/attendance" $state.gv).app.sessions).Count
    Shot 'G2-diem-danh-lop'
    Tap-Ui 'Tạo buổi điểm danh' 10 -Clickable | Out-Null
    Tap-Ui '^Tạo$' 10 -Clickable | Out-Null
    Assert ([bool](Wait-Ui 'Chưa ghi nhận \d+ / \d+' 30)) 'màn ghi nhận mở, mặc định Chưa ghi nhận'
    $att = Get-Api "/dev/teachers/$($state.gv.userId)/classes/$($cls.courseId)/attendance" $state.gv
    Assert (@($att.app.sessions).Count -eq $before + 1) 'đúng MỘT buổi mới'
    $state.session = @($att.app.sessions)[0]
    Assert ($state.session.isTest -eq $true) 'buổi có nhãn dữ liệu thử trong mô hình dữ liệu'
    $d = Get-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/$($state.session.sessionId)?limit=5" $state.gv
    Assert ($d.counts.unmarked -eq $d.counts.total -and $d.counts.total -eq $cls.studentCount) 'mặc định mọi SV Chưa ghi nhận, đủ sĩ số'
    Shot 'G2-buoi-moi'
}

Scenario 'G3-ghi-luu-chot' {
    $labels = @('Có mặt', 'Đi trễ', 'Vắng có phép', 'Vắng')
    $nodes = Get-UiNodes
    $rows = @($nodes | Where-Object { $_.Label -match '^\d{7} · ' } | Sort-Object Y)
    Assert ($rows.Count -ge 4) 'ít nhất 4 dòng sinh viên trên màn'
    for ($i = 0; $i -lt 4; $i++) {
        $nodes = Get-UiNodes
        $rows = @($nodes | Where-Object { $_.Label -match '^\d{7} · ' } | Sort-Object Y)
        $y1 = $rows[$i].Y; $y2 = if ($i + 1 -lt $rows.Count) { $rows[$i + 1].Y } else { 9999 }
        $chip = @($nodes | Where-Object { $_.Label -eq $labels[$i] -and $_.Y -gt $y1 -and $_.Y -lt $y2 })[0]
        Assert ([bool]$chip) "chip $($labels[$i]) của dòng $($i+1)"
        Tap-Node $chip; Start-Sleep -Milliseconds 500
    }
    Assert ([bool](Wait-Ui 'Chưa lưu: 4 thay đổi' 10)) 'thanh dưới báo 4 thay đổi chưa lưu'
    Shot 'G3-chua-luu'
    Timed 'Lưu nháp' { Tap-Ui '^Lưu nháp$' 10 -Clickable | Out-Null } '^Đã lưu$' 30 | Out-Null
    $d = Get-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/$($state.session.sessionId)?limit=5" $state.gv
    Assert ($d.counts.present -eq 1 -and $d.counts.late -eq 1 -and $d.counts.excused -eq 1 -and $d.counts.absent -eq 1) 'API: 1/1/1/1 sau khi lưu'
    Assert ($d.session.status -eq 'DRAFT') 'vẫn là nháp'
    Tap-Ui '^Chốt$' 10 -Clickable | Out-Null
    Assert ([bool](Wait-Ui 'Còn \d+ sinh viên chưa ghi nhận' 15)) 'hỏi rõ số còn chưa ghi nhận'
    Shot 'G3-hoi-chot'
    Tap-Ui 'Chốt, giữ chưa ghi nhận' 10 -Clickable | Out-Null
    Assert ([bool](Wait-Ui '^Đã chốt' 20)) 'trạng thái Đã chốt'
    $d = Get-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/$($state.session.sessionId)?limit=5&status=UNMARKED" $state.gv
    Assert ($d.session.status -eq 'FINAL') 'API FINAL'
    Assert ($d.counts.absent -eq 1 -and $d.counts.unmarked -eq $d.counts.total - 4) 'chưa ghi nhận không thành vắng'
    $state.marked = @((Get-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/$($state.session.sessionId)?limit=100" $state.gv).items | Where-Object { $_.status })
    Shot 'G3-da-chot'
    Back; Start-Sleep 1; Back; Start-Sleep 1; Back; Start-Sleep 1; Hide-Keyboard; Start-Sleep 1
}

Scenario 'G4-can-ho-tro-theo-lop' {
    Hide-Keyboard; Start-Sleep 1; Timed 'mở Cần hỗ trợ' { Tap-Node (Nav 1) } 'cần hỗ trợ' 60 | Out-Null
    # Phạm vi chung: lớp vừa mở ở "Lớp tôi dạy" được chọn sẵn nếu lớp đó có trong danh sách học phần của tab.
    $all = Get-Api "/dev/teachers/$($state.gv.userId)/support?limit=30" $state.gv
    $inList = @($all.courses | Where-Object { $_.courseId -eq $state.cls.courseId }).Count -gt 0
    if ($inList) {
        $one = Get-Api "/dev/teachers/$($state.gv.userId)/support?courseId=$($state.cls.courseId)&limit=30" $state.gv
        if ($one.totals.students -gt 0) {
            Assert ([bool](Wait-Ui "^$($one.totals.students) sinh viên cần hỗ trợ ở" 30)) 'phạm vi chung: tiêu đề = tổng API của đúng lớp đã mở'
            Assert ([bool](Find-Ui 'mức của riêng học phần này')) 'ghi rõ mức của lớp'
            Assert ([bool](Find-Ui "Mức Đỏ $($one.totals.red) · mức Vàng $($one.totals.yellow)")) 'Đỏ/Vàng = API của lớp'
        } else {
            Assert ([bool](Wait-Ui 'Không có sinh viên cần hỗ trợ ở học phần này' 30)) 'phạm vi chung: lớp không có SV cần hỗ trợ, nói rõ'
        }
        Shot 'G4-can-ho-tro-lop'
        $w = [regex]::Escape(($state.cls.courseName -split '\s+')[0]); $dd = @(Get-UiNodes | Where-Object { $_.Clickable -and ($_.Label -match 'Học phần' -or $_.Label -match $w) -and $_.Y -gt 600 -and $_.Y -lt 1300 } | Sort-Object Y)[0]
        Assert ([bool]$dd) 'ô chọn học phần'
        Tap-Node $dd
        $all1 = Wait-Ui '^Tất cả học phần$' 10
        Assert ([bool]$all1) 'menu học phần mở'
        Tap-Node (@(Find-Ui '^Tất cả học phần$')[-1]); Start-Sleep 3
    }
    if ($all.totals.students -gt 0) {
        Assert ([bool](Wait-Ui "^$($all.totals.students) sinh viên cần hỗ trợ ở $($all.totals.courses) học phần" 30)) 'tiêu đề = tổng API (tất cả)'
        Assert ([bool](Find-Ui 'mức tổng hợp xuyên học phần')) 'ghi rõ mức tổng hợp'
    } else { Assert ([bool](Find-Ui 'Không có sinh viên cần hỗ trợ')) 'trạng thái trống đúng' }
    Shot 'G4-can-ho-tro'
}

Scenario 'G5-mo-lai-app' {
    Restart-App
    if (Find-Ui '^Đăng nhập$' -Clickable) { Sign-In $tLogin 'lượt ghi danh' 'GV đăng nhập lại' }
    $d = Get-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/$($state.session.sessionId)?limit=5" $state.gv
    Assert ($d.session.status -eq 'FINAL' -and $d.counts.excused -eq 1) 'buổi còn nguyên sau khi mở lại app'
    Sign-Out
}

Scenario 'S1-sinh-vien-luong-chinh' {
    $sv = @($state.marked | Where-Object { $_.student_code -match '^\d{7}$' })[0]
    Assert ([bool]$sv) 'có SV đã ghi nhận đăng nhập được'
    $state.svCode = $sv.student_code; $state.svStatus = $sv.status
    Sign-In $sv.student_code 'Tổng quan' 'SV đăng nhập'
    $state.sv = Login-Api $sv.student_code
    Timed 'Học phần' { Tap-Node (Nav 1) } 'học phần$' 40 | Out-Null
    Shot 'S1-hoc-phan'
    Timed 'Việc cần làm' { Tap-Node (Nav 2) } 'Tất cả|Quá hạn|Không có' 40 | Out-Null
    Shot 'S1-viec-can-lam'
    Timed 'Điểm cần đạt' { Tap-Node (Nav 3) } 'Điểm cần đạt' 40 | Out-Null
    Timed 'GPA dự kiến' { Tap-Node (Nav 4) } 'GPA dự kiến' 40 | Out-Null
    Shot 'S1-gpa'
}

Scenario 'S2-sinh-vien-diem-danh' {
    $mine = Get-Api "/dev/students/$($state.sv.userId)/attendance" $state.sv
    $c = @($mine.courses | Where-Object { $_.courseId -eq $state.cls.courseId })[0]
    Assert ([bool]$c) 'API SV có lớp của buổi'
    Assert (@($c.sessions | Where-Object { $_.sessionId -eq $state.session.sessionId -and $_.status -eq $state.svStatus }).Count -eq 1) 'API SV: buổi đã chốt, đúng trạng thái của mình'
    $other = Status-Api "/dev/students/$($state.sv.userId + 1)/attendance" $state.sv
    Assert ($other -eq 403) 'SV đọc điểm danh người khác → 403'
    $tg = Status-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/$($state.session.sessionId)" $state.sv
    Assert ($tg -eq 403) 'SV gọi API GV → 403'
    Tap-Node (Nav 1); Start-Sleep 2
    $word = ($state.cls.courseName -split '\s+')[0]
    $n = Scroll-To ("^" + [regex]::Escape($word))
    Tap-Node (@(Find-Ui ("^" + [regex]::Escape($word)) -Clickable)[0]); Start-Sleep 3
    Tap-Ui '^Chuyên cần|^Điểm chuyên cần' 15 | Out-Null
    $label = @{ PRESENT = 'Có mặt'; LATE = 'Đi trễ'; EXCUSED = 'Vắng có phép'; ABSENT = 'Vắng' }[$state.svStatus]
    Assert ([bool](Wait-Ui 'Trên ứng dụng' 30)) 'phần điểm danh trên ứng dụng'
    Assert ([bool](Wait-Ui "(^|\s|\| )$label$" 10)) 'buổi hiện đúng trạng thái của mình'
    Shot 'S2-chuyen-can'
    Back; Start-Sleep 1
    Sign-Out
}

if ($AllTeachers) {
    $k = 0
    foreach ($f in $files) {
        $k++
        Scenario "A$k-GV-$k" {
            $l = LoginOf $f
            Sign-In $l 'lượt ghi danh' "GV-$k đăng nhập"
            $s = Login-Api $l
            $sum = Get-Api "/dev/teachers/$($s.userId)/classes/summary?groupBy=term" $s
            $want = @((Get-Content -Raw $f.FullName | ConvertFrom-Json).course_ids).Count
            Assert ([bool](Find-Ui ([regex]::Escape((TotalsText $sum))))) 'số tổng trên màn = API'
            Assert ($sum.totals.classes -eq $want) 'API = CSV gốc'
            Shot "A$k-GV"
            Sign-Out
        }
    }
}

$meta.finishedAt = (Get-Date).ToString('s')
$meta.results = $results; $meta.notes = $notes; $meta.timings = $timings; $meta.screens = $shots
$meta | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $out 'result.json') -Encoding utf8
$pass = @($results.Values | Where-Object { $_ -eq 'PASS' }).Count
Write-Host ("E2E {0}: {1}/{2} PASS · APK {3} · runner {4}" -f $RunLabel, $pass, $results.Count, $apkSha.Substring(0, 8), $meta.runnerCommit)
$timings | Format-Table -AutoSize | Out-String
