[CmdletBinding()]
param(
    [string]$ExpectedDir = 'D:\DLU-LMS\RealData\doi-chieu-20-11',
    [string]$Api = 'http://127.0.0.1:8081/api/v1',
    [int]$TeacherIndex = 1,
    # Phase: Write (tạo dữ liệu thử + kiểm gửi lặp/xung đột, lưu trạng thái) | Verify (sau khi khởi động lại backend).
    [ValidateSet('Write', 'Verify')][string]$Phase = 'Write',
    [string]$StateFile = 'D:\DLU-LMS\RealData\e2e\attendance-api-state.json'
)
$ErrorActionPreference = 'Stop'
# 21/11 — kiểm điểm danh qua HTTP thật (transaction thật của Spring) trên backend -AttendanceTestData:
#  W1 hai yêu cầu tạo buổi CÙNG requestId gửi đồng thời → đúng một buổi
#  W2 lưu với version cũ (thiết bị thứ hai) → 409 VERSION_CONFLICT, dữ liệu không đổi
#  W3 lưu hai lần cùng requestId → lần hai replay, version không tăng
#  W4 chốt khi còn chưa ghi nhận không có xác nhận → 409 UNMARKED_REMAINING
#  W5 GV khác (không dạy lớp) đọc/ghi buổi → 403; SV gọi API GV → 403
#  V1 (sau khi khởi động lại backend) buổi, version, trạng thái từng SV đọc lại y nguyên
if ([string]::IsNullOrEmpty($env:DLU_TEST_PASSWORD)) { throw 'DLU_TEST_PASSWORD chưa đặt.' }
$files = @(Get-ChildItem -LiteralPath $ExpectedDir -Filter 'gv-*-courses.json' | Sort-Object Name)
function Login([string]$l) { Invoke-RestMethod "$Api/auth/login" -Method Post -ContentType 'application/json' -Body (@{ login = $l; password = $env:DLU_TEST_PASSWORD } | ConvertTo-Json) }
function Call([string]$m, [string]$path, $s, $body = $null) {
    $p = @{ Method = $m; Uri = "$Api$path"; Headers = @{ Authorization = "Bearer $($s.token)" }; SkipHttpErrorCheck = $true; TimeoutSec = 60 }
    if ($body) { $p.ContentType = 'application/json'; $p.Body = ($body | ConvertTo-Json -Depth 5 -Compress) }
    $r = Invoke-WebRequest @p
    [pscustomobject]@{ status = [int]$r.StatusCode; json = $(if ($r.Content) { $r.Content | ConvertFrom-Json } else { $null }) }
}
$res = [ordered]@{}
function Check([string]$id, [bool]$ok, [string]$what) { $res[$id] = if ($ok) { 'PASS' } else { 'FAIL' }; Write-Host ("[{0}] {1} {2}" -f $id, $res[$id], $what) -ForegroundColor $(if ($ok) { 'Green' } else { 'Red' }) }
$login = $files[$TeacherIndex - 1].Name -replace '^gv-(.+)-courses\.json$', '$1'
$gv = Login $login
$t = $gv.userId

if ($Phase -eq 'Write') {
    $cls = @((Call GET "/dev/teachers/$t/classes?limit=100" $gv).json.items | Where-Object { $_.dataScope -eq 'DAY_DU' -and $_.studentCount -ge 5 -and $_.studentCount -le 200 })[0]
    $c = $cls.courseId
    $before = @((Call GET "/dev/teachers/$t/classes/$c/attendance" $gv).json.app.sessions).Count
    $rid = [guid]::NewGuid().ToString()
    $body = @{ requestId = $rid; date = (Get-Date -Format 'yyyy-MM-dd'); title = 'API' }
    $jobs = 1..2 | ForEach-Object {
        Start-ThreadJob -ArgumentList $Api, $t, $c, $gv.token, ($body | ConvertTo-Json -Compress) -ScriptBlock {
            param($a, $t, $c, $tok, $b)
            [int](Invoke-WebRequest -Method Post -Uri "$a/dev/teachers/$t/classes/$c/attendance/sessions" -Headers @{ Authorization = "Bearer $tok" } -ContentType 'application/json' -Body $b -SkipHttpErrorCheck).StatusCode
        }
    }
    $codes = $jobs | Wait-Job | Receive-Job
    $again = Call POST "/dev/teachers/$t/classes/$c/attendance/sessions" $gv $body
    $after = @((Call GET "/dev/teachers/$t/classes/$c/attendance" $gv).json.app.sessions)
    Check 'W1' (($after.Count -eq $before + 1) -and $again.status -eq 200 -and $again.json.replayed) "tạo đồng thời cùng requestId → 1 buổi (mã HTTP: $($codes -join ','); gửi lại: replay)"
    $sid = $again.json.sessionId
    $page = (Call GET "/dev/teachers/$t/attendance/sessions/${sid}?limit=10" $gv).json
    $u = @($page.items | Select-Object -First 3)
    $save1 = @{ requestId = [guid]::NewGuid().ToString(); version = 1; marks = @(@{ userId = $u[0].userId; status = 'PRESENT' }, @{ userId = $u[1].userId; status = 'ABSENT' }) }
    $r1 = Call PUT "/dev/teachers/$t/attendance/sessions/$sid/marks" $gv $save1
    $r1b = Call PUT "/dev/teachers/$t/attendance/sessions/$sid/marks" $gv $save1
    Check 'W3' ($r1.status -eq 200 -and $r1b.status -eq 200 -and $r1b.json.replayed -and $r1b.json.session.version -eq $r1.json.session.version) 'lưu hai lần cùng requestId → replay, version không tăng'
    $stale = Call PUT "/dev/teachers/$t/attendance/sessions/$sid/marks" $gv @{ requestId = [guid]::NewGuid().ToString(); version = 1; marks = @(@{ userId = $u[0].userId; status = 'ABSENT' }) }
    $now = (Call GET "/dev/teachers/$t/attendance/sessions/${sid}?limit=10" $gv).json
    $first = @($now.items | Where-Object { $_.userId -eq $u[0].userId })[0]
    Check 'W2' ($stale.status -eq 409 -and $stale.json.code -eq 'VERSION_CONFLICT' -and $first.status -eq 'PRESENT') 'version cũ → 409, không ghi đè'
    $fin = Call POST "/dev/teachers/$t/attendance/sessions/$sid/finalize" $gv @{ requestId = [guid]::NewGuid().ToString(); version = $now.session.version; allowUnmarked = $false }
    Check 'W4' ($fin.status -eq 409 -and $fin.json.code -eq 'UNMARKED_REMAINING' -and $fin.json.unmarked -eq $now.counts.unmarked) "chốt khi còn $($now.counts.unmarked) chưa ghi nhận → 409 có số"
    $other = $null
    foreach ($f in $files) {
        $l = $f.Name -replace '^gv-(.+)-courses\.json$', '$1'
        if ($l -eq $login) { continue }
        $ids = @((Get-Content -Raw $f.FullName | ConvertFrom-Json).course_ids)
        if ($ids -notcontains $c) { $other = Login $l; break }
    }
    $o1 = Call GET "/dev/teachers/$($other.userId)/attendance/sessions/$sid" $other
    $o2 = Call PUT "/dev/teachers/$($other.userId)/attendance/sessions/$sid/marks" $other @{ requestId = [guid]::NewGuid().ToString(); version = $now.session.version; marks = @(@{ userId = $u[2].userId; status = 'LATE' }) }
    $o3 = Call GET "/dev/teachers/$t/attendance/sessions/$sid" $other
    Check 'W5' ($o1.status -eq 403 -and $o2.status -eq 403 -and $o3.status -eq 403) "GV không dạy lớp: đọc $($o1.status), ghi $($o2.status), mượn path GV khác $($o3.status)"
    $final = (Call GET "/dev/teachers/$t/attendance/sessions/${sid}?limit=200" $gv).json
    @{ teacherIndex = $TeacherIndex; sessionId = $sid; version = $final.session.version; status = $final.session.status
       marks = @($final.items | ForEach-Object { "$($_.userId)=$($_.status)" }) } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $StateFile -Encoding utf8
} else {
    $st = Get-Content -Raw $StateFile | ConvertFrom-Json
    $now = (Call GET "/dev/teachers/$t/attendance/sessions/$($st.sessionId)?limit=200" $gv).json
    $marks = @($now.items | ForEach-Object { "$($_.userId)=$($_.status)" })
    Check 'V1' ($now.session.version -eq $st.version -and $now.session.status -eq $st.status -and (($marks -join ';') -eq (@($st.marks) -join ';'))) 'sau khởi động lại backend: buổi, version, trạng thái từng SV y nguyên'
}
$res | ConvertTo-Json | Set-Content -LiteralPath ($StateFile -replace '\.json$', "-$Phase-result.json") -Encoding utf8
