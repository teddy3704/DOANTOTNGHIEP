[CmdletBinding()]
param([int]$Port = 55432)
$ErrorActionPreference = 'Stop'
# BƯỚC TỐI THIỂU CHO OWNER (một lần, trong cửa sổ PowerShell thường; không qua chat):
# gõ mật khẩu role postgres của cụm 127.0.0.1:<Port> vào ô ẩn. Script ghi đúng một dòng
#   127.0.0.1:<Port>:*:postgres:<mật khẩu>
# vào %APPDATA%\postgresql\pgpass.conf (vị trí mặc định của libpq), chỉ cho tài khoản Windows hiện tại đọc, rồi thử
# `SELECT 1` bằng psql -w. Không in mật khẩu. Sau đó agent tự chạy: .\tools\Complete-AdminSteps.ps1 -NonInteractive
# Gỡ: xóa dòng đó hoặc tệp %APPDATA%\postgresql\pgpass.conf.
$psql = 'D:\DLU-LMS\Toolchains\pgsql-18-verified\bin\psql.exe'
$dir = Join-Path $env:APPDATA 'postgresql'
$file = Join-Path $dir 'pgpass.conf'
$secure = Read-Host -AsSecureString "Mật khẩu role postgres (cụm 127.0.0.1:$Port)"
$pw = [Net.NetworkCredential]::new('', $secure).Password
$secure.Dispose()
if (-not $pw) { throw 'Không có mật khẩu; không thay đổi gì.' }
# pgpass escaping: backslash and colon.
$esc = $pw.Replace('\', '\\').Replace(':', '\:')
$line = "127.0.0.1:${Port}:*:postgres:$esc"
New-Item -ItemType Directory -Force $dir | Out-Null
$keep = @()
if (Test-Path -LiteralPath $file) { $keep = @(Get-Content -LiteralPath $file | Where-Object { $_ -notlike "127.0.0.1:${Port}:*:postgres:*" }) }
[IO.File]::WriteAllLines($file, @($keep + $line), [Text.UTF8Encoding]::new($false))
$pw = $null; $esc = $null; $line = $null
# Only the current user may read it.
$acl = Get-Acl -LiteralPath $file
$acl.SetAccessRuleProtection($true, $false)
foreach ($r in @($acl.Access)) { [void]$acl.RemoveAccessRule($r) }
$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.WindowsIdentity]::GetCurrent().Name, 'FullControl', 'Allow'))
Set-Acl -LiteralPath $file -AclObject $acl
$ok = & $psql -X -w -h 127.0.0.1 -p $Port -U postgres -d postgres -tAc 'SELECT 1' 2>$null
if ($LASTEXITCODE -eq 0 -and "$ok".Trim() -eq '1') {
    Write-Host "OK: pgpass.conf dùng được cho postgres@127.0.0.1:$Port. Agent có thể chạy .\tools\Complete-AdminSteps.ps1 -NonInteractive" -ForegroundColor Green
} else {
    Write-Host 'Mật khẩu chưa đúng (psql -w không đăng nhập được). Chạy lại script để ghi đè dòng này.' -ForegroundColor Red
    exit 1
}
