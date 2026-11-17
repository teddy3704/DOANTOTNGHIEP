[CmdletBinding()]
param(
    [string]$Api = 'http://127.0.0.1:8081/api/v1',
    [int]$Parallel = 4,
    # Optional: verify only the first N accounts (0 = all).
    [int]$Limit = 0
)
$ErrorActionPreference = 'Stop'
# 14/11 — kiểm chứng ĐĂNG NHẬP THẬT qua API cho từng tài khoản thử trong .local\demo-accounts-<db>.json (DEMO_MODE bật):
# POST /auth/login với mật khẩu thử ($env:DLU_TEST_PASSWORD), so userId và vai trò máy chủ trả về với tệp.
# Chỉ in số tổng (không in mã đăng nhập, mật khẩu, token). Không dùng mật khẩu sai, nên không khóa tài khoản nào.
# Kết quả chi tiết theo số thứ tự (không có mã) ghi ngoài repo: D:\DLU-LMS\RealData\verify-accounts-<time>.json
if (-not $env:DLU_TEST_PASSWORD) { throw 'DLU_TEST_PASSWORD is not set in this process.' }
$root = Split-Path $PSScriptRoot
$config = [IO.File]::ReadAllText((Join-Path $root '.local\backend.json')) | ConvertFrom-Json
$db = (([string]$config.DB_URL) -split '/')[-1] -replace '\?.*', ''
$config = $null
$file = Join-Path $root ".local\demo-accounts-$db.json"
if (-not (Test-Path -LiteralPath $file)) { throw "No accounts file for $db (tools\Demo-Accounts.ps1 -Init -Store File)." }
$mode = Invoke-RestMethod "$Api/auth/mode" -TimeoutSec 10
if (-not $mode.demoMode) { throw 'Backend is not in DEMO_MODE (restart it with $env:DEMO_MODE = ''on'').' }
$accounts = @(([IO.File]::ReadAllText($file) | ConvertFrom-Json).accounts)
if ($Limit -gt 0) { $accounts = @($accounts | Select-Object -First $Limit) }
$pw = $env:DLU_TEST_PASSWORD
$sw = [Diagnostics.Stopwatch]::StartNew()
$results = $accounts | ForEach-Object -ThrottleLimit $Parallel -Parallel {
    $a = $_
    $body = @{ login = $a.login; password = $using:pw } | ConvertTo-Json -Compress
    try {
        $r = Invoke-RestMethod "$($using:Api)/auth/login" -Method Post -ContentType 'application/json; charset=utf-8' -Body $body -TimeoutSec 30
        $ok = ([string]$r.userId -eq [string]$a.userId) -and ($r.role -eq $a.role) -and [bool]$r.token
        [pscustomobject]@{ Role = $a.role; Status = $(if ($ok) { 'OK' } else { 'MISMATCH' }) }
    } catch {
        $code = try { [int]$_.Exception.Response.StatusCode } catch { 0 }
        [pscustomobject]@{ Role = $a.role; Status = "HTTP_$code" }
    }
}
$pw = $null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$summary = [ordered]@{
    time = (Get-Date).ToString('s'); database = $db; accountsInFile = @(([IO.File]::ReadAllText($file) | ConvertFrom-Json).accounts).Count
    tried = $results.Count; seconds = [int]$sw.Elapsed.TotalSeconds
    byStatus = @($results | Group-Object Status | ForEach-Object { [ordered]@{ status = $_.Name; count = $_.Count } })
    byRole = @($results | Group-Object Role | ForEach-Object { [ordered]@{ role = $_.Name; ok = @($_.Group | Where-Object Status -eq 'OK').Count; total = $_.Count } })
}
$out = Join-Path 'D:\DLU-LMS\RealData' "verify-accounts-$stamp.json"
$summary | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $out -Encoding utf8
$ok = @($results | Where-Object Status -eq 'OK').Count
Write-Output ("Đăng nhập API thành công: {0}/{1} (CSDL {2}, {3} s)." -f $ok, $results.Count, $db, $summary.seconds)
$summary.byRole | ForEach-Object { Write-Output ("  {0}: {1}/{2}" -f $_.role, $_.ok, $_.total) }
$summary.byStatus | Where-Object { $_.status -ne 'OK' } | ForEach-Object { Write-Output ("  Không đạt {0}: {1}" -f $_.status, $_.count) }
Write-Output "Tóm tắt (chỉ số tổng): $out"
exit $(if ($ok -eq $results.Count) { 0 } else { 1 })
