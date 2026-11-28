[CmdletBinding()]
param(
    [string]$ConfigPath = (Join-Path (Split-Path $PSScriptRoot) '.local\backend.json'),
    # POLISH-1 (Start-Demo only): Portal cache 6 h (simulated data does not change) + warm-up of the demo advisor class.
    # A real deployment keeps the default 10 minutes and no warm-up.
    [switch]$DemoCache,
    # TINH-GON C2: app.privacy.force-anonymize=true (luôn "SV nn" trên màn giảng viên).
    [switch]$ForceAnonymize,
    # TINH-GON 4: không làm nóng bộ nhớ đệm khi khởi động (để đo thời gian "lần đầu" bằng tools\Measure-Gon.ps1).
    [switch]$NoCacheWarm,
    # 15/11: chọn CSDL chỉ cho lần chạy này (không sửa backend.json). Bỏ trống = theo DB_URL trong backend.json
    # (Start-Demo đặt sẵn, mặc định real). real_v2 = lms_mobile_group_real_v2 (có lớp của khoa khác; tools\Import-RealDataV2.ps1).
    [ValidateSet('', 'dev', 'demo', 'real', 'real_v2', 'real_v3', 'real_v4')][string]$Database = '',
    # 21/11: điểm danh trên app ghi/đọc DỮ LIỆU THỬ (app.attendance.test-data=true: buổi tạo ra có is_test = true,
    # chỉ dữ liệu thử được đọc). Mặc định tắt: dữ liệu thử không vào số liệu thật.
    [switch]$AttendanceTestData
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Use-LocalToolchain.ps1')
if (-not (Test-Path -LiteralPath $ConfigPath)) {
    throw 'LOCAL_DATABASE_CONFIGURATION_REQUIRED. See docs/LOCAL_RUNBOOK.md; never send credentials in chat.'
}
try { $config = [IO.File]::ReadAllText($ConfigPath) | ConvertFrom-Json } catch { throw 'Local configuration is not valid JSON. Contents withheld.' }
$keys = @('DB_URL','DB_USERNAME','DB_PASSWORD','JWT_SECRET','DEMO_STUDENT_ID','DEMO_TEACHER_ID')
foreach ($key in $keys) {
    if ([string]::IsNullOrWhiteSpace([string]$config.$key)) { throw "Missing required local configuration key: $key" }
}
# real_v3 (21/11) lives on the separate test cluster 55499 (tools\Build-RealV3.ps1); the others on 55432.
# real_v4 (27/11) = copy of real_v3 + moodle_ext (logstore, groups, cohorts... of 12/11/2026), same cluster 55499.
if ($Database) { $config.DB_URL = "jdbc:postgresql://127.0.0.1:$(if ($Database -in 'real_v3', 'real_v4') { 55499 } else { 55432 })/lms_mobile_group_$Database" }
if ([string]$config.DB_URL -match ':55499/') { $config.DB_USERNAME = 'lms_group_app_test' }
if ($config.DB_URL -notmatch '^jdbc:postgresql://(?:localhost|127\.0\.0\.1):[0-9]+/lms_mobile_group_(?:dev|demo|real|real_v2|real_v3|real_v4)(?:\?|$)') {
    throw 'Only the local lms_mobile_group_dev, _demo, _real, _real_v2, _real_v3 or _real_v4 targets are allowed by this launcher. Remote cutover requires separate approval.'
}
if ([Text.Encoding]::UTF8.GetByteCount([string]$config.JWT_SECRET) -lt 32) { throw 'JWT_SECRET must be at least 32 bytes.' }
$prior = @{}
$allKeys = $keys + @('SPRING_PROFILES_ACTIVE','DEMO_AUTH_ENABLED','SERVER_ADDRESS','SERVER_PORT','SPRING_APPLICATION_JSON')
# V3: optional PORTAL block (tools\Set-PortalConfig.ps1) -> app.portal.* via SPRING_APPLICATION_JSON.
# Its key and every mapped MSSV join the redaction list for console output.
$redact = @([string]$config.DB_URL, [string]$config.DB_USERNAME, [string]$config.DB_PASSWORD, [string]$config.JWT_SECRET)
$portalJson = $null
$app = @{}
# REAL-DATA-1: the real Moodle export. Labels switch to "nộp bài hoặc làm bài kiểm tra" / graded-activity
# progress (app.data-profile=real); it is not demonstration data (data-source.mode=live). Sign-in uses the
# separate AUTH_REAL block (Set-DemoPasswords.ps1 -Database real); demo user ids never apply to real rows.
# real_v2 is the same real export plus other-faculty classes (course info + enrolments only): same profile and accounts.
$isReal = [string]$config.DB_URL -match '/lms_mobile_group_real(?:_v2|_v3|_v4)?(?:\?|$)'
# v4 has every v3 table (same profile/accounts) plus moodle_ext.
$isRealV4 = [string]$config.DB_URL -match '/lms_mobile_group_real_v4(?:\?|$)'
$isRealV3 = $isRealV4 -or ([string]$config.DB_URL -match '/lms_mobile_group_real_v3(?:\?|$)')
$isRealV2 = [string]$config.DB_URL -match '/lms_mobile_group_real_v2(?:\?|$)'
$authBlock = if ($isReal) { $config.AUTH_REAL } else { $config.AUTH }
$demoStudentId = [string]$config.DEMO_STUDENT_ID
$demoTeacherId = [string]$config.DEMO_TEACHER_ID
if ($isReal) {
    $app.'data-profile' = 'real'
    $app.'data-source' = @{ mode = 'live' }
    $realStudent = @($authBlock.users | Where-Object { $_.role -eq 'STUDENT' }) | Select-Object -First 1
    $realTeacher = @($authBlock.users | Where-Object { $_.role -eq 'TEACHER' }) | Select-Object -First 1
    if (-not $realStudent) { throw 'AUTH_REAL has no student account: run tools\Set-DemoPasswords.ps1 -Database real first.' }
    $demoStudentId = [string]$realStudent.userId
    # No approved teacher account: keep an id that does not exist in the real export (empty teacher screens).
    if ($realTeacher) { $demoTeacherId = [string]$realTeacher.userId }
}
if ($isReal) {
    # REAL-DATA-2: the Portal API serves simulated data, so it is NOT passed on real (the backend also
    # refuses it there). Transcript/GPA come only from the student's own file in this folder (outside the repo).
    $app.'real-transcript' = @{ dir = 'D:\DLU-LMS\RealData\portal' }
}
if ($config.PORTAL -and -not $isReal) {
    $app.portal = $config.PORTAL
    if ($DemoCache) {
        $app.portal | Add-Member -NotePropertyName cacheTtl -NotePropertyValue '6h' -Force
        $app.portal | Add-Member -NotePropertyName prewarm -NotePropertyValue $true -Force
    }
}
# LOGIN: optional AUTH block (tools\Set-DemoPasswords.ps1) -> app.auth.local.* (login, userId, role, BCrypt hash only).
if ($authBlock -and $authBlock.users) {
    $app.auth = @{ local = @{ enabled = $true; users = @($authBlock.users) } }
    foreach ($u in $authBlock.users) { $redact += [string]$u.bcrypt }
}
# 14/11: committee test accounts (app.user_accounts, tools\Demo-Accounts.ps1) only when $env:DEMO_MODE = 'on' and only on real.
# Off: sign-in exactly as before (backend.json). The sign-in screen then shows "Chế độ thử nghiệm cho hội đồng".
$demoMode = ($env:DEMO_MODE -eq 'on') -and $isReal
$demoFile = $null
if ($demoMode) {
    if (-not $app.auth) { $app.auth = @{} }
    $app.auth.'demo-mode' = $true
    # File store (tools\Demo-Accounts.ps1 -Store File) when present for this database; otherwise app.user_accounts.
    $dbName = (([string]$config.DB_URL) -split '/')[-1] -replace '\?.*', ''
    $candidate = Join-Path (Split-Path $PSScriptRoot) ".local\demo-accounts-$dbName.json"
    if (Test-Path -LiteralPath $candidate) { $demoFile = $candidate; $app.auth.'demo-accounts-file' = $candidate }
}
if ($ForceAnonymize) { $app.privacy = @{ 'force-anonymize' = $true } }
if ($NoCacheWarm) { $app.'real-warm' = @{ enabled = $false } }
if ($AttendanceTestData) { $app.attendance = @{ 'test-data' = $true } }
if ($app.Count -gt 0) { $portalJson = @{ app = $app } | ConvertTo-Json -Depth 10 -Compress }
if ($config.PORTAL) {
    $redact += [string]$config.PORTAL.apiKey
    if ($config.PORTAL.students) {
        foreach ($p in $config.PORTAL.students.PSObject.Properties) { $redact += [string]$p.Value.studentId }
    }
    if ($config.PORTAL.lmsStudentLinks) {
        foreach ($p in $config.PORTAL.lmsStudentLinks.PSObject.Properties) { $redact += [string]$p.Value }
    }
}
# Substring redaction of very short values would mangle every log line (and reveal the value by
# where it bites); Spring never logs them anyway. Warn instead.
if ($redact | Where-Object { $_ -and $_.Length -lt 6 }) {
    Write-Output 'WARNING: a configured secret is very short; consider a stronger lms_group_app password (owner action).'
}
$redact = @($redact | Where-Object { $_ -and $_.Length -ge 6 })
foreach ($key in $allKeys) { $prior[$key] = [Environment]::GetEnvironmentVariable($key, 'Process') }
Push-Location (Join-Path (Split-Path $PSScriptRoot) 'backend')
try {
    foreach ($key in $keys) { [Environment]::SetEnvironmentVariable($key, [string]$config.$key, 'Process') }
    $env:DEMO_STUDENT_ID = $demoStudentId
    $env:DEMO_TEACHER_ID = $demoTeacherId
    $env:SPRING_PROFILES_ACTIVE = 'local-development'
    $env:DEMO_AUTH_ENABLED = 'true'
    $env:SERVER_ADDRESS = '127.0.0.1'
    $env:SERVER_PORT = '8081'
    if ($portalJson) { $env:SPRING_APPLICATION_JSON = $portalJson }
    if ($isRealV4) { Write-Output 'Data profile: REAL on lms_mobile_group_real_v4 (= real_v3 + moodle_ext of the 12/11/2026 export).' }
    elseif ($isRealV3) { Write-Output 'Data profile: REAL on lms_mobile_group_real_v3 (test cluster 55499: + every class of the CNTT teachers, roster only outside CNTT; app attendance tables).' }
    if ($AttendanceTestData) { Write-Output 'Attendance: TEST DATA mode (sessions created now are flagged is_test; only test sessions are shown).' }
    if ($isRealV3) { }
    elseif ($isRealV2) { Write-Output 'Data profile: REAL on lms_mobile_group_real_v2 (+ other-faculty classes, no grades for them).' }
    elseif ($isReal) { Write-Output 'Data profile: REAL (lms_mobile_group_real, labels for hand-ins / graded activities).' }
    if ($authBlock -and $authBlock.users) {
        Write-Output "Login: $(@($authBlock.users).Count) local account(s) configured (hashes withheld)."
    } else {
        Write-Output 'Login: no local accounts (tools\Set-DemoPasswords.ps1); only the demo mode works.'
    }
    if ($demoMode) { Write-Output "DEMO_MODE: ON - committee test accounts from $(if ($demoFile) { 'the local accounts file' } else { 'app.user_accounts' }) accepted. Revoke after the session." }
    if ($isReal) {
        Write-Output 'Portal API: OFF on real (simulated data); transcript from D:\DLU-LMS\RealData\portal if present.'
    } elseif ($config.PORTAL) {
        Write-Output 'Portal integration: configured (values withheld).'
    } else {
        Write-Output 'Portal integration: not configured (tools\Set-PortalConfig.ps1); Portal screens show "Chua ket noi".'
    }
    Write-Output 'Starting group backend on loopback:8081. Do not expose this development authentication service publicly.'
    & $groupMaven $groupMavenCache -B -ntp spring-boot:run 2>&1 | ForEach-Object {
        $safeLine = $_.ToString()
        foreach ($secret in $redact) { $safeLine = $safeLine.Replace($secret, '[REDACTED]') }
        $safeLine = [regex]::Replace($safeLine, '(?i)(?:jdbc:)?postgres(?:ql)?://\S+', '[REDACTED_CONNECTION]')
        Write-Output $safeLine
    }
    if ($LASTEXITCODE -ne 0) { throw 'Local backend exited with an error. Credentials were withheld.' }
} finally {
    Pop-Location
    foreach ($key in $allKeys) { [Environment]::SetEnvironmentVariable($key, $prior[$key], 'Process') }
    $portalJson = $null
    $redact = $null
}
