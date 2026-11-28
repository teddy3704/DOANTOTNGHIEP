[CmdletBinding(DefaultParameterSetName = 'Check')]
param(
    [Parameter(ParameterSetName = 'Init', Mandatory)][switch]$Init,
    [Parameter(ParameterSetName = 'Check')][switch]$Check,
    [Parameter(ParameterSetName = 'Revoke', Mandatory)][switch]$Revoke,
    # Tùy chọn: chỉ mở cho các mã này (MSSV hoặc tên đăng nhập LMS). Bỏ trống = mọi người dùng hợp lệ của dữ liệu.
    [Parameter(ParameterSetName = 'Init')][string[]]$Logins = @(),
    # 14/11: nơi lưu. Table = app.user_accounts (cần tạo bảng bằng quyền quản trị PostgreSQL, tools\Apply-UserAccounts.ps1);
    # File = .local\demo-accounts-<db>.json (ngoài Git, không cần quyền quản trị; máy chủ vẫn kiểm lại DB mỗi lần đăng nhập);
    # Auto = Table nếu bảng đã có, ngược lại File.
    [ValidateSet('Auto', 'Table', 'File')][string]$Store = 'Auto'
)
$ErrorActionPreference = 'Stop'
# 14/11 — tài khoản thử cho hội đồng trong bảng app.user_accounts (KHÔNG ở vùng lms; tạo bằng
# database\migrations\2026-11-14_user_accounts.sql qua tools\Apply-UserAccounts.ps1, owner gõ mật khẩu postgres một lần).
#   -Init   : từ chối khi $env:DEMO_MODE khác 'on'. Mật khẩu chung lấy từ $env:DLU_TEST_PASSWORD (8–128 ký tự, có chữ và số).
#             Sinh viên đăng nhập bằng MSSV (lms."user".idnumber), giảng viên bằng tên đăng nhập LMS; chỉ người dùng
#             có trong dữ liệu, không bị xóa, không bị khóa. Hash BCrypt cost 12, mỗi dòng một salt.
#   -Check  : chỉ in số tổng.
#   -Revoke : xóa toàn bộ dòng trong app.user_accounts.
# Chạy dưới role ứng dụng lms_group_app (lấy kết nối từ .local\backend.json, chỉ trong tiến trình con; không in ra).
# Không in mật khẩu, hash, MSSV hay tên. Khởi động lại backend sau -Init (với DEMO_MODE=on) và sau -Revoke.
# Điều kiện dùng: docs\HUONG_DAN_DEMO_AN_TOAN.md.
if ($PSVersionTable.PSEdition -ne 'Core') {
    $pwsh = (Get-Command pwsh -ErrorAction SilentlyContinue).Source
    if (-not $pwsh) { Write-Host 'Cần PowerShell 7 (pwsh).' -ForegroundColor Red; exit 1 }
    $a = @('-NoProfile', '-File', $PSCommandPath)
    if ($Init) { $a += '-Init'; if ($Logins) { $a += @('-Logins', ($Logins -join ',')) } } elseif ($Revoke) { $a += '-Revoke' } else { $a += '-Check' }
    & $pwsh @a
    exit $LASTEXITCODE
}
if ($Init -and $env:DEMO_MODE -ne 'on') {
    Write-Host 'TỪ CHỐI: DEMO_MODE đang tắt. Chỉ bật khi cô hướng dẫn đã đồng ý (docs\HUONG_DAN_DEMO_AN_TOAN.md):' -ForegroundColor Red
    Write-Host '  $env:DEMO_MODE = ''on''; $env:DLU_TEST_PASSWORD = ''...''; .\tools\Demo-Accounts.ps1 -Init' -ForegroundColor Red
    exit 2
}
if ($Init -and [string]::IsNullOrEmpty($env:DLU_TEST_PASSWORD)) {
    Write-Host 'TỪ CHỐI: chưa đặt $env:DLU_TEST_PASSWORD. Không thay đổi gì.' -ForegroundColor Red
    exit 2
}
$root = Split-Path $PSScriptRoot
$path = Join-Path $root '.local\backend.json'
if (-not (Test-Path -LiteralPath $path)) { throw 'Không thấy .local\backend.json.' }
$config = [IO.File]::ReadAllText($path) | ConvertFrom-Json
if ([string]$config.DB_URL -notmatch '^jdbc:postgresql://(?:localhost|127\.0\.0\.1):[0-9]+/lms_mobile_group_real(?:_v2|_v3|_v4)?(?:\?|$)') {
    Write-Host 'TỪ CHỐI: backend.json không trỏ tới lms_mobile_group_real (hoặc _v2/_v3/_v4).' -ForegroundColor Red
    exit 2
}
. (Join-Path $PSScriptRoot 'Use-LocalToolchain.ps1') *> $null
$jar = Get-ChildItem (Join-Path $root 'backend\target') -Filter 'lms_mobile_backend-*.jar' -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $jar) { throw 'Không thấy JAR backend: chạy .\tools\Test-Backend.ps1 -Package trước.' }
$java = if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME 'bin\java.exe' } else { 'java' }
$db = (([string]$config.DB_URL) -split '/')[-1] -replace '\?.*', ''
$accountsFile = Join-Path $root ".local\demo-accounts-$db.json"
if ($Store -eq 'Auto') {
    . (Join-Path $PSScriptRoot 'e2e\DbCheck.ps1')
    $hasTable = Invoke-DbScalar -Sql "SELECT to_regclass('app.user_accounts') IS NOT NULL" -Expect 't|f' -Target (Get-DbTarget)
    $Store = if ($hasTable -eq 't') { 'Table' } else { 'File' }
}
Write-Output "Nơi lưu tài khoản thử: $(if ($Store -eq 'File') { "tệp .local\demo-accounts-$db.json" } else { "bảng app.user_accounts" }) (CSDL $db)"
$mode = if ($Init) { 'init' } elseif ($Revoke) { 'revoke' } else { 'check' }
if ($Store -eq 'File') { $mode += '-file' }

$psi = [Diagnostics.ProcessStartInfo]::new($java)
foreach ($arg in @('-cp', $jar.FullName, '-Dloader.main=com.dlu.lmsmobile.tools.DemoAccountsCli',
        'org.springframework.boot.loader.launch.PropertiesLauncher', $mode)) { $psi.ArgumentList.Add($arg) }
if ($Store -eq 'File') { $psi.ArgumentList.Add($accountsFile) }
if ($Init -and $Logins) { $psi.ArgumentList.Add((@($Logins | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ }) -join ',')) }
# Kết nối chỉ nằm trong môi trường của tiến trình con.
$psi.Environment['DB_URL'] = [string]$config.DB_URL
$psi.Environment['DB_USERNAME'] = [string]$config.DB_USERNAME
$psi.Environment['DB_PASSWORD'] = [string]$config.DB_PASSWORD
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError = $true
$psi.UseShellExecute = $false
$psi.StandardOutputEncoding = [Text.Encoding]::UTF8
$config = $null
$proc = [Diagnostics.Process]::Start($psi)
$text = $proc.StandardOutput.ReadToEnd()
$null = $proc.StandardError.ReadToEnd()   # Spring launcher noise; never echoed (could carry connection details)
$proc.WaitForExit()
$text -split "`r?`n" | Where-Object { $_ } | ForEach-Object { Write-Output $_ }
if ($Init -and $proc.ExitCode -eq 0) {
    Write-Host 'Tiếp: khởi động lại backend trong cùng cửa sổ có DEMO_MODE=on (.\tools\Stop-Demo.ps1; .\tools\Start-Demo.ps1 -Database real).' -ForegroundColor Yellow
    Write-Host 'Sau buổi bảo vệ: .\tools\Demo-Accounts.ps1 -Revoke; Remove-Item Env:DEMO_MODE, Env:DLU_TEST_PASSWORD' -ForegroundColor Yellow
}
exit $proc.ExitCode
