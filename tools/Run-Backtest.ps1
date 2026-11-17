[CmdletBinding()]
param(
    # Folder for the aggregate report. Must be OUTSIDE the repository (personal data rule).
    [string]$OutDir = 'D:\DLU-LMS\RealData\danh-gia',
    [int]$Port = 55432,
    # Cụm sao chép dùng một lần (trust, ví dụ 55499 tại D:\DLU-LMS\RealData\pgtest): không hỏi mật khẩu.
    [switch]$NoPasswordPrompt
)
$ErrorActionPreference = 'Stop'
# TINH-GON giai đoạn 1 — đánh giá độ chính xác trên dữ liệu thật, MỘT lệnh, CHỈ ĐỌC.
# Owner gõ mật khẩu role postgres vào ô ẩn (SecureString); mật khẩu chỉ ở trong tiến trình này.
# Kết nối READ ONLY (setReadOnly + SET TRANSACTION READ ONLY), một giao dịch, rollback khi xong.
# Không tạo bảng, không ghi CSDL, không đụng demo/dev. Báo cáo (chỉ số tổng): $OutDir\danh-gia-do-chinh-xac.md
# Code: backend\src\test\java\com\dlu\lmsmobile\service\AccuracyBacktest*.java
. (Join-Path $PSScriptRoot 'Use-LocalToolchain.ps1')
$root = Split-Path $PSScriptRoot
$full = [IO.Path]::GetFullPath($OutDir)
if ($full.StartsWith([IO.Path]::GetFullPath($root), [StringComparison]::OrdinalIgnoreCase)) { throw 'OutDir phải nằm ngoài repo.' }
New-Item -ItemType Directory -Force -Path $full | Out-Null

$secure = if ($NoPasswordPrompt) { New-Object Security.SecureString } else { Read-Host -AsSecureString "Mật khẩu role postgres (cụm 127.0.0.1:$Port, chỉ đọc)" }
$env:BACKTEST_DB_URL = "jdbc:postgresql://127.0.0.1:$Port/lms_mobile_group_real"
$env:BACKTEST_DB_USER = 'postgres'
$env:BACKTEST_DB_PASSWORD = [Net.NetworkCredential]::new('', $secure).Password
$env:BACKTEST_OUT = $full
$t0 = Get-Date
try {
    Push-Location (Join-Path $root 'backend')
    $log = Join-Path $full "backtest-$(Get-Date -Format yyyyMMdd-HHmmss).log"
    & $groupMaven -q $groupMavenCache '-Dtest=AccuracyBacktestIT' '-Dsurefire.failIfNoSpecifiedTests=false' test *> $log
    $code = $LASTEXITCODE
    Pop-Location
    $sec = [math]::Round(((Get-Date) - $t0).TotalSeconds)
    if ($code -ne 0) {
        Write-Host "LỖI (exit $code, $sec s). Xem $log (không có mật khẩu trong log)." -ForegroundColor Red
    } else {
        Write-Host "XONG ($sec s). Báo cáo: $(Join-Path $full 'danh-gia-do-chinh-xac.md')" -ForegroundColor Green
    }
} finally {
    Remove-Item Env:BACKTEST_DB_PASSWORD, Env:BACKTEST_DB_URL, Env:BACKTEST_DB_USER, Env:BACKTEST_OUT -ErrorAction SilentlyContinue
    $secure.Dispose()
}
