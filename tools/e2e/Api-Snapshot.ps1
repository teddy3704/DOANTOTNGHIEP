<#
  24/11 — Ảnh chụp số liệu API (chỉ số tổng hợp, không dữ liệu cá nhân) để so trước/sau một thay đổi.
  Mật khẩu đọc từ $env:DLU_TEST_PASSWORD hoặc .local\test-password.txt (ngoài Git); không in mật khẩu/token.
  Dùng: pwsh tools\e2e\Api-Snapshot.ps1 -Out D:\DLU-LMS\RealData\snap-before.json [-Student 2212472]
#>
param(
    [string]$Out,
    [string[]]$Teachers = @((Get-Content (Join-Path $PSScriptRoot '..\..\.local\demo-teachers.txt'))),
    [string]$Student = '2212472',
    [string]$Api = 'http://127.0.0.1:8081/api/v1'
)
$ErrorActionPreference = 'Stop'
if (-not $env:DLU_TEST_PASSWORD) {
    $pf = Join-Path (Split-Path (Split-Path $PSScriptRoot)) '.local\test-password.txt'
    $env:DLU_TEST_PASSWORD = (Get-Content -LiteralPath $pf -Raw).Trim()
}
function Login([string]$login) {
    Invoke-RestMethod "$Api/auth/login" -Method Post -ContentType 'application/json; charset=utf-8' -TimeoutSec 30 `
        -Body (@{ login = $login; password = $env:DLU_TEST_PASSWORD } | ConvertTo-Json -Compress)
}
function Get([string]$path, $s) { Invoke-RestMethod "$Api$path" -Headers @{ Authorization = "Bearer $($s.token)" } -TimeoutSec 180 }

$snap = [ordered]@{ takenAt = (Get-Date).ToString('s'); teachers = [ordered]@{}; student = $null }
foreach ($t in $Teachers) {
    $s = Login $t
    $sup = Get "/dev/teachers/$($s.userId)/support?limit=1" $s
    $snap.teachers[$t] = [ordered]@{ supportStudents = $sup.totals.students; red = $sup.totals.red; yellow = $sup.totals.yellow; courses = $sup.totals.courses }
}
if ($Student) {
    $s = Login $Student
    $tasks = @((Get "/dev/students/$($s.userId)/tasks" $s) | ForEach-Object { $_ })
    $snap.student = [ordered]@{
        tasks = $tasks.Count
        byStatus = (($tasks | Group-Object task_status | Sort-Object Name | ForEach-Object { "$($_.Name)=$($_.Count)" }) -join ' ')
    }
}
$json = $snap | ConvertTo-Json -Depth 5
if ($Out) { $json | Set-Content -LiteralPath $Out -Encoding utf8 }
$json
