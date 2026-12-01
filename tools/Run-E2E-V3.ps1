[CmdletBinding()]
param(
    [string]$RunLabel = ('v3-' + (Get-Date -Format 'yyyyMMdd-HHmmss')),
    # Giảng viên của hành trình chính: số thứ tự trong thư mục đáp án (gv-*-courses.json, ngoài Git).
    [int]$TeacherIndex = 1,
    # Đăng nhập UI và đối chiếu số tổng cho MỌI giảng viên trong thư mục đáp án.
    [switch]$AllTeachers,
    [string]$ExpectedDir = 'D:\DLU-LMS\RealData\doi-chieu-20-11',
    [string]$Serial = 'emulator-5554',
    # Chỉ chạy các kịch bản này (chẩn đoán); lượt nghiệm thu không dùng.
    [string[]]$Only = @(),
    # 24/11: SV có việc chưa xong, dùng cho kịch bản kế hoạch cá nhân (S3). Đăng nhập bằng MSSV có trong danh sách lớp.
    [string]$SvPlan = '2212472'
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
#   G6 sửa sau chốt có lý do + lịch sử · G7 hai phiên (app + API), mất mạng, hủy buổi · G8 so sánh lớp · S3 kế hoạch cá nhân
#   A* (-AllTeachers) mỗi GV: đăng nhập UI, số tổng = API, đăng xuất
# Bằng chứng: D:\DLU-LMS\RealData\e2e\<RunLabel>\ (JSON kết quả) và D:\DLU-LMS\RealData\screens\v3\<RunLabel>\ (ảnh).
# Không in mã đăng nhập/MSSV; mật khẩu thử từ $env:DLU_TEST_PASSWORD.
. (Join-Path $PSScriptRoot 'e2e\AdbUi.ps1')
. (Join-Path $PSScriptRoot 'e2e\Scenarios-24-11.ps1')
. (Join-Path $PSScriptRoot 'e2e\Scenarios-25-11.ps1')
. (Join-Path $PSScriptRoot 'e2e\Scenarios-27-11.ps1')
. (Join-Path $PSScriptRoot 'e2e\Scenarios-28-11.ps1')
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
    runnerCommit = (git -C (Split-Path $PSScriptRoot) rev-parse --short HEAD); db = $(if ($env:DLU_E2E_DB) { $env:DLU_E2E_DB } else { 'lms_mobile_group_real_v3 (55499)' }); profile = 'real, attendance test data' }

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
# Ô tìm học phần: hint không có trong cây UI và nút EditText phủ cả khối đầu trang (gồm chip lọc), nên chạm phần trên của nút.
function Tap-Search { $e = @(Get-UiNodes | Where-Object Editable)[0]; if (-not $e) { throw 'UI_NOT_FOUND: ô tìm' }; Tap-Xy $e.X ([int]($e.Y - $e.H / 2 + 60)); Start-Sleep -Milliseconds 600 }
# Thanh điều hướng: thử lại vài lần (một lần dump UI có thể rỗng khi đang chuyển cảnh).
function Nav([int]$i) {
    for ($k = 0; $k -lt 5; $k++) {
        $n = @(Get-UiNodes | Where-Object { $_.Y -gt 2150 -and $_.Clickable -and $_.Label -match 'Thẻ \d+ trong \d+' } | Sort-Object X)
        if ($n.Count -gt $i) { return $n[$i] }
        Start-Sleep -Milliseconds 600
    }
    return $null
}
function Scenario([string]$id, [scriptblock]$body) {
    if ($Only -and $id -notin $Only) { return }
    if ($script:SkipIds -and $id -in $script:SkipIds) { return }
    Write-Host "[$id]" -ForegroundColor Cyan
    try { & $body; $results[$id] = 'PASS'; Write-Host '  PASS' -ForegroundColor Green }
    catch {
        $results[$id] = 'FAIL'; $notes[$id] = $_.Exception.Message + ' @ ' + (($_.ScriptStackTrace -split "`n")[0])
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
    # Trang tài khoản: GV có "Giao diện"; SV có các nhóm (Đăng xuất ở cuối trang). Có thể đang đứng sẵn ở đó.
    $page = '^Đăng xuất$|Giao diện|^Cài đặt$|^Trợ giúp$'
    Ensure-App
    if (Wait-Ui '^Đăng nhập$' 3 -Clickable) { return }   # đã ở màn đăng nhập: không bấm Back (sẽ thoát app)
    $opened = [bool](Find-Ui $page)
    for ($k = 0; $k -lt 3 -and -not $opened -and @(Find-Ui '^Tài khoản$|^Cá nhân$' -Clickable).Count -eq 0; $k++) {
        if (Find-Ui '^Đăng nhập$' -Clickable) { return }
        Back; Start-Sleep 1
    }
    for ($t = 1; $t -le 3 -and -not $opened; $t++) {
        $acc = @(Find-Ui '^Tài khoản$|^Cá nhân$' -Clickable)
        if ($acc.Count -eq 0) { return }
        Tap-Node $acc[0]
        $opened = [bool](Wait-Ui $page 8)
    }
    Assert $opened 'trang tài khoản mở'
    if (-not (Find-Ui '^Đăng xuất$' -Clickable)) { Scroll-To '^Đăng xuất$' | Out-Null }
    Tap-Node (@(Find-Ui '^Đăng xuất$' -Clickable)[-1]); Start-Sleep -Milliseconds 800
    $c = @(Find-Ui '^Đăng xuất$' -Clickable); if ($c.Count -gt 0) { Tap-Node $c[-1] }
    Assert ([bool](Wait-Ui '^Đăng nhập$' 30 -Clickable)) 'back at sign-in after sign-out'
}
# 23/11: app không ở tiền cảnh (đã thoát về màn hình chính) → mở lại, không coi là lỗi của kịch bản trước.
function Ensure-App {
    $top = ((Adb shell dumpsys activity activities) | Select-String 'mResumedActivity|topResumedActivity' | Select-Object -First 1) -join ''
    if ($top -notmatch [regex]::Escape($package)) {
        Adb-Ok shell monkey -p $package -c android.intent.category.LAUNCHER 1 | Out-Null
        Wait-Ui '^Đăng nhập$|Lớp tôi dạy|Tổng quan' 40 | Out-Null
    }
}
function Sign-In([string]$login, [string]$ready, [string]$what) {
    Ensure-App
    # Một lần dump UI có thể rỗng khi đang chuyển cảnh: chờ vài giây trước khi kết luận chưa đăng xuất.
    if (-not (Wait-Ui '^Đăng nhập$' 6 -Clickable)) { Sign-Out }
    # Bản debug khởi động nguội chậm: chờ đủ hai ô nhập trước khi gõ (không chạm vào khoảng trống).
    $ed = @()
    for ($w = 0; $w -lt 20 -and $ed.Count -lt 2; $w++) {
        $ed = @(Get-UiNodes | Where-Object Editable)
        if ($ed.Count -lt 2) { Start-Sleep 1 }
    }
    Assert ($ed.Count -ge 2) 'two input fields on sign-in'
    $typed = $false
    for ($t = 1; $t -le 3 -and -not $typed; $t++) {
        Tap-Node $ed[0]; Start-Sleep -Milliseconds 500; Clear-Field; Send-Text $login; Start-Sleep -Milliseconds 400
        $ed = @(Get-UiNodes | Where-Object Editable)
        $typed = ($ed[0].Label -replace '^.*\| ', '').Trim() -eq $login
    }
    Assert $typed 'login field holds the account'
    # With the keyboard up the password field can scroll out of the UI tree: hide it and look again.
    Hide-Keyboard; Start-Sleep -Milliseconds 500
    for ($w = 0; $w -lt 10; $w++) {
        $ed = @(Get-UiNodes | Where-Object Editable)
        if ($ed.Count -ge 2) { break }
        Start-Sleep -Milliseconds 500
    }
    Assert ($ed.Count -ge 2) 'password field visible'
    Tap-Node $ed[1]; Start-Sleep -Milliseconds 300; Clear-Field; Send-Text $env:DLU_TEST_PASSWORD
    Hide-Keyboard; Start-Sleep -Milliseconds 600
    Timed $what { Tap-Ui '^Đăng nhập$' 10 -Clickable | Out-Null } "$ready|^Bỏ qua$" 60 | Out-Null
    if (Find-Ui '^Bỏ qua$' -Clickable) { Tap-Ui '^Bỏ qua$' 5 -Clickable | Out-Null; Assert ([bool](Wait-Ui $ready 40)) "$what (after intro)" }
}
# 01/12: "Lớp tôi dạy" chỉ gồm lớp có trong CSDL LMS (data_scope DAY_DU) → đáp án = lớp trong CSV có trong CSDL.
. (Join-Path $PSScriptRoot 'e2e\DbCheck.ps1')
function In-Db([long[]]$ids) {
    if ($ids.Count -eq 0) { return @() }
    $csv = Invoke-DbScalar -Target (Get-DbTarget) -Expect '[0-9,]*' -Sql ("SELECT coalesce(string_agg(courseid::text, ',' ORDER BY courseid), '') FROM derived.teaching_courses WHERE data_scope = 'DAY_DU' AND courseid IN (" + ($ids -join ',') + ")")
    return @(if ($csv) { $csv -split ',' | ForEach-Object { [long]$_ } })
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
    Assert ([bool](Wait-Ui ([regex]::Escape((TotalsText $sum))) 30)) 'số tổng trên màn = API summary'
    $want = @(In-Db @((Get-Content -Raw $tf.FullName | ConvertFrom-Json).course_ids | ForEach-Object { [long]$_ })).Count
    Assert ($sum.totals.classes -eq $want) "API classes = lớp trong CSV gốc có trong CSDL ($want)"
    Shot 'G1-lop-toi-day'
    # 29/11: E2E đối chiếu dòng trên màn với API theo MSSV → TẮT "Chế độ trình chiếu" của app nếu còn bật
    # (Record-Demo bật nó cho video). Chỉ có tác dụng khi backend không ép ẩn danh (Start-Demo -AllowNames).
    Wait-Ui 'lượt ghi danh' 30 | Out-Null; Start-Sleep 1
    Tap-Ui '^Tài khoản$' 10 -Clickable | Out-Null
    $sw = Wait-Ui 'Chế độ trình chiếu' 15
    if ($sw -and ($sw.Checked -or $sw.Selected)) { Tap-Node $sw; Start-Sleep 1 }
    # Bảng tài khoản đóng bằng Back ("Đóng" chỉ là thanh kéo, chạm vào không đóng).
    if ($sw) { Back; Start-Sleep 1 }
    Assert ([bool](Wait-Ui 'lượt ghi danh' 40)) 'quay lại Lớp tôi dạy'
}

Scenario 'G2-diem-danh-chi-xem' {
    # 01/12: điểm danh từ Portal đào tạo, ứng dụng CHỈ XEM. Lớp đang học có buổi điểm danh.
    $page = Get-Api "/dev/teachers/$($state.gv.userId)/classes?groupBy=term&limit=100" $state.gv
    $cls = $null; $att = $null
    foreach ($c in @($page.items | Where-Object { $_.dataScope -eq 'DAY_DU' -and $_.inProgress } | Sort-Object studentCount)) {
        $a = Get-Api "/dev/teachers/$($state.gv.userId)/classes/$($c.courseId)/attendance" $state.gv
        if (@($a.app.sessions).Count -gt 0) { $cls = $c; $att = $a; break }
    }
    Assert ([bool]$cls) 'có lớp đang học có dữ liệu điểm danh'
    $state.cls = $cls
    $sum = Get-Api "/dev/teachers/$($state.gv.userId)/classes/$($cls.courseId)/attendance/summary" $state.gv
    $search = @(Get-UiNodes | Where-Object Editable)[0]
    Tap-Node $search; Start-Sleep -Milliseconds 400; Send-Text "$($cls.courseId)"; Hide-Keyboard
    $row = Wait-Ui ("^" + [regex]::Escape(($cls.courseName -split '\s+')[0])) 20 -Clickable
    Assert ([bool]$row) 'lớp tìm được theo mã'
    Timed 'mở chi tiết lớp' { Tap-Node $row } '^Điểm danh' 30 | Out-Null
    Timed 'mở Điểm danh lớp' { Tap-Ui '^Điểm danh' 10 -Clickable | Out-Null } 'Chuyên cần' 30 | Out-Null
    Assert (-not (Find-Ui 'Tạo buổi điểm danh')) 'không có nút tạo buổi (chỉ xem)'
    Assert ([bool](Wait-Ui ("(^|\s)" + $att.app.stats.countedSessions + " buổi · Tỷ lệ có mặt") 15)) 'số buổi trên màn = API'
    Assert ([bool](Find-Ui ("^Vắng nhiều \(" + $sum.groups.FREQUENT_ABSENT + "\)$"))) 'nhóm Vắng nhiều = API'
    Assert ([bool](Find-Ui ("^Đi học đều \(" + $sum.groups.REGULAR + "\)$"))) 'nhóm Đi học đều = API'
    Shot 'G2-diem-danh-lop'
    Tap-Ui ("^Đi học đều \(") 10 -Clickable | Out-Null; Start-Sleep 2
    Shot 'G2-di-hoc-deu'
    $state.session = @($att.app.sessions)[0]
    $s = $state.session
    Tap-Node (Scroll-To ([regex]::Escape($s.title)) 15); Start-Sleep 3
    $d = Get-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/$($s.sessionId)?limit=100" $state.gv
    Assert ([bool](Wait-Ui ("Có mặt " + $d.counts.present + " · Đi trễ " + $d.counts.late + " · Vắng có phép " + $d.counts.excused + " · Vắng " + $d.counts.absent + " / " + $d.counts.total + "$") 20)) 'số của buổi trên màn = API'
    $state.marked = @($d.items | Where-Object { $_.status })
    Shot 'G2-mot-buoi'
    Back; Start-Sleep 1; Back; Start-Sleep 1; Back; Start-Sleep 1
}
# 01/12: G3/G6/G5/G7 (ghi, chốt, sửa sau chốt, mở lại buổi, xung đột) thuộc chức năng ghi điểm danh trên ứng dụng — đã bỏ.
$script:SkipIds = @('G3-ghi-luu-chot', 'G6-sua-sau-chot', 'G5-mo-lai-app', 'G7-xung-dot-mat-mang-huy')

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
    Start-Sleep 1; Tap-Ui 'Chốt, giữ chưa ghi nhận' 20 -Clickable | Out-Null
    Assert ([bool](Wait-Ui '^Đã chốt' 20)) 'trạng thái Đã chốt'
    $d = Get-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/$($state.session.sessionId)?limit=5&status=UNMARKED" $state.gv
    Assert ($d.session.status -eq 'FINAL') 'API FINAL'
    Assert ($d.counts.absent -eq 1 -and $d.counts.unmarked -eq $d.counts.total - 4) 'chưa ghi nhận không thành vắng'
    $state.marked = @((Get-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/$($state.session.sessionId)?limit=100" $state.gv).items | Where-Object { $_.status })
    Shot 'G3-da-chot'
    # 24/11: G6 tiếp tục trên màn này (sửa sau chốt), rồi mới quay lại.
}
Run-G6
if ($results.Contains('G6-sua-sau-chot') -and $results['G6-sua-sau-chot'] -ne 'PASS') { Back; Start-Sleep 1; Back; Start-Sleep 1; Back; Start-Sleep 1; Hide-Keyboard; Start-Sleep 1 }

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

# 25/11: G5 mở lại đúng buổi trên giao diện (Scenarios-25-11.ps1).
Run-G5Strict

Scenario 'S1-sinh-vien-luong-chinh' {
    $sv = @($state.marked | Where-Object { $_.student_code -match '^\d{7}$' })[0]
    Assert ([bool]$sv) 'có SV đã ghi nhận đăng nhập được'
    $state.svCode = $sv.student_code; $state.svStatus = $sv.status
    Sign-In $sv.student_code 'Tổng quan' 'SV đăng nhập'
    $state.sv = Login-Api $sv.student_code
    Assert ([bool](Wait-Ui '^Việc ưu tiên$' 30)) 'Tổng quan có Việc ưu tiên'
    Timed 'Học phần' { Tap-Node (Nav 1) } 'học phần$' 40 | Out-Null
    # Tìm không dấu: gõ ASCII, không có kết quả thì nói rõ và xóa được bộ lọc.
    Tap-Search
    Send-Text 'zzqx'; Hide-Keyboard; Start-Sleep 1
    Assert ([bool](Wait-Ui '^Không tìm thấy học phần phù hợp' 10)) 'không có kết quả: nói rõ do bộ lọc'
    Tap-Ui '^Xóa bộ lọc$' 10 -Clickable | Out-Null
    Assert ([bool](Wait-Ui '(^|\s)\d+ học phần' 10)) 'xóa bộ lọc: hiện lại danh sách'
    Shot 'S1-hoc-phan'
    Timed 'Việc cần làm' { Tap-Node (Nav 2) } '^\d+ việc|Chưa có việc' 40 | Out-Null
    Shot 'S1-viec-can-lam'
    Timed 'Điểm cần đạt' { Tap-Node (Nav 3) } 'Điểm cần đạt' 40 | Out-Null
    Timed 'Học vụ' { Tap-Node (Nav 4) } '^Học vụ$' 40 | Out-Null
    # 01/12: mục không có dữ liệu thì không hiện nút → chỉ mở các mục đang hiện.
    Start-Sleep 3
    foreach ($entry in @('Bảng điểm', 'Chương trình đào tạo', 'Rèn luyện', 'Quyết định học vụ')) {
        if (-not (Find-Ui ("^" + [regex]::Escape($entry) + "(\s|$)") -Clickable)) { continue }
        Tap-Ui ("^" + [regex]::Escape($entry) + "(\s|$)") 10 -Clickable | Out-Null
        Assert ([bool](Wait-Ui ("^" + [regex]::Escape($entry) + "$") 10)) "mở $entry"
        Start-Sleep 2; Back; Start-Sleep 1
        Assert ([bool](Wait-Ui '^Học vụ$' 10)) "quay lại từ $entry"
    }
    Shot 'S1-gpa'
    # Công cụ học tập: lối tắt trên Tổng quan → màn chung → Điểm danh (mọi lớp, hai nguồn).
    Tap-Node (Nav 0); Start-Sleep 2
    $n = Scroll-To '^Công cụ học tập'
    Assert ([bool](Find-Ui '^Lịch hạn nộp')) 'lối tắt Lịch hạn nộp trên Tổng quan'
    Tap-Node (@(Find-Ui '^Tất cả$' -Clickable)[-1]); Start-Sleep 2
    Assert ([bool](Wait-Ui '^Lập kế hoạch$' 10)) 'màn Công cụ học tập theo nhóm'
    $n = Scroll-To '^Điểm danh '
    Tap-Node (@(Find-Ui '^Điểm danh ' -Clickable)[0])
    Assert ([bool](Wait-Ui 'Ứng dụng: ' 30)) 'màn Điểm danh liệt kê các lớp có dữ liệu'
    Shot 'S1-diem-danh'
    Back; Start-Sleep 1; Back; Start-Sleep 1
    # Cá nhân: tài khoản, cài đặt, trợ giúp (có lối vào Công cụ học tập).
    Tap-Node (@(Find-Ui '^Cá nhân$' -Clickable)[0])
    Assert ([bool](Wait-Ui '^Công cụ học tập' 10)) 'Cá nhân có lối vào Công cụ học tập'
    Back; Start-Sleep 1
}

Scenario 'S2-sinh-vien-diem-danh' {
    # 01/12: sinh viên chỉ xem điểm danh của mình (dữ liệu từ Portal đào tạo).
    $mine = Get-Api "/dev/students/$($state.sv.userId)/attendance" $state.sv
    $c = @($mine.courses | Where-Object { $_.courseId -eq $state.cls.courseId })[0]
    Assert ([bool]$c) 'API SV có lớp của buổi'
    Assert (@($c.sessions | Where-Object { $_.sessionId -eq $state.session.sessionId -and $_.status -eq $state.svStatus }).Count -eq 1) 'API SV: đúng trạng thái của mình ở buổi đó'
    $other = Status-Api "/dev/students/$($state.sv.userId + 1)/attendance" $state.sv
    Assert ($other -eq 403) 'SV đọc điểm danh người khác → 403'
    $tg = Status-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/$($state.session.sessionId)" $state.sv
    Assert ($tg -eq 403) 'SV gọi API GV → 403'
    Tap-Node (Nav 1); Start-Sleep 2
    $word = ($state.cls.courseName -split '\s+')[0]
    $ascii = (($state.cls.courseName -split '\s+' | Select-Object -First 2) -join ' ').Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '' -replace 'đ', 'd' -replace 'Đ', 'D'
    Tap-Search
    Clear-Field; Send-Text $ascii; Hide-Keyboard; Start-Sleep 2
    Tap-Node (@(Find-Ui ("^" + [regex]::Escape($word)) -Clickable | Where-Object { -not $_.Editable })[0]); Start-Sleep 3
    Tap-Ui '^Chuyên cần|^Điểm chuyên cần|^Điểm danh' 15 | Out-Null
    $label = @{ PRESENT = 'Có mặt'; LATE = 'Đi trễ'; EXCUSED = 'Vắng có phép'; ABSENT = 'Vắng' }[$state.svStatus]
    Assert ([bool](Wait-Ui '^Chuyên cần' 30)) 'khối Chuyên cần'
    Assert ([bool](Wait-Ui "(^|\s|\| )$label$" 10)) 'buổi hiện đúng trạng thái của mình'
    Shot 'S2-chuyen-can'
    Back; Start-Sleep 1
    Sign-Out
}

# 24/11: xung đột hai phiên (app + API), mất mạng, hủy buổi; so sánh lớp; kế hoạch cá nhân của SV.
Run-Extra

# 25/11: so sánh nhiều lớp, học vụ theo nội dung.
Run-G9ManyClasses
Run-S4HocVu
# 27/11: C1, C3, C5 (chỉ khi máy chủ có dữ liệu nhật ký — v4).
Run-V4Scenarios
# 28/11: đồng hồ dữ liệu (P1) — chỉ khi máy chủ có mốc dữ liệu.
Run-DataClockScenarios

# 25/11: đủ các trang, so TẬP lớp với nguồn phân công.
if ($AllTeachers) { Run-AllTeachersStrict }

$meta.finishedAt = (Get-Date).ToString('s')
$meta.results = $results; $meta.notes = $notes; $meta.timings = $timings; $meta.screens = $shots
$meta.uiDump = $script:DumpStats
$meta | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $out 'result.json') -Encoding utf8
$pass = @($results.Values | Where-Object { $_ -eq 'PASS' }).Count
Write-Host ("E2E {0}: {1}/{2} PASS · APK {3} · runner {4}" -f $RunLabel, $pass, $results.Count, $apkSha.Substring(0, 8), $meta.runnerCommit)
$timings | Format-Table -AutoSize | Out-String
# A run with any non-PASS scenario (or no scenario at all) must not look green to a caller.
if ($results.Count -eq 0 -or $pass -ne $results.Count) {
    Write-Host ("E2E {0}: FAIL ({1} không đạt)" -f $RunLabel, ($results.Count - $pass)) -ForegroundColor Red
    exit 1
}
exit 0
