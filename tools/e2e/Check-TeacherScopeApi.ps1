[CmdletBinding()]
param(
    # Thư mục NGOÀI Git chứa gv-<tên đăng nhập>-courses.json (đáp án độc lập đọc thẳng CSV gốc).
    [string]$ExpectedDir = 'D:\DLU-LMS\RealData\doi-chieu-20-11',
    [string]$Api = 'http://127.0.0.1:8081/api/v1',
    [string]$OutFile = ''
)
$ErrorActionPreference = 'Stop'
# 21/11 — đối chiếu nguồn → API cho "Lớp tôi dạy": với mỗi giảng viên nghiệm thu (lấy từ tên tệp, không có danh sách
# trong repo): đăng nhập thật, tập lớp API (phân trang hết) = tập lớp CSV; summary.totals = tổng của danh sách;
# lớp của giảng viên khác (sửa id trong URL) → 403; đo thời gian và kích thước phản hồi. Console chỉ in bí danh GV-n.
# Mật khẩu thử lấy từ $env:DLU_TEST_PASSWORD (không in).
if ([string]::IsNullOrEmpty($env:DLU_TEST_PASSWORD)) { throw 'DLU_TEST_PASSWORD chưa đặt trong tiến trình.' }
$files = @(Get-ChildItem -LiteralPath $ExpectedDir -Filter 'gv-*-courses.json' | Sort-Object Name)
if ($files.Count -eq 0) { throw "Không có gv-*-courses.json trong $ExpectedDir" }
if (-not $OutFile) { $OutFile = Join-Path $ExpectedDir ("api-check-{0:yyyyMMdd-HHmmss}.json" -f (Get-Date)) }

function Call([string]$method, [string]$url, $headers, $body = $null) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
        $p = @{ Method = $method; Uri = $url; Headers = $headers; TimeoutSec = 120; SkipHttpErrorCheck = $true }
        if ($body) { $p.ContentType = 'application/json'; $p.Body = ($body | ConvertTo-Json -Depth 5 -Compress) }
        $r = Invoke-WebRequest @p
        $sw.Stop()
        $json = $null
        if ($r.Content) { try { $json = $r.Content | ConvertFrom-Json -Depth 20 } catch { } }
        return [pscustomobject]@{ Status = [int]$r.StatusCode; Ms = $sw.ElapsedMilliseconds; Bytes = $r.RawContentLength; Json = $json }
    } finally { $sw.Stop() }
}

$all = @{}
foreach ($f in $files) { $all[$f.Name] = Get-Content -Raw -LiteralPath $f.FullName | ConvertFrom-Json }
$results = @()
$n = 0
foreach ($f in $files) {
    $n++
    $alias = "GV-$n"
    $login = $f.Name -replace '^gv-(.+)-courses\.json$', '$1'
    $want = @($all[$f.Name].course_ids | ForEach-Object { [long]$_ } | Sort-Object)
    $auth = Call POST "$Api/auth/login" @{} @{ login = $login; password = $env:DLU_TEST_PASSWORD }
    if ($auth.Status -ne 200 -or $auth.Json.role -ne 'TEACHER') { $results += [pscustomobject]@{ alias = $alias; login = 'FAIL'; status = $auth.Status }; continue }
    $tid = [long]$auth.Json.userId
    $h = @{ Authorization = "Bearer $($auth.Json.token)" }
    $sum = Call GET "$Api/dev/teachers/$tid/classes/summary?groupBy=term" $h
    $sumSubject = Call GET "$Api/dev/teachers/$tid/classes/summary?groupBy=subject" $h
    $got = @(); $pages = 0; $pageMs = @()
    for ($o = 0; ; $o += 30) {
        $pg = Call GET "$Api/dev/teachers/$tid/classes?offset=$o&limit=30" $h
        $pages++; $pageMs += $pg.Ms
        $got += @($pg.Json.items | ForEach-Object { [long]$_.courseId })
        if ($o + 30 -ge [int]$pg.Json.total) { break }
    }
    $gotSorted = @($got | Sort-Object)
    $onlyCsv = @($want | Where-Object { $_ -notin $got }).Count
    $onlyApi = @($got | Where-Object { $_ -notin $want }).Count
    $dupes = $got.Count - @($got | Sort-Object -Unique).Count
    $groupSum = ($sum.Json.groups | Measure-Object classes -Sum).Sum
    $subjectSum = ($sumSubject.Json.groups | Measure-Object classes -Sum).Sum
    # Một lớp của giảng viên khác mà người này không dạy (sửa id trong URL).
    $foreign = $null
    foreach ($o in $files) { if ($o.Name -ne $f.Name) { $foreign = @($all[$o.Name].course_ids | ForEach-Object { [long]$_ } | Where-Object { $_ -notin $want }) | Select-Object -First 1; if ($foreign) { break } } }
    $denied = if ($foreign) { (Call GET "$Api/dev/teachers/$tid/classes/$foreign/students?limit=5" $h).Status } else { 'n/a' }
    $deniedAtt = if ($foreign) { (Call GET "$Api/dev/teachers/$tid/classes/$foreign/attendance" $h).Status } else { 'n/a' }
    $otherPath = (Call GET "$Api/dev/teachers/$($tid + 1)/classes/summary" $h).Status
    $first = $want[0]
    $detail = Call GET "$Api/dev/teachers/$tid/classes/$first" $h
    $students = Call GET "$Api/dev/teachers/$tid/classes/$first/students?limit=50" $h
    $results += [pscustomobject]@{
        alias = $alias; login = 'OK'; csv = $want.Count; api = $got.Count; only_csv = $onlyCsv; only_api = $onlyApi; dup = $dupes
        summary_classes = $sum.Json.totals.classes; group_sum_term = $groupSum; group_sum_subject = $subjectSum
        enrolments = $sum.Json.totals.enrolments; unique_students = $sum.Json.totals.uniqueStudents
        full = $sum.Json.totals.fullData; roster_only = $sum.Json.totals.rosterOnly
        foreign_students = $denied; foreign_attendance = $deniedAtt; other_teacher_path = $otherPath
        detail = $detail.Status; students = $students.Status
        summary_ms = $sum.Ms; summary_bytes = $sum.Bytes; page_ms_max = ($pageMs | Measure-Object -Maximum).Maximum; pages = $pages
        students_ms = $students.Ms; students_bytes = $students.Bytes
    }
}
$results | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $OutFile -Encoding utf8
$results | Format-Table alias, login, csv, api, only_csv, only_api, dup, summary_classes, group_sum_term, group_sum_subject, foreign_students, foreign_attendance, other_teacher_path -AutoSize | Out-String -Width 220
$results | Format-Table alias, enrolments, unique_students, full, roster_only, summary_ms, summary_bytes, page_ms_max, pages, students_ms, students_bytes -AutoSize | Out-String -Width 220
Write-Output "Chi tiết: $OutFile (ngoài Git)"
