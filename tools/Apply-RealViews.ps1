[CmdletBinding()]
param([int]$Port = 55432)
$ErrorActionPreference = 'Stop'
# Owner chạy một lần trên lms_mobile_group_real: tạo các view chỉ đọc mới + GRANT SELECT cho lms_group_app.
#   database\real\45_grade_weights.sql : dự báo dùng trọng số Moodle (owner duyệt 13/11)
#   database\real\46_course_terms.sql  : màn Học kỳ (học kỳ và mã học phần của khóa LMS)
# Không sửa vùng lms, không đổi dữ liệu. Chạy lại được nhiều lần.
# Mật khẩu postgres gõ ở ô ẩn, chỉ nằm trong tiến trình. Không in dữ liệu. Khởi động lại backend sau khi chạy.
$psql = 'D:\DLU-LMS\Toolchains\pgsql-18-verified\bin\psql.exe'
$sqls = @('45_grade_weights.sql', '46_course_terms.sql') | ForEach-Object { Join-Path (Split-Path $PSScriptRoot) "database\real\$_" }
$secure = Read-Host -AsSecureString "Mật khẩu role postgres (cụm 127.0.0.1:$Port)"
$env:PGPASSWORD = [Net.NetworkCredential]::new('', $secure).Password
try {
    foreach ($sql in $sqls) {
        & $psql -X -h 127.0.0.1 -p $Port -U postgres -d lms_mobile_group_real -v ON_ERROR_STOP=1 -q -f $sql
        if ($LASTEXITCODE -ne 0) { throw "psql exit $LASTEXITCODE ($sql)" }
    }
    $t = & $psql -X -h 127.0.0.1 -p $Port -U postgres -d lms_mobile_group_real -tA -c "SELECT count(term_key) || '/' || count(*) FROM derived.course_terms"
    Write-Host "derived.course_terms: xác định học kỳ $t khóa." -ForegroundColor Green
    $n = & $psql -X -h 127.0.0.1 -p $Port -U postgres -d lms_mobile_group_real -tA -c "SELECT count(*) FILTER (WHERE weight > 0) || '/' || count(*) FROM derived.grade_item_weights"
    Write-Host "XONG: derived.grade_item_weights có trọng số > 0 cho $n mục điểm. Khởi động lại backend." -ForegroundColor Green
} finally {
    Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
    $secure.Dispose()
}
