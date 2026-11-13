[CmdletBinding(DefaultParameterSetName = 'Check')]
param(
    [Parameter(ParameterSetName = 'Init', Mandatory)][switch]$Init,
    [Parameter(ParameterSetName = 'Check')][switch]$Check,
    [Parameter(ParameterSetName = 'Revoke', Mandatory)][switch]$Revoke,
    # Tài khoản thật của nhóm được mở cho hội đồng (chỉ trong danh sách của Set-DemoPasswords.ps1).
    [Parameter(ParameterSetName = 'Init')][string[]]$Logins = @('2212472', 'ngaptt')
)
$ErrorActionPreference = 'Stop'
# TINH-GON A3 — tài khoản thử cho hội đồng, CHỈ là tài khoản đăng nhập của ỨNG DỤNG (hash BCrypt trong
# .local\backend.json, khối AUTH_REAL). Không đụng mật khẩu Moodle, Portal hay PostgreSQL.
#   -Init   : cần $env:DEMO_MODE = 'on' (mặc định tắt → từ chối). Lưu bản sao khối AUTH_REAL hiện có, rồi đặt MỘT mật khẩu
#             chung (owner gõ ở ô ẩn) cho các tài khoản -Logins qua tools\Set-DemoPasswords.ps1.
#   -Check  : chỉ in số tổng (có đang mở tài khoản thử không, bao nhiêu tài khoản, mở lúc nào).
#   -Revoke : khôi phục khối AUTH_REAL trước khi mở; xóa dấu tài khoản thử. Khởi động lại backend sau -Init và -Revoke.
# Không in mật khẩu, không in hash, không ghi mật khẩu vào log. Điều kiện dùng: docs\HUONG_DAN_DEMO_AN_TOAN.md.
$root = Split-Path $PSScriptRoot
$path = Join-Path $root '.local\backend.json'
if (-not (Test-Path -LiteralPath $path)) { throw 'Không thấy .local\backend.json.' }
function Read-Config { [IO.File]::ReadAllText($path) | ConvertFrom-Json }
function Write-Config($c) { [IO.File]::WriteAllText($path, ($c | ConvertTo-Json -Depth 10), [Text.UTF8Encoding]::new($false)) }

if ($Init) {
    if ($env:DEMO_MODE -ne 'on') {
        Write-Host 'TỪ CHỐI: DEMO_MODE đang tắt. Chỉ bật khi cô hướng dẫn đã đồng ý (xem docs\HUONG_DAN_DEMO_AN_TOAN.md):' -ForegroundColor Red
        Write-Host '  $env:DEMO_MODE = ''on''; .\tools\Demo-Accounts.ps1 -Init' -ForegroundColor Red
        exit 2
    }
    $c = Read-Config
    if ($c.DEMO_ACCOUNTS) { throw 'Tài khoản thử đang mở. Chạy -Revoke trước khi -Init lại.' }
    $backup = if ($c.AUTH_REAL) { $c.AUTH_REAL } else { $null }
    $s1 = Read-Host -AsSecureString 'Mật khẩu chung cho tài khoản thử (8–128 ký tự)'
    $s2 = Read-Host -AsSecureString 'Nhập lại'
    $p1 = [Net.NetworkCredential]::new('', $s1).Password
    $p2 = [Net.NetworkCredential]::new('', $s2).Password
    $s1.Dispose(); $s2.Dispose()
    if ($p1 -ne $p2) { throw 'Hai lần nhập không khớp; không thay đổi gì.' }
    if ($p1.Length -lt 8 -or $p1.Length -gt 128) { throw 'Mật khẩu cần 8–128 ký tự; không thay đổi gì.' }
    $list = @($Logins | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    # Tệp tạm ngoài repo, chỉ tồn tại trong lúc băm; xóa ngay trong finally.
    $tmp = Join-Path 'D:\DLU-LMS\Temp' ("demo-acc-" + [guid]::NewGuid().ToString('N') + '.txt')
    try {
        [IO.File]::WriteAllLines($tmp, @($list | ForEach-Object { $p1 }))
        & (Join-Path $PSScriptRoot 'Set-DemoPasswords.ps1') -Database real -Logins ($list -join ',') -PasswordFile $tmp | Out-Null
        if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) { throw "Set-DemoPasswords lỗi (exit $LASTEXITCODE)." }
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force }
        $p1 = $null; $p2 = $null
    }
    $c = Read-Config
    $c | Add-Member -NotePropertyName DEMO_ACCOUNTS -NotePropertyValue ([pscustomobject]@{
        createdAt = (Get-Date).ToString('yyyy-MM-dd HH:mm'); count = $list.Count; previous = $backup }) -Force
    Write-Config $c
    Write-Host "ĐÃ MỞ $($list.Count) tài khoản thử. Khởi động lại backend. Sau buổi bảo vệ: .\tools\Demo-Accounts.ps1 -Revoke" -ForegroundColor Yellow
    exit 0
}

if ($Revoke) {
    $c = Read-Config
    if (-not $c.DEMO_ACCOUNTS) { Write-Host 'Không có tài khoản thử đang mở. Không thay đổi gì.'; exit 0 }
    $prev = $c.DEMO_ACCOUNTS.previous
    if ($prev) { $c | Add-Member -NotePropertyName AUTH_REAL -NotePropertyValue $prev -Force }
    else { $c.PSObject.Properties.Remove('AUTH_REAL') }
    $c.PSObject.Properties.Remove('DEMO_ACCOUNTS')
    Write-Config $c
    Write-Host 'ĐÃ THU HỒI tài khoản thử (khôi phục đăng nhập trước buổi bảo vệ). Khởi động lại backend.' -ForegroundColor Green
    exit 0
}

# -Check (mặc định): chỉ số tổng.
$c = Read-Config
$users = @($c.AUTH_REAL.users)
Write-Output ("DEMO_MODE (tiến trình này): {0}" -f $(if ($env:DEMO_MODE -eq 'on') { 'bật' } else { 'tắt' }))
Write-Output ("Tài khoản đăng nhập ứng dụng trên dữ liệu thật: {0} (sinh viên {1}, giảng viên {2})" -f $users.Count,
    @($users | Where-Object { $_.role -eq 'STUDENT' }).Count, @($users | Where-Object { $_.role -eq 'TEACHER' }).Count)
if ($c.DEMO_ACCOUNTS) {
    Write-Output ("Tài khoản thử: ĐANG MỞ ({0} tài khoản, từ {1}). Nhớ chạy -Revoke sau buổi bảo vệ." -f $c.DEMO_ACCOUNTS.count, $c.DEMO_ACCOUNTS.createdAt)
} else {
    Write-Output 'Tài khoản thử: không mở.'
}
