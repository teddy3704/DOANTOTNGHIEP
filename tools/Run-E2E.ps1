[CmdletBinding()]
param(
    [string]$Serial = 'emulator-5554',
    # Accounts to drive. Default: the first STUDENT / TEACHER of the AUTH_REAL block in .local\backend.json (local config,
    # outside Git). No real login is written in this file.
    [string]$Student = '',
    [string]$Teacher = '',
    [string]$RunLabel = (Get-Date -Format 'yyyyMMdd-HHmmss'),
    # Report screenshots into D:\DLU-LMS\RealData\screens\gon\<RunLabel>\ (one folder per run, never overwritten).
    [switch]$Screens,
    [string]$Api = 'http://127.0.0.1:8081/api/v1',
    # Sign-in check of accounts OUTSIDE the AUTH_REAL demo block: picks one student and one teacher from the DEMO_MODE
    # accounts file (.local\demo-accounts-<db>.json); logins are never printed.
    [switch]$OtherAccounts,
    # Only scenarios 1 (student sign-in) and 6 (teacher sign-in + support list); the others are reported NOT_RUN.
    [switch]$SignInOnly
)
$ErrorActionPreference = 'Stop'
# E2E on the Android emulator through the real UI (ADB + uiautomator), against the local backend and database.
# What each scenario proves (UI) and against which independent source it is checked (oracle):
#  1 sign-in: starts on the sign-in screen, types login + password, taps Đăng nhập; student app (4 tabs). Oracle: the
#    API sign-in returns the user id that the DATABASE has for this MSSV (lms."user", active), role STUDENT.
#  2 course at risk: the highest warning shown = the RED/YELLOW course with the highest score in the raw learning-health
#    data; the "Vì sao" total equals that score.
#  3 target score: the conclusion "cần trung bình X% ở N bài còn lại để đạt P%" equals (P - Σ weight·score of graded
#    items) / Σ weight of ungraded items, recomputed here from the raw grade-forecast items (N = ungraded count).
#  4 GPA what-if: B on the first course of "Nếu tôi được"; projected GPA equals the Portal-rule value recomputed here from
#    the raw gpa-simulation inputs (cumulative GPA, credits, previous score of an improvement course), within 0..4;
#    Xóa giả định restores the current GPA.
#  5 term: the current term chip and "n học phần · n tín chỉ · n đang học" equal counts recomputed from the term's rows.
#  6 teacher: sign-in (DB oracle as in 1, role TEACHER); presentation mode on; headline counts equal the raw support rows;
#    no 7-digit code on screen.
#  7 private reminder: composer opened then Hủy; app.notifications / app.teacher_notes counts read strictly (DbCheck) before
#    and after are equal; the forecast chips equal the band counts of the raw forecast, and every student with no graded
#    item is "Chưa có điểm".
# NOT proven here: that the server's own numbers are right for every student (backend tests and DANH_GIA_DO_CHINH_XAC do
# that on samples), any other account than the two driven, phones.
# Password from $env:DLU_TEST_PASSWORD at run time (typed into the app and sent to the local API); never printed or stored.
# Evidence (real data) only under D:\DLU-LMS\RealData\ (outside Git). Writes nothing to LMS data.
$runnerVersion = 'e2e-3'
if (-not $env:DLU_TEST_PASSWORD) { throw 'DLU_TEST_PASSWORD is not set in this process; set it (not echoed) and run again.' }
$script:Serial = $Serial
. (Join-Path $PSScriptRoot 'e2e\AdbUi.ps1')
. (Join-Path $PSScriptRoot 'e2e\DbCheck.ps1')
$root = Split-Path $PSScriptRoot
$package = 'com.example.lms_mobile_app'
$out = Join-Path 'D:\DLU-LMS\RealData\e2e' $RunLabel
$shots = Join-Path 'D:\DLU-LMS\RealData\screens\gon' $RunLabel
if (Test-Path -LiteralPath $out) { throw "Run folder exists already: $out (choose another -RunLabel; runs are never overwritten)" }
New-Item -ItemType Directory -Force $out | Out-Null
if ($Screens) { New-Item -ItemType Directory -Force $shots | Out-Null }
$results = [ordered]@{}
$notes = [ordered]@{}
$timings = [Collections.Generic.List[object]]::new()
$script:retries = [Collections.Generic.List[string]]::new()
$state = @{}

function Assert([bool]$cond, [string]$what) { if (-not $cond) { throw "ASSERT: $what" } }
function Num([string]$s) { [double]::Parse(($s -replace '\.', '' -replace ',', '.'), [Globalization.CultureInfo]::InvariantCulture) }

# ---------------------------------------------------------------- run metadata and pre-checks
$cfg = [IO.File]::ReadAllText((Join-Path $root '.local\backend.json')) | ConvertFrom-Json
if ($OtherAccounts) {
    $demoLogins = @($cfg.AUTH_REAL.users | ForEach-Object { ([string]$_.login).ToLower() })
    $dbn = (([string]$cfg.DB_URL) -split '/')[-1] -replace '\?.*', ''
    $acc = @(([IO.File]::ReadAllText((Join-Path $root ".local\demo-accounts-$dbn.json")) | ConvertFrom-Json).accounts |
        Where-Object { $demoLogins -notcontains ([string]$_.login).ToLower() })
    # Deterministic but not the first rows: the middle student and the last teacher of the file.
    $svs = @($acc | Where-Object role -eq 'STUDENT'); $gvs = @($acc | Where-Object role -eq 'TEACHER')
    if (-not $Student -and $svs) { $Student = [string]$svs[[int]($svs.Count / 2)].login }
    if (-not $Teacher -and $gvs) { $Teacher = [string]$gvs[-1].login }
    $acc = $null
}
if (-not $Student) { $Student = [string](@($cfg.AUTH_REAL.users | Where-Object role -eq 'STUDENT') | Select-Object -First 1).login }
if (-not $Teacher) { $Teacher = [string](@($cfg.AUTH_REAL.users | Where-Object role -eq 'TEACHER') | Select-Object -First 1).login }
$cfg = $null
$meta = [ordered]@{ run = $RunLabel; startedAt = (Get-Date).ToString('s'); serial = $Serial; runner = $runnerVersion
    accounts = $(if ($OtherAccounts) { 'accounts file, outside AUTH_REAL (logins withheld)' } else { 'AUTH_REAL (local config)' })
    mode = $(if ($SignInOnly) { 'sign-in only (scenarios 1 and 6)' } else { 'full' }) }
$pre = $null
try {
    if ($Student -notmatch '^\d{7}$') { throw 'student login must be a 7-digit MSSV (from local config)' }
    if ($Teacher -notmatch '^[A-Za-z0-9._-]{1,64}$') { throw 'teacher login has unexpected characters' }
    $target = Get-DbTarget
    $meta.database = Assert-DbTarget $target
    $health = Invoke-RestMethod "$Api/health" -TimeoutSec 10
    if ($health.status -ne 'UP') { throw "backend health $($health.status)" }
    $meta.dataProfile = $health.dataProfile
    $meta.authMode = if ((Invoke-RestMethod "$Api/auth/mode" -TimeoutSec 10).demoMode) { 'DEMO_MODE on (test accounts + backend.json)' } else { 'backend.json only' }
    if (((Adb-Ok get-state) -join '').Trim() -ne 'device') { throw "emulator $Serial not ready" }
    $apkPath = ((Adb-Ok shell pm path $package) -join '') -replace '^package:', ''
    $meta.apkSha256OnDevice = (((Adb-Ok shell sha256sum $apkPath.Trim()) -join '') -split '\s+')[0].ToLower()
    $art = 'D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk'
    $meta.apkSha256Artifact = (Get-FileHash -LiteralPath $art -Algorithm SHA256).Hash.ToLower()
    $meta.apkMatchesArtifact = $meta.apkSha256OnDevice -eq $meta.apkSha256Artifact
    # App commit: only what SHA256.txt recorded for this exact APK at build time (not the current HEAD).
    $line = Get-Content 'D:\DLU-LMS\Artifacts\real\SHA256.txt' | Where-Object { $_ -like "$($meta.apkSha256OnDevice)*" } | Select-Object -First 1
    $meta.appCommit = if ($line -match 'commit ([0-9a-f]{7,})') { $Matches[1] } else { 'unknown' }
    $meta.runnerCommit = ((git -C $root rev-parse --short HEAD) -join '').Trim()
    $meta.runnerDirty = [bool]((git -C $root status --porcelain -- tools) -join '')
    if (-not $meta.apkMatchesArtifact) { throw 'APK on the emulator is not the current artifact (reinstall with Start-Demo)' }
} catch { $pre = $_.Exception.Message }

function Login-Api([string]$login) {
    $b = @{ login = $login; password = $env:DLU_TEST_PASSWORD } | ConvertTo-Json -Compress
    $r = Invoke-RestMethod "$Api/auth/login" -Method Post -ContentType 'application/json; charset=utf-8' -Body $b -TimeoutSec 30
    Assert ([bool]$r.token) 'API sign-in returned a token'
    return $r
}
function Get-Api([string]$path, $session) {
    Invoke-RestMethod "$Api$path" -Headers @{ Authorization = "Bearer $($session.token)" } -TimeoutSec 60
}
# A JSON array comes back from Invoke-RestMethod as ONE object; flatten it so @(...) has one element per row.
function Get-ApiList([string]$path, $session) { @((Get-Api $path $session) | ForEach-Object { $_ }) }
function Db-UserId([string]$where) {
    Invoke-DbScalar -Sql "SELECT id FROM lms.""user"" WHERE deleted = 0 AND suspended = 0 AND $where" -Expect '\d+' -Target $target
}

$script:lastShot = $null
function Shot([string]$name) {
    if (-not $Screens) { return }
    $p = Join-Path $shots "$name.png"
    Save-Screen $p
    $h = (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash
    if ($h -eq $script:lastShot) { throw "SCREENSHOT_STALE: $name is identical to the previous screenshot" }
    if (-not (Test-ScreenDrawn $p)) { throw "SCREENSHOT_BLANK: $name has (almost) one colour - the display did not draw the app" }
    $script:lastShot = $h
}
function Time-Open([string]$what, [scriptblock]$tap, [string]$ready, [int]$timeout = 60) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    & $tap
    $n = Wait-Ui $ready $timeout
    if (-not $n) { throw "TIMEOUT ${timeout}s: $what" }
    $timings.Add([pscustomobject]@{ Screen = $what; Ms = [int]$sw.Elapsed.TotalMilliseconds })
    return $n
}
function Nav([int]$i) { (Get-UiNodes | Where-Object { $_.Y -gt 2150 -and $_.Clickable } | Sort-Object X)[$i] }
function Open-Tab([string]$what, [int]$index, [string]$ready, [int]$timeout = 60) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    for ($try = 1; $try -le 3; $try++) {
        Tap-Node (Nav $index)
        $n = Wait-Ui $ready $(if ($try -lt 3) { 8 } else { $timeout })
        if ($n) {
            $timings.Add([pscustomobject]@{ Screen = $what; Ms = [int]$sw.Elapsed.TotalMilliseconds })
            if ($try -gt 1) { $script:retries.Add("$what ($try lần chạm)") }
            return $n
        }
    }
    throw "TIMEOUT: $what (3 lần chạm)"
}
function Scenario([string]$id, [scriptblock]$body) {
    Write-Host "[$id]" -ForegroundColor Cyan
    if ($pre) { $results[$id] = 'BLOCKED'; $notes[$id] = "pre-check: $pre"; Write-Host "  BLOCKED: $pre" -ForegroundColor Yellow; return }
    if ($SignInOnly -and $id -notmatch '^(1|6)-') { $results[$id] = 'NOT_RUN'; $notes[$id] = 'sign-in only run'; Write-Host '  NOT_RUN (sign-in only)'; return }
    try { & $body; $results[$id] = 'PASS'; Write-Host '  PASS' -ForegroundColor Green }
    catch {
        $results[$id] = 'FAIL'; $notes[$id] = $_.Exception.Message
        Write-Host "  FAIL: $($_.Exception.Message)" -ForegroundColor Red
        try { Save-Screen (Join-Path $out "$id-fail.png"); Adb shell uiautomator dump /sdcard/ui.xml | Out-Null; Adb pull /sdcard/ui.xml (Join-Path $out "$id-fail.xml") 2>&1 | Out-Null } catch { }
    }
}
function Restart-App {
    Adb-Ok shell am force-stop $package | Out-Null
    Adb-Ok shell monkey -p $package -c android.intent.category.LAUNCHER 1 | Out-Null
    Assert ([bool](Wait-Ui '^Đăng nhập$' 40 -Clickable)) 'sign-in screen after app start'
}
function Sign-In([string]$login, [string]$ready, [string]$what) {
    Assert ([bool](Find-Ui '^Đăng nhập$' -Clickable)) 'starts on the sign-in screen'
    $ed = @(Get-UiNodes | Where-Object Editable)
    Assert ($ed.Count -ge 2) 'two input fields on the sign-in screen'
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
    Time-Open $what { Tap-Ui '^Đăng nhập$' 10 -Clickable | Out-Null } $ready 60 | Out-Null
}
function Sign-Out-Confirm {
    Start-Sleep -Milliseconds 800
    $c = @(Find-Ui '^Đăng xuất$' -Clickable)
    if ($c.Count -gt 0) { Tap-Node $c[-1] }
    Assert ([bool](Wait-Ui '^Đăng nhập$' 30 -Clickable)) 'back at the sign-in screen after sign-out'
}
function No-Codes { @(Get-UiNodes | Where-Object { $_.Label -match '\b\d{7}\b' }).Count -eq 0 }

Write-Host "E2E $RunLabel on $Serial (evidence: $out)"

Scenario '1-dang-nhap-dung-vai-tro' {
    Restart-App
    Assert (-not (Find-Ui '^Chế độ demo$')) 'no passwordless demo button on real data'
    Sign-In $Student 'Cảnh báo cao nhất|Việc ưu tiên|Không có' 'đăng nhập sinh viên'
    $nav = @(Get-UiNodes | Where-Object { $_.Y -gt 2150 -and $_.Clickable })
    Assert ($nav.Count -eq 4) "student app has 4 tabs (found $($nav.Count))"
    Assert (-not (Find-Ui 'Cần hỗ trợ')) 'no teacher tab'
    $state.sv = Login-Api $Student
    Assert ($state.sv.role -eq 'STUDENT') 'server role STUDENT'
    $dbId = Db-UserId "idnumber = '$Student'"
    Assert ([string]$state.sv.userId -eq $dbId) 'API user id = database id for this MSSV'
    Start-Sleep 1; Shot '01-sv-tong-quan'
    if ($SignInOnly) {
        Open-Tab 'tab Cá nhân' 3 '^Đăng xuất$' | Out-Null
        Tap-Ui '^Đăng xuất$' 10 | Out-Null
        Sign-Out-Confirm
    }
}

Scenario '2-sv-thay-hoc-phan-nguy-co' {
    $lh = Get-Api "/dev/students/$($state.sv.userId)/learning-health" $state.sv
    $warned = @($lh.courses | Where-Object { $_.level -in 'RED', 'YELLOW' } | Sort-Object { -[int]$_.score })
    Assert ($warned.Count -gt 0) 'raw data has a RED/YELLOW course for this account (pick another account otherwise)'
    $top = $warned[0]
    $levelVi = if ($top.level -eq 'RED') { 'Đỏ' } else { 'Vàng' }
    $w = Wait-Ui 'Cảnh báo cao nhất · mức (Đỏ|Vàng)' 20
    Assert ([bool]$w) 'overview names the highest warning'
    Assert ($w.Label -match "mức $levelVi") "level shown = raw level ($levelVi)"
    Assert ($w.Label.Contains([string]$top.courseName)) 'course shown = highest-score warned course of the raw data'
    Time-Open 'chi tiết cảnh báo' { Tap-Node $w } 'Vì sao ở mức này' | Out-Null
    $tot = Wait-Ui 'Tổng: \d+/100 điểm · mức (Đỏ|Vàng)' 10
    Assert ([bool]$tot) 'why-table total'
    $null = $tot.Label -match 'Tổng: (\d+)/100'
    Assert ([int]$Matches[1] -eq [int]$top.score) "total $($Matches[1]) = raw score $($top.score)"
    Start-Sleep 1; Shot '02-sv-vi-sao'
    Back; Assert ([bool](Wait-Ui 'Cảnh báo cao nhất' 15)) 'back on the overview'
}

Scenario '3-diem-can-dat' {
    $c = Open-Tab 'tab Điểm cần đạt' 1 'Bạn cần trung bình|đã chắc chắn|không còn khả thi|chưa có bài tính điểm'
    Assert ([bool](Find-Ui 'Tôi cần bao nhiêu điểm')) 'screen question'
    Assert ([bool](Find-Ui 'Khác LMS')) 'Khác LMS line'
    # The picker says "Học phần · <term> <name>"; the same course name can exist in two terms, so the course is found
    # in that term's rows of the raw terms data (each LMS row carries its lmsCourseId).
    $picker = Find-Ui '^Học phần · ' | Select-Object -First 1
    Assert ($picker -and $picker.Label -match '^Học phần · (HK[1-3] \d{4}-\d{4}) (.+)$') 'course picker with term and course name'
    $termKey = $Matches[1]; $shownName = $Matches[2].Trim()
    $terms = Get-Api "/dev/students/$($state.sv.userId)/terms" $state.sv
    $rows = @(@($terms.terms | Where-Object key -eq $termKey)[0].courses | Where-Object { $_.lmsCourseId -and ([string]$_.name).StartsWith($shownName) })
    Assert ($rows.Count -eq 1) "the course on screen is exactly one LMS course of $termKey ($($rows.Count) match)"
    $shown = [pscustomobject]@{ courseid = $rows[0].lmsCourseId }
    $cid = ($shown.courseid, $shown.course_id, $shown.courseId | Where-Object { $_ } | Select-Object -First 1)
    $f = Get-Api "/dev/students/$($state.sv.userId)/courses/$cid/grade-forecast" $state.sv
    $graded = @($f.items | Where-Object { $null -ne $_.scorePercent })
    $open = @($f.items | Where-Object { $null -eq $_.scorePercent })
    $sumW = ($f.items | Measure-Object weight -Sum).Sum
    Assert ([math]::Abs($sumW - 1) -lt 0.001) "raw weights sum to 1 ($sumW)"
    $contrib = 0.0; foreach ($g in $graded) { $contrib += $g.weight * $g.scorePercent }
    $remW = ($open | Measure-Object weight -Sum).Sum
    if ($c.Label -match 'Bạn cần trung bình ([\d,]+)% .*ở (\d+) bài còn lại để đạt ([\d,]+)%') {
        $uiNeed = Num $Matches[1]; $uiN = [int]$Matches[2]; $uiPass = Num $Matches[3]
        $expected = ($uiPass - $contrib) / $remW
        Assert ([math]::Abs($uiNeed - $expected) -le 0.051) "need shown $uiNeed% = recomputed $([math]::Round($expected, 2))%"
        Assert ($uiN -eq $open.Count) "remaining items shown $uiN = ungraded raw items $($open.Count)"
        Assert ([math]::Abs($uiPass - $f.passPercent) -le 0.051) 'target = pass mark of the course'
        $state.needCheck = "cần $uiNeed% ở $uiN bài (tính lại từ $($f.items.Count) mục điểm thô)"
    } else {
        $state.needCheck = 'kết luận không phải dạng "Bạn cần trung bình" (đã đạt/không khả thi): chỉ kiểm có kết luận'
    }
    Start-Sleep 1; Shot '03-sv-diem-can-dat'
}

Scenario '4-gpa-gia-dinh-roi-xoa' {
    Open-Tab 'tab GPA dự kiến' 2 'GPA hiện tại' | Out-Null
    $sim = Get-Api "/dev/students/$($state.sv.userId)/portal/gpa-simulation" $state.sv
    $course = @($sim.courses)[0]
    Assert ([bool]$course) 'raw data has a course in progress'
    $b4 = [double](@($sim.conversion | Where-Object letter -eq 'B')[0].score4)
    # Portal rule, recomputed here: an improvement course replaces its old score only when higher; otherwise the
    # course adds its credits.
    $points = [double]$sim.gpa4 * $sim.credits
    if ($course.improvement -and $course.previousScore4 -gt 0) {
        $expected = ($points - $course.previousScore4 * $course.credits + [math]::Max($b4, $course.previousScore4) * $course.credits) / $sim.credits
    } else {
        $expected = ($points + $b4 * $course.credits) / ($sim.credits + $course.credits)
    }
    $before = (Find-Ui 'GPA hiện tại' | Select-Object -First 1).Label
    Assert ($before -match '\+0,00') 'no assumption at start'
    $card = $null; $b = $null
    for ($i = 0; $i -lt 8 -and -not $b; $i++) {
        $nodes = Get-UiNodes
        $card = $nodes | Where-Object { $_.Label.StartsWith([string]$course.name) -and $_.Y -gt 300 } | Select-Object -First 1
        if ($card) { $b = $nodes | Where-Object { $_.Label -eq 'B' -and $_.Clickable -and $_.Y -gt $card.Y -and $_.Y -lt 2100 } | Sort-Object Y | Select-Object -First 1 }
        if (-not $b) { Swipe-Up 700; Start-Sleep -Milliseconds 600 }
    }
    Assert ([bool]$b) "B button of the course '$($course.name)' in 'Nếu tôi được…'"
    Tap-Node $b; Start-Sleep 1.2
    Assert ([bool](Wait-Ui '^Xóa giả định$' 10)) 'clear button after choosing B'
    Swipe-Down 3000; Start-Sleep 0.8
    $after = (Wait-Ui 'GPA hiện tại' 10).Label
    Assert ($after -match '([\d,]+) / 4 GPA hiện tại\s+([\d,]+) / 4 GPA dự kiến\s+([+-][\d,]+) Thay đổi') 'current, projected and change shown'
    $cur = Num $Matches[1]; $proj = Num $Matches[2]; $delta = Num $Matches[3]
    Assert ([math]::Abs($cur - [math]::Round([double]$sim.gpa4, 2)) -le 0.005) "current $cur = raw cumulative GPA"
    Assert ($proj -ge 0 -and $proj -le 4) "projected $proj within 0..4"
    Assert ([math]::Abs($proj - $expected) -le 0.006) "projected $proj = recomputed $([math]::Round($expected, 3))"
    Assert ([math]::Abs($delta - ($proj - $cur)) -le 0.011) 'change = projected - current'
    $state.gpaCheck = "B cho '$($course.name)': $cur → $proj (tính lại $([math]::Round($expected, 3)))"
    Start-Sleep 0.5; Shot '05-sv-gpa-chon-B'
    $x = Scroll-To '^Xóa giả định$'
    Assert ([bool]$x) 'clear button reachable'
    Tap-Node $x; Start-Sleep 1
    Assert (-not (Find-Ui '^Xóa giả định$')) 'clear button gone'
    Swipe-Down 3000; Start-Sleep 0.8
    $reset = (Wait-Ui 'GPA hiện tại' 10).Label
    Assert ($reset -match '([\d,]+) / 4 GPA hiện tại\s+([\d,]+) / 4 GPA dự kiến\s+\+0,00') 'change back to +0,00'
    Assert ((Num $Matches[1]) -eq (Num $Matches[2]) -and (Num $Matches[1]) -eq $cur) 'projected GPA back to the current GPA'
}

Scenario '5-hoc-ky' {
    $t = Get-Api "/dev/students/$($state.sv.userId)/terms" $state.sv
    $term = @($t.terms | Where-Object { $_.key -eq $t.currentTerm })[0]
    Assert ([bool]$term) 'raw data has a current term'
    $rows = @($term.courses)
    $credits = 0; foreach ($r in $rows) { if ($r.credits -is [long] -or $r.credits -is [int]) { $credits += [int]$r.credits } }
    $inProgress = @($rows | Where-Object inProgress).Count
    $chip = Wait-Ui ([regex]::Escape([string]$t.currentTerm) + ' \(hiện tại\)') 15
    Assert ([bool]$chip) "chip of the current term $($t.currentTerm)"
    $sum = Find-Ui '^\d+ học phần · \d+ tín chỉ' | Select-Object -First 1
    Assert ([bool]$sum) 'term summary line'
    Assert ($sum.Label -match '^(\d+) học phần · (\d+) tín chỉ(?: · (\d+) đang học)?') 'summary format'
    Assert ([int]$Matches[1] -eq $rows.Count) "courses $($Matches[1]) = raw rows $($rows.Count)"
    Assert ([int]$Matches[2] -eq $credits) "credits $($Matches[2]) = sum of raw rows $credits"
    if ($Matches[3]) { Assert ([int]$Matches[3] -eq $inProgress) "in progress $($Matches[3]) = raw $inProgress" }
    $state.termCheck = "$($t.currentTerm): $($rows.Count) học phần, $credits tín chỉ (cộng lại từ từng dòng)"
    Shot '04-sv-hoc-ky'
    Open-Tab 'tab Cá nhân' 3 '^Đăng xuất$' | Out-Null
    Shot '06-sv-ca-nhan'
    Tap-Ui '^Đăng xuất$' 10 | Out-Null
    Sign-Out-Confirm
}

Scenario '6-gv-sinh-vien-can-ho-tro' {
    if (-not (Find-Ui '^Đăng nhập$' -Clickable)) { Restart-App }
    Sign-In $Teacher 'sinh viên cần hỗ trợ|Không có sinh viên cần hỗ trợ' 'đăng nhập giảng viên'
    $state.gv = Login-Api $Teacher
    Assert ($state.gv.role -eq 'TEACHER') 'server role TEACHER'
    $dbId = Db-UserId "lower(username) = lower('$Teacher')"
    Assert ([string]$state.gv.userId -eq $dbId) 'API user id = database id for this username'
    Tap-Ui '^Tài khoản$' 10 -Clickable | Out-Null
    $s = Wait-Ui 'Chế độ trình chiếu' 10 -Clickable
    Assert ([bool]$s) 'presentation switch'
    if (-not $s.Checked) { Tap-Node $s; Start-Sleep 1.2; $s = Find-Ui 'Chế độ trình chiếu' -Clickable | Select-Object -First 1 }
    Assert $s.Checked 'presentation mode on'
    Back; Start-Sleep 0.5
    $sup = Get-Api "/dev/teachers/$($state.gv.userId)/support" $state.gv
    if (@($sup.students).Count -eq 0) {
        Assert ([bool](Wait-Ui 'Không có sinh viên cần hỗ trợ' 30)) 'empty support list shown when the raw data has nobody'
        Shot '07-gv-can-ho-tro'
        if ($SignInOnly) { Tap-Ui '^Tài khoản$' 10 -Clickable | Out-Null; Tap-Ui '^Đăng xuất$' 10 -Clickable | Out-Null; Sign-Out-Confirm }
        return
    }
    $sw = [Diagnostics.Stopwatch]::StartNew(); $row = $null
    while (-not $row -and $sw.Elapsed.TotalSeconds -lt 60) { $row = Find-Ui '(Đỏ|Vàng) SV \d\d' -Clickable | Select-Object -First 1; if (-not $row) { Start-Sleep -Milliseconds 400 } }
    Assert ([bool]$row) 'masked rows "SV nn"'
    Assert (No-Codes) 'no 7-digit student code on screen'
    $red = @($sup.students | Where-Object level -eq 'RED').Count; $yellow = @($sup.students | Where-Object level -eq 'YELLOW').Count
    $head = Find-Ui '^\d+ sinh viên cần hỗ trợ ở \d+ học phần' | Select-Object -First 1
    Assert ($head -and $head.Label -match '^(\d+) sinh viên cần hỗ trợ') 'headline'
    Assert ([int]$Matches[1] -eq @($sup.students).Count) "headline $($Matches[1]) = raw support rows $(@($sup.students).Count)"
    Assert ([bool](Find-Ui "Mức Đỏ $red · mức Vàng $yellow")) "level counts = raw (Đỏ $red, Vàng $yellow)"
    Start-Sleep 1; Shot '07-gv-can-ho-tro'
    $state.row = $row
    if ($SignInOnly) { Tap-Ui '^Tài khoản$' 10 -Clickable | Out-Null; Tap-Ui '^Đăng xuất$' 10 -Clickable | Out-Null; Sign-Out-Confirm }
}

Scenario '7-nhac-rieng-roi-huy' {
    Assert ([bool]$state.row) 'scenario 6 found a row'
    $q = "SELECT (SELECT count(*) FROM app.notifications) || '/' || (SELECT count(*) FROM app.teacher_notes)"
    $before = Invoke-DbScalar -Sql $q -Expect '\d+/\d+' -Target $target
    Time-Open 'chi tiết sinh viên (GV)' { Tap-Node $state.row } 'Vì sao ở mức này' | Out-Null
    Assert (No-Codes) 'detail stays masked'
    Start-Sleep 1; Shot '08-gv-chi-tiet'
    Time-Open 'mở Nhắc riêng' { Tap-Ui '^Nhắc riêng$' 10 -Clickable | Out-Null } '^Hủy$' | Out-Null
    Assert ([bool](Find-Ui 'Nhắc riêng SV \d\d')) 'composer addressed to the masked student'
    Start-Sleep 0.5; Shot '09-gv-nhac-rieng'
    Tap-Node (Find-Ui '^Hủy$' -Clickable | Select-Object -First 1); Start-Sleep 1.5
    Assert (-not (Find-Ui '^Gửi$')) 'composer closed'
    $after = Invoke-DbScalar -Sql $q -Expect '\d+/\d+' -Target $target
    Assert ($before -eq $after) "no new notification or note (before $before, after $after)"
    Back; Start-Sleep 1
    Open-Tab 'tab Dự báo qua môn' 1 'Chắc qua|An toàn|Cần cố gắng|Nguy cơ cao|Không còn khả thi|Chưa có điểm' | Out-Null
    Assert (No-Codes) 'forecast stays masked'
    $tc = Get-ApiList "/dev/teachers/$($state.gv.userId)/courses" $state.gv
    Assert ($tc.Count -ge 1) 'teacher has courses in the raw data'
    $first = @($tc | Sort-Object { if ($_.current_term) { 0 } else { 1 } })[0]
    $cid = ($first.courseid, $first.course_id, $first.id | Where-Object { $_ } | Select-Object -First 1)
    $fc = Get-Api "/dev/teachers/$($state.gv.userId)/courses/$cid/grade-forecast" $state.gv
    $bad = @($fc.students | Where-Object { [int]$_.gradedCount -eq 0 -and $_.band -ne 'NO_DATA' }).Count
    Assert ($bad -eq 0) "every student with no graded item is 'Chưa có điểm' ($bad are not)"
    $labels = @{ NOT_FEASIBLE = 'Không còn khả thi'; HIGH_RISK = 'Nguy cơ cao'; EFFORT = 'Cần cố gắng'; SAFE = 'An toàn'; SURE_PASS = 'Đã chắc qua'; NO_DATA = 'Chưa có điểm' }
    $checked = @()
    foreach ($g in @($fc.students | Group-Object band)) {
        $chip = "$($labels[$g.Name]) ($($g.Count))"
        Assert ([bool](Find-Ui ('^' + [regex]::Escape($chip) + '$'))) "chip '$chip' = raw band count"
        $checked += $chip
    }
    $state.forecastCheck = ($checked -join ', ')
    Start-Sleep 1; Shot '10-gv-du-bao'
    Tap-Ui '^Tài khoản$' 10 -Clickable | Out-Null
    Tap-Ui '^Đăng xuất$' 10 -Clickable | Out-Null
    Sign-Out-Confirm
}

$all = '1-dang-nhap-dung-vai-tro', '2-sv-thay-hoc-phan-nguy-co', '3-diem-can-dat', '4-gpa-gia-dinh-roi-xoa', '5-hoc-ky',
    '6-gv-sinh-vien-can-ho-tro', '7-nhac-rieng-roi-huy'
foreach ($id in $all) { if (-not $results.Contains($id)) { $results[$id] = 'NOT_RUN' } }
$meta.endedAt = (Get-Date).ToString('s')
$summary = [ordered]@{
    meta = $meta; results = $results; failures = $notes; retries = @($script:retries)
    checks = [ordered]@{ target = $state.needCheck; gpa = $state.gpaCheck; term = $state.termCheck; forecast = $state.forecastCheck }
    screenshots = $(if ($Screens) { $shots } else { $null })
    timingsMs = @($timings | ForEach-Object { [ordered]@{ screen = $_.Screen; ms = $_.Ms } })
}
$summary | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $out 'result.json') -Encoding utf8
Write-Host ''
$results.GetEnumerator() | ForEach-Object { Write-Host ("  {0,-30} {1}" -f $_.Key, $_.Value) }
$timings | ForEach-Object { Write-Host ("  {0,-30} {1,6} ms" -f $_.Screen, $_.Ms) }
if ($script:retries.Count) { Write-Host "  Chạm/gõ lại: $($script:retries -join '; ')" -ForegroundColor Yellow }
$passed = @($results.Values | Where-Object { $_ -eq 'PASS' }).Count
$expectedPass = if ($SignInOnly) { 2 } else { 7 }
Write-Host ("E2E {0}: {1}/$expectedPass PASS. APK {2}, app commit {3}, runner {4}{5}. Result: {6}" -f $RunLabel, $passed,
    "$($meta.apkSha256OnDevice)".Substring(0, [math]::Min(12, "$($meta.apkSha256OnDevice)".Length)), $meta.appCommit, $meta.runnerCommit,
    $(if ($meta.runnerDirty) { '+changes' } else { '' }), (Join-Path $out 'result.json'))
exit $(if ($passed -eq $expectedPass) { 0 } else { 1 })
