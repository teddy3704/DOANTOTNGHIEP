[CmdletBinding()]
param(
    [int]$Iterations = 30,
    [string]$BaseUrl = 'http://127.0.0.1:8081/api/v1',
    [string]$OutDir = 'D:\DLU-LMS\RealData\perf',
    # Chỉ cho cụm sao chép dùng một lần: tự ký token bằng JWT_SECRET ngẫu nhiên của chính tệp cấu hình tạm đó
    # (demo-login bị tắt trên dữ liệu thật). Từ chối nếu tệp trỏ tới cụm nhóm 55432.
    [string]$CopyConfig = ''
)
$ErrorActionPreference = 'Stop'
# TINH-GON 4: thời gian phản hồi của các API mà BẢN GỌN dùng, trên dữ liệu thật.
#  - "Lần đầu": lần gọi đầu tiên sau khi backend khởi động với -NoCacheWarm (bộ nhớ đệm còn trống).
#  - "Đã có bộ nhớ đệm": $Iterations lần gọi tiếp theo; trung vị và mức 95% (nearest-rank).
# Chỉ GET, một người dùng, tuần tự, 127.0.0.1. Đăng nhập bằng demo-login của backend cục bộ (không gõ mật khẩu).
# Không in token, không in nội dung phản hồi. Kết quả: $OutDir\gon-perf-<thời gian>.csv (ngoài repo).
Add-Type -AssemblyName System.Net.Http
$client = [Net.Http.HttpClient]::new()
$client.Timeout = [TimeSpan]::FromSeconds(120)

function Get-Login([string]$role) {
    $body = [Net.Http.StringContent]::new("{`"role`":`"$role`"}", [Text.Encoding]::UTF8, 'application/json')
    $resp = $client.PostAsync("$BaseUrl/auth/demo-login", $body).GetAwaiter().GetResult()
    if (-not $resp.IsSuccessStatusCode) { throw "demo-login $role lỗi HTTP $([int]$resp.StatusCode). Backend đã chạy chưa?" }
    $resp.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
}

function Invoke-Get([string]$path, [string]$token, [switch]$Body) {
    $req = [Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Get, "$BaseUrl$path")
    $req.Headers.Authorization = [Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $token)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
        $resp = $client.SendAsync($req).GetAwaiter().GetResult()
        $bytes = $resp.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
        $sw.Stop()
        $text = if ($Body) { [Text.Encoding]::UTF8.GetString($bytes) } else { $null }
        return @{ Ms = $sw.Elapsed.TotalMilliseconds; Status = [int]$resp.StatusCode; Text = $text }
    } finally { $req.Dispose() }
}

function Get-Pct([double[]]$sorted, [double]$p) {
    $rank = [math]::Ceiling($p / 100 * $sorted.Count)
    return $sorted[[math]::Max(0, $rank - 1)]
}

function ConvertTo-B64Url([byte[]]$b) { [Convert]::ToBase64String($b).TrimEnd('=').Replace('+', '-').Replace('/', '_') }
function New-CopyToken($cfg, [long]$userId, [string]$role) {
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $h = ConvertTo-B64Url ([Text.Encoding]::UTF8.GetBytes('{"alg":"HS256","typ":"JWT"}'))
    $p = ConvertTo-B64Url ([Text.Encoding]::UTF8.GetBytes((@{ iss = 'dlu-lms-group'; aud = 'dlu-lms-mobile'; sub = "$userId"; role = $role; iat = $now; exp = $now + 3600 } | ConvertTo-Json -Compress)))
    $hmac = [Security.Cryptography.HMACSHA256]::new([Text.Encoding]::UTF8.GetBytes([string]$cfg.JWT_SECRET))
    $sig = ConvertTo-B64Url ($hmac.ComputeHash([Text.Encoding]::UTF8.GetBytes("$h.$p")))
    $hmac.Dispose()
    "$h.$p.$sig"
}
if ($CopyConfig) {
    $cfg = [IO.File]::ReadAllText($CopyConfig) | ConvertFrom-Json
    if ([string]$cfg.DB_URL -notmatch '127\.0\.0\.1:(?!55432)\d+/lms_mobile_group_real') { throw 'CopyConfig phải trỏ tới cụm sao chép (không phải 55432).' }
    $s = [pscustomobject]@{ userId = [long]$cfg.DEMO_STUDENT_ID; token = New-CopyToken $cfg $cfg.DEMO_STUDENT_ID 'STUDENT' }
    $t = [pscustomobject]@{ userId = [long]$cfg.DEMO_TEACHER_ID; token = New-CopyToken $cfg $cfg.DEMO_TEACHER_ID 'TEACHER' }
    $cfg = $null
} else {
    $s = Get-Login 'STUDENT'; $t = Get-Login 'TEACHER'
}
$sid = $s.userId; $tid = $t.userId
$sp = "/dev/students/$sid"; $tp = "/dev/teachers/$tid"

# Khóa để đo: khóa nặng nhất trong cảnh báo của sinh viên; khóa học kỳ hiện tại đầu tiên của giảng viên.
$endpoints = [Collections.Generic.List[object]]::new()
foreach ($e in @(
    @{ Name = 'Tổng quan: learning-health'; Role = 'S'; Path = "$sp/learning-health" },
    @{ Name = 'Tổng quan: tasks'; Role = 'S'; Path = "$sp/tasks" },
    @{ Name = 'Tổng quan: portal/summary'; Role = 'S'; Path = "$sp/portal/summary" },
    @{ Name = 'Chuông: notifications (SV)'; Role = 'S'; Path = "$sp/notifications" },
    @{ Name = 'Điểm cần đạt: courses'; Role = 'S'; Path = "$sp/courses" },
    @{ Name = 'GPA dự kiến: portal/gpa-simulation'; Role = 'S'; Path = "$sp/portal/gpa-simulation" },
    @{ Name = 'Cần hỗ trợ: support'; Role = 'T'; Path = "$tp/support" },
    @{ Name = 'Chuông: notifications (GV)'; Role = 'T'; Path = "$tp/notifications" },
    @{ Name = 'Dự báo: teacher courses'; Role = 'T'; Path = "$tp/courses" })) { $endpoints.Add($e) }

$rows = @()
$firstHealth = $null; $firstCourses = $null
foreach ($e in @($endpoints)) {
    $token = if ($e.Role -eq 'S') { $s.token } else { $t.token }
    $first = Invoke-Get $e.Path $token -Body
    if ($e.Path -like '*/learning-health') { $firstHealth = $first.Text }
    if ($e.Path -eq "$tp/courses") { $firstCourses = $first.Text }
    $e.First = $first
}
# Thêm hai API phụ thuộc khóa (đo "lần đầu" cũng ngay lần gọi đầu).
try { $sc = (($firstHealth | ConvertFrom-Json).courses | Select-Object -First 1).courseId } catch { $sc = $null }
try { $tc = (($firstCourses | ConvertFrom-Json) | Where-Object { $_.current_term } | Select-Object -First 1).courseid } catch { $tc = $null }
if ($sc) { $e = @{ Name = 'Điểm cần đạt: grade-forecast'; Role = 'S'; Path = "$sp/courses/$sc/grade-forecast" }; $e.First = Invoke-Get $e.Path $s.token; $endpoints.Add($e) }
if ($tc) { $e = @{ Name = 'Dự báo: teacher grade-forecast'; Role = 'T'; Path = "$tp/courses/$tc/grade-forecast" }; $e.First = Invoke-Get $e.Path $t.token; $endpoints.Add($e) }

foreach ($e in $endpoints) {
    $token = if ($e.Role -eq 'S') { $s.token } else { $t.token }
    $times = [Collections.Generic.List[double]]::new(); $errors = 0
    for ($i = 0; $i -lt $Iterations; $i++) {
        $r = Invoke-Get $e.Path $token
        $times.Add($r.Ms)
        if ($r.Status -lt 200 -or $r.Status -ge 300) { $errors++ }
    }
    $sorted = [double[]]($times | Sort-Object)
    $row = [pscustomobject]@{
        man_hinh = $e.Name; status_lan_dau = $e.First.Status
        lan_dau_ms = [math]::Round($e.First.Ms, 1)
        trung_vi_ms = [math]::Round((Get-Pct $sorted 50), 1)
        p95_ms = [math]::Round((Get-Pct $sorted 95), 1)
        so_lan = $Iterations; loi = $errors
    }
    $rows += $row
    Write-Host ("{0,-38} lần đầu {1,8} ms | trung vị {2,7} ms | 95% {3,7} ms | lỗi {4} (HTTP lần đầu {5})" -f $row.man_hinh, $row.lan_dau_ms, $row.trung_vi_ms, $row.p95_ms, $row.loi, $row.status_lan_dau)
}
New-Item -ItemType Directory -Force $OutDir | Out-Null
$csv = Join-Path $OutDir ("gon-perf-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.csv')
$rows | Export-Csv -LiteralPath $csv -NoTypeInformation -Encoding utf8
$client.Dispose(); $s = $null; $t = $null
Write-Host "CSV: $csv" -ForegroundColor Green
