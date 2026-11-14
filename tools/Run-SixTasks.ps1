[CmdletBinding()]
param(
    [string]$Serial = 'emulator-5554',
    [string]$RunLabel = ('sau-viec-' + (Get-Date -Format 'yyyyMMdd-HHmmss')),
    # Also run the tasks for one student and one teacher OUTSIDE the AUTH_REAL demo block (DEMO_MODE accounts file).
    [switch]$IncludeOthers,
    # Find (through the API, up to N accounts of the local accounts file) a student whose current-term LMS course already
    # has graded AND ungraded items, and run the student tasks for that student only, task 2 on that course: the formula
    # is then checked with real graded scores, not only the "nothing graded yet" case.
    [int]$GradedTargetScan = 0,
    [string]$Api = 'http://127.0.0.1:8081/api/v1'
)
$ErrorActionPreference = 'Stop'
# "6 việc" of the user test (BAO_CAO_CAI_TIEN_HOI_DONG), done on the emulator through the real UI along the designed paths:
#   1 học phần nào đang nguy cơ và vì sao (0 bấm)      2 điểm cần đạt của một học phần (2 bấm: GPA dự kiến › học phần)
#   3 GPA nếu được B rồi xóa giả định (3 bấm)            4 đủ học phần của học kỳ hiện tại (1 bấm)
#   5 GV: ai cần giúp và vì sao (0 bấm)                  6 GV: soạn nhắc riêng cho một em, không gửi (2 bấm)
# For each task: real taps and scrolls counted, time from the first action to the answer on screen (upper bound, resolution
# ~2.3 s = one uiautomator dump), the answer text read from the screen, a screenshot, and a check against an independent
# source (database / raw API data recomputed here). This is an agent run, NOT a usability test with people: it shows that
# the answer exists, is correct and how many steps it takes; it cannot show where a new user would hesitate.
# Output (real data, outside Git): D:\DLU-LMS\RealData\sau-viec\<RunLabel>\ (result.json, ket-qua.md, screenshots).
if (-not $env:DLU_TEST_PASSWORD) { throw 'DLU_TEST_PASSWORD is not set in this process.' }
$script:Serial = $Serial
. (Join-Path $PSScriptRoot 'e2e\AdbUi.ps1')
. (Join-Path $PSScriptRoot 'e2e\DbCheck.ps1')
$root = Split-Path $PSScriptRoot
$package = 'com.example.lms_mobile_app'
$out = Join-Path 'D:\DLU-LMS\RealData\sau-viec' $RunLabel
if (Test-Path -LiteralPath $out) { throw "Folder exists: $out" }
New-Item -ItemType Directory -Force $out | Out-Null
$target = Get-DbTarget
$null = Assert-DbTarget $target
$rows = [Collections.Generic.List[object]]::new()
$script:taps = 0; $script:scrolls = 0; $script:lastShot = $null

function Assert([bool]$c, [string]$w) { if (-not $c) { throw "ASSERT: $w" } }
function Num([string]$s) { [double]::Parse(($s -replace '\.', '' -replace ',', '.'), [Globalization.CultureInfo]::InvariantCulture) }
function Mask([string]$s) { ($s -replace '\b\d{7}\b', '#######').Trim() }
function T([object]$node) { $script:taps++; Tap-Node $node }
function Up([int]$d = 700) { $script:scrolls++; Swipe-Up $d; Start-Sleep -Milliseconds 600 }
function Nav([int]$i) { (Get-UiNodes | Where-Object { $_.Y -gt 2150 -and $_.Clickable } | Sort-Object X)[$i] }
function Wait-For([string]$p, [int]$s = 60) { $n = Wait-Ui $p $s; if (-not $n) { throw "TIMEOUT: $p" }; $n }
function Login-Api([string]$l) {
    Invoke-RestMethod "$Api/auth/login" -Method Post -ContentType 'application/json; charset=utf-8' -TimeoutSec 30 `
        -Body (@{ login = $l; password = $env:DLU_TEST_PASSWORD } | ConvertTo-Json -Compress)
}
function Get-Api([string]$p, $s) { Invoke-RestMethod "$Api$p" -Headers @{ Authorization = "Bearer $($s.token)" } -TimeoutSec 60 }
function Shot([string]$name) {
    $p = Join-Path $out "$name.png"; Save-Screen $p
    $h = (Get-FileHash -LiteralPath $p).Hash
    if ($h -eq $script:lastShot -or -not (Test-ScreenDrawn $p)) { throw "SCREENSHOT_BAD: $name (stale or blank)" }
    $script:lastShot = $h; return $p
}
function Restart-App {
    Adb-Ok shell am force-stop $package | Out-Null
    Adb-Ok shell monkey -p $package -c android.intent.category.LAUNCHER 1 | Out-Null
    $null = Wait-For '^Đăng nhập$' 40
}
function Sign-In([string]$login) {
    $ed = @(Get-UiNodes | Where-Object Editable); Assert ($ed.Count -ge 2) 'sign-in fields'
    $ok = $false
    for ($i = 1; $i -le 3 -and -not $ok; $i++) {
        Tap-Node $ed[0]; Start-Sleep -Milliseconds 500; Clear-Field; Send-Text $login; Start-Sleep -Milliseconds 400
        $ed = @(Get-UiNodes | Where-Object Editable); $ok = ($ed[0].Label -replace '^.*\| ', '').Trim() -eq $login
    }
    Assert $ok 'login typed'
    Tap-Node $ed[1]; Start-Sleep -Milliseconds 300; Clear-Field; Send-Text $env:DLU_TEST_PASSWORD; Hide-Keyboard
    Start-Sleep -Milliseconds 600
    # A task that starts at sign-in is timed from this tap (typing through ADB is slow and is not the user's time).
    $script:swLogin = [Diagnostics.Stopwatch]::StartNew()
    Tap-Ui '^Đăng nhập$' 10 -Clickable | Out-Null
}
function Sign-Out([switch]$Teacher) {
    if ($Teacher) { Tap-Ui '^Tài khoản$' 10 -Clickable | Out-Null } else { Tap-Node (Nav 3); $null = Wait-For '^Đăng xuất$' 20 }
    Tap-Ui '^Đăng xuất$' 10 -Clickable | Out-Null
    Start-Sleep -Milliseconds 800
    $c = @(Find-Ui '^Đăng xuất$' -Clickable); if ($c.Count) { Tap-Node $c[-1] }
    $null = Wait-For '^Đăng nhập$' 30
}
function Task([string]$who, [int]$n, [string]$what, [int]$designed, [scriptblock]$body) {
    $script:taps = 0; $script:scrolls = 0
    $r = [ordered]@{ account = $who; task = $n; what = $what; designedTaps = $designed; status = $null; taps = $null; scrolls = $null
        ms = $null; answer = $null; check = $null; screenshot = $null }
    Write-Host "[$who] việc $n - $what" -ForegroundColor Cyan
    try {
        $res = & $body
        $r.status = $res.status; $r.ms = $res.ms; $r.answer = Mask $res.answer; $r.check = $res.check; $r.screenshot = $res.shot
        $r.taps = $script:taps; $r.scrolls = $script:scrolls
        Write-Host ("  {0} · {1} bấm (thiết kế {2}) · {3} cuộn · {4} ms" -f $r.status, $r.taps, $designed, $r.scrolls, $r.ms) -ForegroundColor Green
    } catch {
        $r.status = 'KHÔNG ĐẠT'; $r.check = $_.Exception.Message; $r.taps = $script:taps; $r.scrolls = $script:scrolls
        Write-Host "  KHÔNG ĐẠT: $($_.Exception.Message)" -ForegroundColor Red
        try { Save-Screen (Join-Path $out "$who-viec$n-loi.png") } catch { }
    }
    $rows.Add([pscustomobject]$r)
}

# ---------------------------------------------------------------- accounts (local config, logins never printed)
$cfg = [IO.File]::ReadAllText((Join-Path $root '.local\backend.json')) | ConvertFrom-Json
$portalDir = 'D:\DLU-LMS\RealData\portal'
$withTranscript = @(Get-ChildItem $portalDir -Filter '*_bangdiem.csv' | ForEach-Object { $_.Name.Substring(0, 7) })
$students = @(); $i = 0
foreach ($u in @($cfg.AUTH_REAL.users | Where-Object role -eq 'STUDENT')) {
    if ($withTranscript -contains [string]$u.login) { $students += [pscustomobject]@{ alias = 'SV-' + [char](65 + $i); login = [string]$u.login } }
    $i++
}
$teachers = @(@($cfg.AUTH_REAL.users | Where-Object role -eq 'TEACHER') | Select-Object -First 1 | ForEach-Object { [pscustomobject]@{ alias = 'GV-A'; login = [string]$_.login } })
if ($IncludeOthers) {
    $demo = @($cfg.AUTH_REAL.users | ForEach-Object { ([string]$_.login).ToLower() })
    $dbn = (([string]$cfg.DB_URL) -split '/')[-1] -replace '\?.*', ''
    $acc = @(([IO.File]::ReadAllText((Join-Path $root ".local\demo-accounts-$dbn.json")) | ConvertFrom-Json).accounts | Where-Object { $demo -notcontains ([string]$_.login).ToLower() })
    $sv = @($acc | Where-Object role -eq 'STUDENT'); $gv = @($acc | Where-Object role -eq 'TEACHER')
    $students += [pscustomobject]@{ alias = 'SV-ngoài-nhóm'; login = [string]$sv[[int]($sv.Count / 2)].login }
    $teachers += [pscustomobject]@{ alias = 'GV-ngoài-nhóm'; login = [string]$gv[-1].login }
    $acc = $null
}
if ($GradedTargetScan -gt 0) {
    $demo = @($cfg.AUTH_REAL.users | ForEach-Object { ([string]$_.login).ToLower() })
    $dbn = (([string]$cfg.DB_URL) -split '/')[-1] -replace '\?.*', ''
    $acc = @(([IO.File]::ReadAllText((Join-Path $root ".local\demo-accounts-$dbn.json")) | ConvertFrom-Json).accounts |
        Where-Object { $_.role -eq 'STUDENT' -and $demo -notcontains ([string]$_.login).ToLower() })
    $students = @(); $teachers = @(); $scanned = 0; $sw = [Diagnostics.Stopwatch]::StartNew()
    foreach ($a in $acc) {
        if ($scanned -ge $GradedTargetScan -or $students.Count) { break }
        $scanned++
        try {
            $ss = Login-Api ([string]$a.login); $t = Get-Api "/dev/students/$($ss.userId)/terms" $ss
            $term = @($t.terms | Where-Object key -eq $t.currentTerm)[0]
            foreach ($c in @($term.courses | Where-Object { $_.lmsCourseId })) {
                $f = Get-Api "/dev/students/$($ss.userId)/courses/$($c.lmsCourseId)/grade-forecast" $ss
                # At least one graded item with a score above 0 (so Σ weight × score is not 0) and at least one open item.
                $gr = @($f.items | Where-Object { $null -ne $_.scorePercent -and $_.scorePercent -gt 0 -and $_.weight -gt 0 }).Count; $op = @($f.items | Where-Object { $null -eq $_.scorePercent }).Count
                if ($gr -ge 1 -and $op -ge 1) { $students = @([pscustomobject]@{ alias = 'SV-có-điểm'; login = [string]$a.login; course = [string]$c.name }); break }
            }
        } catch { }
    }
    Write-Host ("Quét {0} tài khoản SV trong {1:N0} s: {2}" -f $scanned, $sw.Elapsed.TotalSeconds, $(if ($students.Count) { 'đã tìm được 1 em có học phần đã chấm một phần' } else { 'không tìm được' }))
    if (-not $students.Count) { $cfg = $null; throw 'NO_GRADED_TARGET: no student with a partly graded current-term course in the scanned accounts' }
    $acc = $null
}
$cfg = $null
$apkSha = (((Adb-Ok shell sha256sum ((((Adb-Ok shell pm path $package) -join '') -replace '^package:', '').Trim())) -join '') -split '\s+')[0]
Write-Host "6 việc trên $Serial, APK $($apkSha.Substring(0,12)), CSDL $($target.Database); kết quả: $out"

# ---------------------------------------------------------------- student tasks
foreach ($s in $students) {
    $who = $s.alias
    Restart-App
    $sess = Login-Api $s.login
    Sign-In $s.login
    Task $who 1 'Học phần nào đang nguy cơ và vì sao' 0 {
        $n = Wait-For 'Cảnh báo cao nhất · mức (Đỏ|Vàng)|Tất cả học phần đang ở mức Xanh|Chưa có học phần nào'
        $ms = [int]$script:swLogin.Elapsed.TotalMilliseconds
        $lh =Get-Api "/dev/students/$($sess.userId)/learning-health" $sess
        $warned = @($lh.courses | Where-Object { $_.level -in 'RED', 'YELLOW' } | Sort-Object { -[int]$_.score })
        if ($warned) {
            $top = $warned[0]; $lv = if ($top.level -eq 'RED') { 'Đỏ' } else { 'Vàng' }
            Assert ($n.Label -match "mức $lv" -and $n.Label.Contains([string]$top.courseName)) 'top warning = raw data'
            $check = "đúng: học phần mức $lv điểm theo dõi cao nhất trong dữ liệu ($($top.score)/100)"
        } else {
            Assert ($n.Label -match 'Xanh|Chưa có') 'no warning when the raw data has none'
            $check = "đúng: dữ liệu không có học phần Đỏ/Vàng ($(@($lh.courses).Count) học phần Xanh)"
        }
        @{ status = 'ĐẠT'; ms = $ms; answer = $n.Label; check = $check; shot = (Shot "$who-viec1") }
    }
    # Việc 4 before 2 and 3: 1 tap from the overview.
    Task $who 4 'Đủ học phần của học kỳ hiện tại' 1 {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        T (Nav 2)
        $chip = Wait-For 'HK[1-3] \d{4}-\d{4} \(hiện tại\)|Chưa có học phần nào'
        # Without a Portal transcript the summary shares one node with the note above it: no ^ anchor.
        $sum = Wait-For '\d+ học phần · \d+ tín chỉ' 20
        $ms = [int]$sw.Elapsed.TotalMilliseconds
        $t = Get-Api "/dev/students/$($sess.userId)/terms" $sess
        $term = @($t.terms | Where-Object key -eq $t.currentTerm)[0]
        $courses = @($term.courses); $cr = 0; foreach ($c in $courses) { if ($c.credits -is [long] -or $c.credits -is [int]) { $cr += [int]$c.credits } }
        Assert ($chip.Label -like "$($t.currentTerm)*") 'current term = raw'
        Assert ($sum.Label -match '(\d+) học phần · (\d+) tín chỉ(?: · \d+ đang học)?') 'summary'
        $sumText = $Matches[0]
        Assert ([int]$Matches[1] -eq $courses.Count -and [int]$Matches[2] -eq $cr) "summary = raw rows ($($courses.Count) học phần, $cr tín chỉ)"
        $names = ($courses | ForEach-Object { "$(if ($_.code) { "$($_.code) " })$($_.name) [$($_.source)]" }) -join '; '
        @{ status = 'ĐẠT'; ms = $ms; answer = "$($chip.Label) — $sumText — $names"; check = "đúng: số học phần và tín chỉ cộng lại từ dữ liệu gốc"; shot = (Shot "$who-viec4") }
    }
    Tap-Node (Nav 0); $null = Wait-For 'Hôm nay tôi cần làm gì' 20
    Task $who 2 'Cần bao nhiêu điểm ở các bài còn lại của một học phần' 2 {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        T (Nav 2)
        $null = Wait-For '\d+ học phần · \d+ tín chỉ'
        # The course at risk if there is one, else the first course with an LMS class.
        $row = $null
        for ($k = 0; $k -lt 4 -and -not $row; $k++) {
            $nodes = Get-UiNodes | Where-Object { $_.Clickable -and $_.Y -gt 300 -and $_.Y -lt 2100 }
            if ($s.course) { $row = @($nodes | Where-Object { $_.Label.Contains($s.course) })[0] }
            elseif (-not $row) { $row = @($nodes | Where-Object { $_.Label -match 'Mức (Đỏ|Vàng)' })[0] }
            if (-not $row -and -not $s.course) { $row = @($nodes | Where-Object { $_.Label -match 'Có lớp trên LMS|Chỉ có trên LMS' -and $_.Label -notmatch 'chưa có điểm trong dữ liệu' })[0] }
            if (-not $row) { Up 600 }
        }
        Assert ([bool]$row) 'a course row with an LMS class'
        T $row
        $c = Wait-For 'Bạn cần trung bình|đã chắc chắn|không còn khả thi|chưa có bài tính điểm'
        $ms = [int]$sw.Elapsed.TotalMilliseconds
        $picker = Find-Ui '^Học phần · ' | Select-Object -First 1
        Assert ($picker.Label -match '^Học phần · (HK[1-3] \d{4}-\d{4}) (.+)$') 'course picker'
        $tk = $Matches[1]; $nm = $Matches[2].Trim()
        $t = Get-Api "/dev/students/$($sess.userId)/terms" $sess
        $r = @(@($t.terms | Where-Object key -eq $tk)[0].courses | Where-Object { $_.lmsCourseId -and ([string]$_.name).StartsWith($nm) })
        Assert ($r.Count -eq 1) 'course found in the raw term rows'
        $f = Get-Api "/dev/students/$($sess.userId)/courses/$($r[0].lmsCourseId)/grade-forecast" $sess
        $graded = @($f.items | Where-Object { $null -ne $_.scorePercent }); $open = @($f.items | Where-Object { $null -eq $_.scorePercent })
        $contrib = 0.0; foreach ($g in $graded) { $contrib += $g.weight * $g.scorePercent }
        $remW = ($open | Measure-Object weight -Sum).Sum
        if ($c.Label -match 'Bạn cần trung bình ([\d,]+)% .*ở (\d+) bài còn lại để đạt ([\d,]+)%') {
            $exp = ((Num $Matches[3]) - $contrib) / $remW
            Assert ([math]::Abs((Num $Matches[1]) - $exp) -le 0.051) "need = recomputed $([math]::Round($exp, 2))"
            Assert ([int]$Matches[2] -eq $open.Count) 'remaining items'
            $check = "đúng: tính lại ($([math]::Round((Num $Matches[3]),1)) − $([math]::Round($contrib,2))) ÷ $([math]::Round($remW,3)) = $([math]::Round($exp,2))% từ $($f.items.Count) mục điểm gốc ($($graded.Count) đã chấm)"
        } else { $check = 'kết luận dạng đã đạt / không còn khả thi: chỉ kiểm có kết luận' }
        @{ status = 'ĐẠT'; ms = $ms; answer = "$nm ($tk): $($c.Label)"; check = $check; shot = (Shot "$who-viec2") }
    }
    Tap-Node (Nav 0); $null = Wait-For 'Hôm nay tôi cần làm gì' 20
    $simOk = $true
    try { $sim = Get-Api "/dev/students/$($sess.userId)/portal/gpa-simulation" $sess } catch { $simOk = $false }
    if (-not $simOk -or -not @($sim.courses).Count) {
        $rows.Add([pscustomobject][ordered]@{ account = $who; task = 3; what = 'GPA nếu được B rồi xóa giả định'; designedTaps = 3
            status = 'KHÔNG ÁP DỤNG'; taps = 0; scrolls = 0; ms = $null; answer = $null
            check = 'tài khoản chưa có bảng điểm Portal trong dữ liệu (chỉ thành viên nhóm có tệp bảng điểm)'; screenshot = $null })
        Write-Host "[$who] việc 3 - KHÔNG ÁP DỤNG (chưa có bảng điểm Portal)" -ForegroundColor Yellow
    } else {
        Task $who 3 'GPA nếu được B rồi xóa giả định' 3 {
            $sw = [Diagnostics.Stopwatch]::StartNew()
            T (Nav 2)
            $before = (Wait-For 'GPA hiện tại').Label
            $course = @($sim.courses)[0]; $b4 = [double](@($sim.conversion | Where-Object letter -eq 'B')[0].score4)
            $pts = [double]$sim.gpa4 * $sim.credits
            $exp = if ($course.improvement -and $course.previousScore4 -gt 0) { ($pts - $course.previousScore4 * $course.credits + [math]::Max($b4, $course.previousScore4) * $course.credits) / $sim.credits } else { ($pts + $b4 * $course.credits) / ($sim.credits + $course.credits) }
            $b = $null
            for ($k = 0; $k -lt 8 -and -not $b; $k++) {
                $nodes = Get-UiNodes
                $card = $nodes | Where-Object { $_.Label.StartsWith([string]$course.name) -and $_.Y -gt 300 } | Select-Object -First 1
                if ($card) { $b = $nodes | Where-Object { $_.Label -eq 'B' -and $_.Clickable -and $_.Y -gt $card.Y -and $_.Y -lt 2100 } | Sort-Object Y | Select-Object -First 1 }
                if (-not $b) { Up 700 }
            }
            Assert ([bool]$b) 'B of the course'
            T $b
            $x = Wait-For '^Xóa giả định$' 10
            $ms = [int]$sw.Elapsed.TotalMilliseconds
            $script:scrolls++; Swipe-Down 3000; Start-Sleep 0.8
            $after = (Wait-For 'GPA hiện tại').Label
            Assert ($after -match '([\d,]+) / 4 GPA hiện tại\s+([\d,]+) / 4 GPA dự kiến\s+([+-][\d,]+) Thay đổi') 'values'
            $cur = Num $Matches[1]; $proj = Num $Matches[2]; $d = $Matches[3]; $curText = $Matches[1]; $projText = $Matches[2]
            Assert ([math]::Abs($proj - $exp) -le 0.006 -and $proj -ge 0 -and $proj -le 4) "projected = recomputed $([math]::Round($exp,3))"
            $shot = Shot "$who-viec3"
            $x = $null; for ($k = 0; $k -lt 8 -and -not $x; $k++) { $x = Find-Ui '^Xóa giả định$' | Where-Object { $_.Y -gt 250 -and $_.Y -lt 2150 } | Select-Object -First 1; if (-not $x) { Up 700 } }
            Assert ([bool]$x) 'clear button'
            T $x; Start-Sleep 1
            $script:scrolls++; Swipe-Down 3000; Start-Sleep 0.8
            $reset = (Wait-For 'GPA hiện tại').Label
            Assert ($reset -match '([\d,]+) / 4 GPA hiện tại\s+([\d,]+) / 4 GPA dự kiến\s+\+0,00') 'change back to +0,00'
            Assert ((Num $Matches[1]) -eq $cur -and (Num $Matches[2]) -eq $cur) 'projected back to the current GPA'
            @{ status = 'ĐẠT'; ms = $ms; shot = $shot
               answer = "B cho '$($course.name)' ($($course.credits) tín chỉ$(if ($course.improvement) { ", học cải thiện, điểm cũ $($course.previousScore4)" })): GPA $curText → $projText / 4 ($d); Xóa giả định → về $curText / 4"
               check = "đúng: tính lại theo cách Portal = $([math]::Round($exp,3)), trong 0–4; xóa thì khôi phục" }
        }
    }
    Tap-Node (Nav 0); $null = Wait-For 'Hôm nay tôi cần làm gì' 20
    Sign-Out
}

# ---------------------------------------------------------------- teacher tasks
foreach ($g in $teachers) {
    $who = $g.alias
    if (-not (Find-Ui '^Đăng nhập$' -Clickable)) { Restart-App }
    $sess = Login-Api $g.login
    Sign-In $g.login
    $head = Wait-For '^\d+ sinh viên cần hỗ trợ ở \d+ học phần|Không có sinh viên cần hỗ trợ'
    $loginMs = [int]$script:swLogin.Elapsed.TotalMilliseconds
    # Setup, not counted: presentation mode on before reading or capturing anything.
    Tap-Ui '^Tài khoản$' 10 -Clickable | Out-Null
    $p = Wait-For 'Chế độ trình chiếu' 10
    if (-not $p.Checked) { Tap-Node $p; Start-Sleep 1.2 }
    Assert ((Find-Ui 'Chế độ trình chiếu' -Clickable | Select-Object -First 1).Checked) 'presentation mode on'
    Back; Start-Sleep 0.8
    $sup = Get-Api "/dev/teachers/$($sess.userId)/support" $sess
    Task $who 5 'Ai cần giúp và vì sao' 0 {
        $h = Wait-For '^\d+ sinh viên cần hỗ trợ ở \d+ học phần|Không có sinh viên cần hỗ trợ'
        $levels = Find-Ui '^Mức Đỏ \d+ · mức Vàng \d+' | Select-Object -First 1
        $first = $null; $sw2 = [Diagnostics.Stopwatch]::StartNew()
        while (-not $first -and $sw2.Elapsed.TotalSeconds -lt 30 -and @($sup.students).Count) { $first = Find-Ui '(Đỏ|Vàng) SV \d+' -Clickable | Select-Object -First 1; if (-not $first) { Start-Sleep -Milliseconds 400 } }
        Assert (@(Get-UiNodes | Where-Object { $_.Label -match '\b\d{7}\b' }).Count -eq 0) 'no student code on screen'
        $red = @($sup.students | Where-Object level -eq 'RED').Count; $yel = @($sup.students | Where-Object level -eq 'YELLOW').Count
        if (@($sup.students).Count) {
            Assert ($h.Label -match '^(\d+) sinh viên' -and [int]$Matches[1] -eq @($sup.students).Count) 'count = raw'
            Assert ($levels.Label -eq "Mức Đỏ $red · mức Vàng $yel") 'levels = raw'
        }
        @{ status = 'ĐẠT'; ms = $loginMs; shot = (Shot "$who-viec5")
           answer = "$($h.Label) · $($levels.Label) · đầu danh sách: $(if ($first) { $first.Label } else { '(trống)' })"
           check = "đúng: $(@($sup.students).Count) dòng trong dữ liệu gốc (Đỏ $red, Vàng $yel); không có MSSV trên màn" }
    }
    if (@($sup.students).Count) {
        Task $who 6 'Soạn nhắc riêng cho một em (không gửi)' 2 {
            $q = "SELECT (SELECT count(*) FROM app.notifications) || '/' || (SELECT count(*) FROM app.teacher_notes)"
            $before = Invoke-DbScalar -Sql $q -Expect '\d+/\d+' -Target $target
            $sw = [Diagnostics.Stopwatch]::StartNew()
            T (Find-Ui '(Đỏ|Vàng) SV \d+' -Clickable | Select-Object -First 1)
            T (Wait-For '^Nhắc riêng$' 30)
            $null = Wait-For '^Hủy$' 30
            $ms = [int]$sw.Elapsed.TotalMilliseconds
            $title = (Find-Ui '^Nhắc riêng SV \d+' | Select-Object -First 1).Label
            $fields = @(Get-UiNodes | Where-Object Editable | ForEach-Object { $_.Label -replace '^.*\| ', '' })
            $shot = Shot "$who-viec6"
            Tap-Node (Find-Ui '^Hủy$' -Clickable | Select-Object -First 1); Start-Sleep 1.5
            Assert (-not (Find-Ui '^Gửi$')) 'composer closed'
            $after = Invoke-DbScalar -Sql $q -Expect '\d+/\d+' -Target $target
            Assert ($before -eq $after) "no new reminder or note ($before → $after)"
            Back; Start-Sleep 1
            @{ status = 'ĐẠT'; ms = $ms; shot = $shot
               answer = "$title — tiêu đề: $($fields[0]) — nội dung: $($fields[1])"
               check = "đúng: bấm Hủy, số dòng nhắc/ghi chú trong DB không đổi ($before)" }
        }
    }
    Sign-Out -Teacher
}

# ---------------------------------------------------------------- report
$rows | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $out 'result.json') -Encoding utf8
$md = @("# 6 việc trên máy ảo — $RunLabel", '', "APK $apkSha · CSDL $($target.Database) · máy ảo $Serial · $(Get-Date -Format s)", '',
    '| Tài khoản | Việc | Kết quả | Bấm (thiết kế) | Cuộn | Thời gian (ms, cận trên) | Trên màn | Đối chiếu |', '|---|---|---|---|---|---:|---|---|')
foreach ($r in $rows) { $md += "| $($r.account) | $($r.task). $($r.what) | $($r.status) | $($r.taps) ($($r.designedTaps)) | $($r.scrolls) | $($r.ms) | $(($r.answer -replace '\|', '/')) | $($r.check) |" }
$md | Set-Content -LiteralPath (Join-Path $out 'ket-qua.md') -Encoding utf8
$ok = @($rows | Where-Object status -eq 'ĐẠT').Count; $na = @($rows | Where-Object status -eq 'KHÔNG ÁP DỤNG').Count
Write-Host ("6 việc: {0} ĐẠT, {1} KHÔNG ĐẠT, {2} KHÔNG ÁP DỤNG. Bảng: {3}" -f $ok, ($rows.Count - $ok - $na), $na, (Join-Path $out 'ket-qua.md'))
exit $(if ($ok + $na -eq $rows.Count) { 0 } else { 1 })
