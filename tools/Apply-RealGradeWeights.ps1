[CmdletBinding()]
param([int]$Port = 55432)
$ErrorActionPreference = 'Stop'
# TINH-GON: owner chạy một lần để dự báo dùng trọng số Moodle (database\real\45_grade_weights.sql).
# Chỉ tạo view derived.grade_item_weights + GRANT SELECT cho lms_group_app trên lms_mobile_group_real.
# Mật khẩu postgres gõ ở ô ẩn, chỉ nằm trong tiến trình. Không in dữ liệu. Khởi động lại backend sau khi chạy.
$psql = 'D:\DLU-LMS\Toolchains\pgsql-18-verified\bin\psql.exe'
$sql = Join-Path (Split-Path $PSScriptRoot) 'database\real\45_grade_weights.sql'
$secure = Read-Host -AsSecureString "Mật khẩu role postgres (cụm 127.0.0.1:$Port)"
$env:PGPASSWORD = [Net.NetworkCredential]::new('', $secure).Password
try {
    & $psql -X -h 127.0.0.1 -p $Port -U postgres -d lms_mobile_group_real -v ON_ERROR_STOP=1 -q -f $sql
    if ($LASTEXITCODE -ne 0) { throw "psql exit $LASTEXITCODE" }
    $n = & $psql -X -h 127.0.0.1 -p $Port -U postgres -d lms_mobile_group_real -tA -c "SELECT count(*) FILTER (WHERE weight > 0) || '/' || count(*) FROM derived.grade_item_weights"
    Write-Host "XONG: derived.grade_item_weights có trọng số > 0 cho $n mục điểm. Khởi động lại backend." -ForegroundColor Green
} finally {
    Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
    $secure.Dispose()
}
