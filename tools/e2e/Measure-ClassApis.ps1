[CmdletBinding()]
param(
    [string]$ExpectedDir = 'D:\DLU-LMS\RealData\doi-chieu-20-11',
    [string]$Api = 'http://127.0.0.1:8081/api/v1',
    [int]$Repeat = 3
)
$ErrorActionPreference = 'Stop'
# 21/11 — đo thời gian và kích thước phản hồi (HTTP, đo ở máy khách trên loopback, Stopwatch quanh Invoke-WebRequest)
# cho các API mới so với API cũ. Lần 1 có thể là MISS (tính thật), các lần sau có thể là HIT của RealResponseCache
# (header X-Real-Cache). Chỉ in bí danh GV-n và số. Mật khẩu: $env:DLU_TEST_PASSWORD (không in).
if ([string]::IsNullOrEmpty($env:DLU_TEST_PASSWORD)) { throw 'DLU_TEST_PASSWORD chưa đặt.' }
$files = @(Get-ChildItem -LiteralPath $ExpectedDir -Filter 'gv-*-courses.json' | Sort-Object Name)
function Get-Timing([string]$url, $h) {
    $runs = @()
    for ($i = 0; $i -lt $Repeat; $i++) {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $r = Invoke-WebRequest -Uri $url -Headers $h -SkipHttpErrorCheck -TimeoutSec 300
        $sw.Stop()
        $runs += [pscustomobject]@{ ms = $sw.ElapsedMilliseconds; bytes = $r.RawContentLength; status = [int]$r.StatusCode; cache = "$($r.Headers['X-Real-Cache'])" }
    }
    return $runs
}
$rows = @()
$n = 0
foreach ($f in $files) {
    $n++
    $login = $f.Name -replace '^gv-(.+)-courses\.json$', '$1'
    $auth = Invoke-RestMethod -Method Post -Uri "$Api/auth/login" -ContentType 'application/json' -Body (@{ login = $login; password = $env:DLU_TEST_PASSWORD } | ConvertTo-Json)
    $h = @{ Authorization = "Bearer $($auth.token)" }
    $t = $auth.userId
    $sum = Invoke-RestMethod -Uri "$Api/dev/teachers/$t/classes/summary" -Headers $h
    $support = Invoke-RestMethod -Uri "$Api/dev/teachers/$t/support" -Headers $h
    $flagged = @($support.courses | Where-Object { $_.flagged -gt 0 } | Sort-Object flagged -Descending)
    $targets = [ordered]@{
        'support (cũ, tải hết)'               = "$Api/dev/teachers/$t/support"
        'classes/summary'                      = "$Api/dev/teachers/$t/classes/summary?groupBy=term"
        'classes (1 trang 30)'                 = "$Api/dev/teachers/$t/classes?groupBy=term&offset=0&limit=30"
        'courses (cũ, danh sách lớp CNTT)'     = "$Api/dev/teachers/$t/courses"
    }
    if ($flagged.Count -gt 0) {
        $targets['support?courseId (1 lớp, trang 30)'] = "$Api/dev/teachers/$t/support?courseId=$($flagged[0].courseId)&limit=30"
        $targets['classes/{id}/students (trang 50)'] = "$Api/dev/teachers/$t/classes/$($flagged[0].courseId)/students?limit=50"
        $targets['classes/{id}/attendance'] = "$Api/dev/teachers/$t/classes/$($flagged[0].courseId)/attendance"
    }
    foreach ($k in $targets.Keys) {
        $m = Get-Timing $targets[$k] $h
        $rows += [pscustomobject]@{ gv = "GV-$n"; api = $k; status = $m[0].status; first_ms = $m[0].ms; first_cache = $m[0].cache
            next_ms_max = ($m | Select-Object -Skip 1 | Measure-Object ms -Maximum).Maximum; bytes = $m[0].bytes }
    }
}
$rows | Format-Table -AutoSize | Out-String -Width 200
$out = Join-Path $ExpectedDir ("perf-{0:yyyyMMdd-HHmmss}.json" -f (Get-Date))
$rows | ConvertTo-Json | Set-Content -LiteralPath $out -Encoding utf8
Write-Output "Chi tiết: $out"
