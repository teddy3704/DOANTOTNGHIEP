<#
  28/11 (P6) — Kiểm tra sức khỏe trước/trong buổi bảo vệ: mỗi thành phần ĐẠT / KHÔNG ĐẠT, mã thoát 0 khi tất cả đạt.
  Chỉ đọc: không sửa CSDL, không đăng nhập, không in bí mật hay dữ liệu.
    tools\Test-DemoHealth.ps1                         # emulator, APK bảo vệ, real_v4
    tools\Test-DemoHealth.ps1 -NoDevice               # chỉ PG + backend
    tools\Test-DemoHealth.ps1 -Apk <tệp .apk>         # so SHA với bản khác
#>
[CmdletBinding()]
param(
    [string]$Apk = 'D:\DLU-LMS\Artifacts\real\dlu-lms-group-defense.apk',
    [string]$ExpectedAsOf = '2026-11-12T13:51:03Z',
    [switch]$NoDevice,
    # Kiểm ngược lại: tài khoản thật phải TẮT.
    [switch]$NoRealAccounts
)
$ErrorActionPreference = 'Continue'
$api = 'http://127.0.0.1:8081/api/v1'
$adb = 'D:\DLU-LMS\Android\Sdk\platform-tools\adb.exe'
$pgReady = 'D:\DLU-LMS\Toolchains\pgsql-18-verified\bin\pg_isready.exe'
$package = 'com.example.lms_mobile_app'
$rows = [Collections.Generic.List[object]]::new()
function Row([string]$what, [bool]$ok, [string]$detail) {
    $rows.Add([pscustomobject]@{ 'Thành phần' = $what; 'Kết quả' = $(if ($ok) { 'ĐẠT' } else { 'KHÔNG ĐẠT' }); 'Chi tiết' = $detail })
}

# 1. PostgreSQL 55499
& $pgReady -h 127.0.0.1 -p 55499 -q 2>$null
Row 'PostgreSQL 55499' ($LASTEXITCODE -eq 0) $(if ($LASTEXITCODE -eq 0) { 'nhận kết nối' } else { 'không trả lời: tools\Start-Demo.ps1' })

# 2. Backend + CSDL + đồng hồ dữ liệu
$h = $null
try { $h = Invoke-RestMethod "$api/health" -TimeoutSec 10 } catch { }
Row 'Backend 8081 /health' ($h -and $h.status -eq 'UP') $(if ($h) { "status $($h.status), CSDL $($h.database), dữ liệu $($h.dataProfile)" } else { 'không trả lời' })
$asOfOk = $h -and $h.dataAsOf -and ([datetime]$h.dataAsOf).ToUniversalTime() -eq ([datetime]$ExpectedAsOf).ToUniversalTime()
Row 'Dữ liệu real_v4 (mốc 12/11/2026 20:51)' $asOfOk $(if ($h -and $h.dataAsOf) { 'mốc ' + ([datetime]$h.dataAsOf).ToUniversalTime().AddHours(7).ToString('dd/MM/yyyy HH:mm:ss') + ' giờ VN' } else { 'backend không trả mốc dữ liệu: không phải real_v4 hoặc bản backend cũ' })

# 3. Đăng nhập bằng tài khoản thật (app.user_accounts, DEMO_MODE=on) — 28/11: buổi bảo vệ dùng tài khoản thật.
$m = $null
try { $m = Invoke-RestMethod "$api/auth/mode" -TimeoutSec 10 } catch { }
$wantAccounts = -not $NoRealAccounts
Row $(if ($wantAccounts) { 'Đăng nhập tài khoản thật bật' } else { 'Đăng nhập tài khoản thật tắt' }) ($m -and $m.demoMode -eq $wantAccounts) $(if ($m) { "demoMode = $($m.demoMode)" } else { 'không đọc được /auth/mode' })

if (-not $NoDevice) {
    # 4. Thiết bị
    $serial = ((& $adb devices 2>$null) | Select-String '^(\S+)\s+device$' | Select-Object -First 1)
    $serial = if ($serial) { $serial.Matches[0].Groups[1].Value } else { $null }
    $boot = if ($serial) { ((& $adb -s $serial shell getprop sys.boot_completed 2>$null) -join '').Trim() } else { '' }
    Row 'Thiết bị Android' ($boot -eq '1') $(if ($serial) { "$serial, boot_completed=$boot" } else { 'không thấy thiết bị (adb devices)' })
    # 5. Chuyển tiếp cổng
    $rev = if ($serial) { (& $adb -s $serial reverse --list 2>$null) -join '; ' } else { '' }
    Row 'adb reverse 8081' ($rev -match 'tcp:8081') $(if ($rev) { $rev } else { 'chưa có: adb reverse tcp:8081 tcp:8081' })
    # 6. Đúng bản cài
    $want = if (Test-Path -LiteralPath $Apk) { (Get-FileHash -LiteralPath $Apk -Algorithm SHA256).Hash } else { $null }
    $path = if ($serial) { ((& $adb -s $serial shell pm path $package 2>$null) -join '') -replace '^package:', '' } else { '' }
    $have = if ($path) { ((((& $adb -s $serial shell sha256sum $path.Trim() 2>$null) -join '') -split '\s+')[0]).ToUpper() } else { '' }
    $detail = if (-not $want) { "thiếu tệp $Apk" } elseif (-not $have) { 'ứng dụng chưa cài' } else { "máy $($have.Substring(0, 12)) · tệp $($want.Substring(0, 12))" }
    Row 'APK trên máy = bản bảo vệ' ($want -and $have -eq $want) $detail
}

$rows | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
$bad = @($rows | Where-Object { $_.'Kết quả' -ne 'ĐẠT' }).Count
Write-Host $(if ($bad -eq 0) { 'KẾT LUẬN: ĐẠT' } else { "KẾT LUẬN: KHÔNG ĐẠT ($bad thành phần)" }) -ForegroundColor $(if ($bad -eq 0) { 'Green' } else { 'Yellow' })
exit $bad
