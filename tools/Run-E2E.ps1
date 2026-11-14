[CmdletBinding()]
param(
    [string]$Serial = 'emulator-5554',
    # Accounts of the current demo script; must exist in the selected database (see docs\HUONG_DAN_DEMO_AN_TOAN.md).
    [string]$Student = '2212472',
    [string]$Teacher = 'ngaptt',
    [string]$RunLabel = (Get-Date -Format 'yyyyMMdd-HHmmss'),
    # Also save the named report screenshots into D:\DLU-LMS\RealData\screens\gon (teacher screens only while masked).
    [switch]$Screens
)
$ErrorActionPreference = 'Stop'
# 14/11 — E2E on the Android emulator through the real UI (ADB + uiautomator), against the local backend and database.
# 7 scenarios: 1 sign-in with the right role, 2 student sees the course at risk, 3 target score, 4 GPA what-if then clear,
# 5 current term, 6 teacher sees students needing support (presentation mode on), 7 private reminder opened then cancelled
# with no new row in app.notifications / app.teacher_notes.
# The password is read from $env:DLU_TEST_PASSWORD at run time and typed into the app; it is never printed, stored or
# compiled into the APK. Evidence (screenshots / UI dumps, real data) goes to D:\DLU-LMS\RealData\e2e\<run>\ (outside Git).
# Writes nothing to LMS data. Result: PASS / FAIL / NOT_RUN per scenario, plus open-screen timings (tap -> content ready).
if (-not $env:DLU_TEST_PASSWORD) { throw 'DLU_TEST_PASSWORD is not set in this process; set it (not echoed) and run again.' }
$script:Serial = $Serial
. (Join-Path $PSScriptRoot 'e2e\AdbUi.ps1')
$package = 'com.example.lms_mobile_app'
$out = Join-Path 'D:\DLU-LMS\RealData\e2e' $RunLabel
$shots = 'D:\DLU-LMS\RealData\screens\gon'
New-Item -ItemType Directory -Force $out | Out-Null
if ($Screens) { New-Item -ItemType Directory -Force $shots | Out-Null }
$results = [ordered]@{}
$timings = [Collections.Generic.List[object]]::new()
$root = Split-Path $PSScriptRoot

function Note([string]$text) { Write-Host "  $text" }
# 14/11: an emulator whose display stopped refreshing returned the same frame for every screenshot while the UI kept
# working. Each report screenshot must differ from the previous one; otherwise the run fails ("SCREENSHOT_STALE").
$script:lastShot = $null
function Shot([string]$name) {
    if (-not $Screens) { return }
    $p = Join-Path $shots "$name.png"
    Save-Screen $p
    $h = (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash
    if ($h -eq $script:lastShot) { throw "SCREENSHOT_STALE: $name is identical to the previous screenshot (emulator display not refreshing)" }
    $script:lastShot = $h
}
function Time-Open([string]$what, [scriptblock]$tap, [string]$ready, [int]$timeout = 60) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    & $tap
    $n = Wait-Ui $ready $timeout
    $ms = [int]$sw.Elapsed.TotalMilliseconds
    if (-not $n) { throw "TIMEOUT ${timeout}s: $what" }
    $timings.Add([pscustomobject]@{ Run = $RunLabel; Screen = $what; Ms = $ms })
    return $n
}
function Assert([bool]$cond, [string]$what) { if (-not $cond) { throw "ASSERT: $what" } }
function Nav([int]$i) { (Get-UiNodes | Where-Object { $_.Y -gt 2150 -and $_.Clickable } | Sort-Object X)[$i] }
# 14/11 (final run 3): one tab tap out of ~27 was not taken (the screen stayed put). Tabs are tapped again up to 3 times
# when the target does not appear within 8 s; every extra tap is counted in result.json ("retries"), never hidden.
$script:retries = [Collections.Generic.List[string]]::new()
function Open-Tab([string]$what, [int]$index, [string]$ready, [int]$timeout = 60) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    for ($try = 1; $try -le 3; $try++) {
        Tap-Node (Nav $index)
        $n = Wait-Ui $ready $(if ($try -lt 3) { 8 } else { $timeout })
        if ($n) {
            $timings.Add([pscustomobject]@{ Run = $RunLabel; Screen = $what; Ms = [int]$sw.Elapsed.TotalMilliseconds; Taps = $try })
            if ($try -gt 1) { $script:retries.Add("$what ($try lần chạm)") }
            return $n
        }
    }
    throw "TIMEOUT: $what (3 lần chạm)"
}
function Db([string]$sql) {
    $c = [IO.File]::ReadAllText((Join-Path $root '.local\backend.json')) | ConvertFrom-Json
    $db = (([string]$c.DB_URL) -split '/')[-1] -replace '\?.*', ''
    $old = $env:PGPASSWORD; $env:PGPASSWORD = [string]$c.DB_PASSWORD
    try { return ((& 'D:\DLU-LMS\Toolchains\pgsql-18-verified\bin\psql.exe' -X -w -h 127.0.0.1 -p 55432 -U ([string]$c.DB_USERNAME) -d $db -tA -c $sql) -join '').Trim() }
    finally { if ($old) { $env:PGPASSWORD = $old } else { Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue } }
}
function Scenario([string]$id, [scriptblock]$body) {
    Write-Host "[$id]" -ForegroundColor Cyan
    try { & $body; $results[$id] = 'PASS'; Write-Host "  PASS" -ForegroundColor Green }
    catch {
        $results[$id] = 'FAIL'
        Write-Host "  FAIL: $($_.Exception.Message)" -ForegroundColor Red
        try { Save-Screen (Join-Path $out "$id-fail.png"); Adb shell uiautomator dump /sdcard/ui.xml | Out-Null; Adb pull /sdcard/ui.xml (Join-Path $out "$id-fail.xml") 2>&1 | Out-Null } catch { }
    }
}
function Restart-App {
    Adb shell am force-stop $package | Out-Null
    Adb shell monkey -p $package -c android.intent.category.LAUNCHER 1 2>$null | Out-Null
    Assert ([bool](Wait-Ui '^Đăng nhập$' 40 -Clickable)) 'login screen after app start'
}
function Sign-In([string]$login, [string]$ready) {
    $ed = @(Get-UiNodes | Where-Object Editable)
    Assert ($ed.Count -ge 2) 'two input fields on the sign-in screen'
    # 14/11 (final1): the remembered login stayed in the field and the typed code was lost (field not focused yet), so
    # the app signed in the previous account. Read the field back and retype until it holds exactly $login.
    $typed = $false
    for ($try = 1; $try -le 3 -and -not $typed; $try++) {
        Tap-Node $ed[0]; Start-Sleep -Milliseconds 500; Clear-Field; Send-Text $login; Start-Sleep -Milliseconds 400
        $ed = @(Get-UiNodes | Where-Object Editable)
        $typed = ($ed[0].Label -replace '^.*\| ', '').Trim() -eq $login
        if (-not $typed) { $script:retries.Add("gõ lại mã đăng nhập (lần $try)") }
    }
    Assert $typed 'login field holds exactly the account to test'
    Tap-Node $ed[1]; Start-Sleep -Milliseconds 300; Clear-Field; Send-Text $env:DLU_TEST_PASSWORD
    Hide-Keyboard; Start-Sleep -Milliseconds 600
    Time-Open "đăng nhập $(if ($login -match '^\d') { 'sinh viên' } else { 'giảng viên' })" { Tap-Ui '^Đăng nhập$' 10 -Clickable | Out-Null } $ready 60 | Out-Null
}
function Sign-Out-Confirm {
    Start-Sleep -Milliseconds 800
    $c = @(Find-Ui '^Đăng xuất$' -Clickable)
    if ($c.Count -gt 0) { Tap-Node $c[-1] }
    Assert ([bool](Wait-Ui '^Đăng nhập$' 30 -Clickable)) 'back at the sign-in screen after sign-out'
}

Write-Host "E2E $RunLabel on $Serial (evidence: $out)"
$state = @{}

Scenario '1-dang-nhap-dung-vai-tro' {
    Restart-App
    Assert (-not (Find-Ui '^Chế độ demo$')) 'no passwordless demo button on real data'
    Sign-In $Student 'Cảnh báo cao nhất|Việc ưu tiên'
    $nav = @(Get-UiNodes | Where-Object { $_.Y -gt 2150 -and $_.Clickable })
    Assert ($nav.Count -eq 4) "student app has 4 tabs (found $($nav.Count))"
    Assert ([bool](Find-Ui 'Tổng quan')) 'student overview title'
    Assert (-not (Find-Ui 'Cần hỗ trợ')) 'no teacher tab in the student app'
    Start-Sleep 1; Shot '01-sv-tong-quan'
}

Scenario '2-sv-thay-hoc-phan-nguy-co' {
    $w = Wait-Ui 'Cảnh báo cao nhất · mức (Đỏ|Vàng)' 20
    Assert ([bool]$w) 'overview names the highest warning (Red or Yellow)'
    Assert ($w.Label -match ':\s*\d+ bài quá hạn|ngày chưa nộp bài') 'the warning has a concrete cause'
    Time-Open 'chi tiết cảnh báo' { Tap-Node $w } 'Vì sao ở mức này' | Out-Null
    Assert ([bool](Wait-Ui 'Tổng: \d+/100 điểm · mức (Đỏ|Vàng)' 10)) 'why table total and level'
    Start-Sleep 1; Shot '02-sv-vi-sao'
    Back; Assert ([bool](Wait-Ui 'Cảnh báo cao nhất' 15)) 'back on the overview'
}

Scenario '3-diem-can-dat' {
    Open-Tab 'tab Điểm cần đạt' 1 'Bạn cần trung bình|đã chắc chắn|không còn khả thi|chưa có bài tính điểm' | Out-Null
    Assert ([bool](Find-Ui 'Tôi cần bao nhiêu điểm')) 'screen question'
    Assert ([bool](Find-Ui 'Khác LMS')) 'Khác LMS line'
    Start-Sleep 1; Shot '03-sv-diem-can-dat'
}

Scenario '4-gpa-gia-dinh-roi-xoa' {
    Open-Tab 'tab GPA dự kiến' 2 'GPA hiện tại' | Out-Null
    $before = (Find-Ui 'GPA hiện tại' | Select-Object -First 1).Label
    Assert ($before -match '\+0,00') 'no assumption at start'
    $b = $null
    for ($i = 0; $i -lt 8 -and -not $b; $i++) {
        $b = Get-UiNodes | Where-Object { $_.Label -eq 'B' -and $_.Clickable -and $_.Y -gt 300 -and $_.Y -lt 2100 } | Sort-Object Y | Select-Object -First 1
        if (-not $b) { Swipe-Up 700; Start-Sleep -Milliseconds 600 }
    }
    Assert ([bool]$b) 'a B button in "Nếu tôi được…"'
    Tap-Node $b; Start-Sleep 1.2
    Assert ([bool](Wait-Ui '^Xóa giả định$' 10)) 'clear button after choosing B'
    Swipe-Down 3000; Start-Sleep 0.8
    $after = (Wait-Ui 'GPA hiện tại' 10).Label
    Assert ($after -notmatch '\+0,00') 'projected GPA changed after B'
    Assert ($after -match '(\d,\d\d) / 4 GPA hiện tại\s+(\d,\d\d) / 4 GPA dự kiến') 'current and projected GPA on the 4-point scale'
    Start-Sleep 0.5; Shot '05-sv-gpa-chon-B'
    $x = Scroll-To '^Xóa giả định$'
    Assert ([bool]$x) 'clear button reachable'
    Tap-Node $x; Start-Sleep 1
    Assert (-not (Find-Ui '^Xóa giả định$')) 'clear button gone'
    Swipe-Down 3000; Start-Sleep 0.8
    Assert ((Wait-Ui 'GPA hiện tại' 10).Label -match '\+0,00') 'projected GPA back to current'
}

Scenario '5-hoc-ky' {
    $t = Wait-Ui 'HK[1-3] \d{4}-\d{4} \(hiện tại\)' 15
    Assert ([bool]$t) 'current term chip'
    Assert ([bool](Find-Ui '^\d+ học phần · \d+ tín chỉ')) 'term summary line'
    Assert ([bool](Find-Ui 'Có lớp trên LMS|Chỉ có trên Portal|Chỉ có trên LMS')) 'source labels on course rows'
    Shot '04-sv-hoc-ky'
    Open-Tab 'tab Cá nhân' 3 '^Đăng xuất$' | Out-Null
    Shot '06-sv-ca-nhan'
    Tap-Ui '^Đăng xuất$' 10 | Out-Null
    Sign-Out-Confirm
}

Scenario '6-gv-sinh-vien-can-ho-tro' {
    # Independent of scenarios 1-5: start from a fresh sign-in screen when the student part did not end there.
    if (-not (Find-Ui '^Đăng nhập$' -Clickable)) { Restart-App }
    Sign-In $Teacher 'sinh viên cần hỗ trợ|Không có sinh viên cần hỗ trợ'
    $nav = @(Get-UiNodes | Where-Object { $_.Y -gt 2150 -and $_.Clickable })
    Assert ($nav.Count -ge 2) 'teacher app tabs'
    Tap-Ui '^Tài khoản$' 10 -Clickable | Out-Null
    $s = Wait-Ui 'Chế độ trình chiếu' 10 -Clickable
    Assert ([bool]$s) 'presentation switch'
    if (-not $s.Checked) { Tap-Node $s; Start-Sleep 1.2; $s = Find-Ui 'Chế độ trình chiếu' -Clickable | Select-Object -First 1 }
    Assert $s.Checked 'presentation mode on'
    Back; Start-Sleep 0.5
    $sw = [Diagnostics.Stopwatch]::StartNew(); $row = $null
    while (-not $row -and $sw.Elapsed.TotalSeconds -lt 60) { $row = Find-Ui '(Đỏ|Vàng) SV \d\d' -Clickable | Select-Object -First 1; if (-not $row) { Start-Sleep -Milliseconds 400 } }
    Assert ([bool]$row) 'masked rows "SV nn"'
    Assert (@(Get-UiNodes | Where-Object { $_.Label -match '\b\d{7}\b' }).Count -eq 0) 'no 7-digit student code on screen'
    Start-Sleep 1; Shot '07-gv-can-ho-tro'
    $state.row = $row
}

Scenario '7-nhac-rieng-roi-huy' {
    Assert ([bool]$state.row) 'scenario 6 found a row'
    $before = Db "SELECT (SELECT count(*) FROM app.notifications) || '/' || (SELECT count(*) FROM app.teacher_notes)"
    Time-Open 'chi tiết sinh viên (GV)' { Tap-Node $state.row } 'Vì sao ở mức này' | Out-Null
    Assert (@(Get-UiNodes | Where-Object { $_.Label -match '\b\d{7}\b' }).Count -eq 0) 'detail stays masked'
    Start-Sleep 1; Shot '08-gv-chi-tiet'
    Time-Open 'mở Nhắc riêng' { Tap-Ui '^Nhắc riêng$' 10 -Clickable | Out-Null } '^Hủy$' | Out-Null
    Assert ([bool](Find-Ui 'Nhắc riêng SV \d\d')) 'composer addressed to the masked student'
    Start-Sleep 0.5; Shot '09-gv-nhac-rieng'
    Tap-Node (Find-Ui '^Hủy$' -Clickable | Select-Object -First 1); Start-Sleep 1.5
    Assert (-not (Find-Ui '^Gửi$')) 'composer closed'
    $after = Db "SELECT (SELECT count(*) FROM app.notifications) || '/' || (SELECT count(*) FROM app.teacher_notes)"
    Assert ($before -eq $after) "no new notification or note (before $before, after $after)"
    Back; Start-Sleep 1
    Open-Tab 'tab Dự báo qua môn' 1 'Chắc qua|An toàn|Cần cố gắng|Nguy cơ cao|Không còn khả thi|Chưa có điểm' | Out-Null
    Assert (@(Get-UiNodes | Where-Object { $_.Label -match '\b\d{7}\b' }).Count -eq 0) 'forecast stays masked'
    Start-Sleep 1; Shot '10-gv-du-bao'
    Tap-Ui '^Tài khoản$' 10 -Clickable | Out-Null
    Tap-Ui '^Đăng xuất$' 10 -Clickable | Out-Null
    Sign-Out-Confirm
}

$all = '1-dang-nhap-dung-vai-tro', '2-sv-thay-hoc-phan-nguy-co', '3-diem-can-dat', '4-gpa-gia-dinh-roi-xoa', '5-hoc-ky',
    '6-gv-sinh-vien-can-ho-tro', '7-nhac-rieng-roi-huy'
foreach ($id in $all) { if (-not $results.Contains($id)) { $results[$id] = 'NOT_RUN' } }
$summary = [pscustomobject]@{ run = $RunLabel; serial = $Serial; results = $results; retries = @($script:retries)
    timingsMs = @($timings | ForEach-Object { [ordered]@{ screen = $_.Screen; ms = $_.Ms } }) }
$summary | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $out 'result.json') -Encoding utf8
Write-Host ''
$results.GetEnumerator() | ForEach-Object { Write-Host ("  {0,-30} {1}" -f $_.Key, $_.Value) }
$timings | ForEach-Object { Write-Host ("  {0,-30} {1,6} ms" -f $_.Screen, $_.Ms) }
if ($script:retries.Count) { Write-Host "  Chạm lại: $($script:retries -join '; ')" -ForegroundColor Yellow }
$failed = @($results.Values | Where-Object { $_ -ne 'PASS' }).Count
Write-Host ("E2E {0}: {1} PASS, {2} not PASS. Result: {3}" -f $RunLabel, (7 - $failed), $failed, (Join-Path $out 'result.json'))
exit $(if ($failed) { 1 } else { 0 })
