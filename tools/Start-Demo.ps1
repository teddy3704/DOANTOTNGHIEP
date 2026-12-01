[CmdletBinding()]
param(
    # REAL-DATA-2: default 'real' = the imported real Moodle export (lms_mobile_group_real); -Target demo = rescue.
    # 15/11: real_v2 = lms_mobile_group_real_v2 (real + other-faculty classes). Not the default until the owner decides.
    # 28/11 (P6): mặc định real_v4 = dữ liệu dùng khi bảo vệ (bản xuất LMS 12/11/2026, đồng hồ dữ liệu), cụm 55499.
    [Alias('Target')][ValidateSet('demo', 'dev', 'real', 'real_v2', 'real_v3', 'real_v4')][string]$Database = 'real_v4',
    # 21/11: điểm danh trên app ở chế độ dữ liệu thử (xem Start-LocalBackend.ps1 -AttendanceTestData).
    [switch]$AttendanceTestData,
    [string]$Avd = 'DLU_LMS_Pixel',
    # Installed only when the app is missing on the device; default = latest archived debug APK.
    [string]$Apk = '',
    [switch]$NoEmulator,
    # FINAL-F2: demo on a real phone over USB instead of the emulator. The backend still listens on
    # 127.0.0.1 only; the phone reaches it through `adb reverse`.
    [switch]$PhysicalDevice,
    # TINH-GON C2: luôn ẩn danh sinh viên ("SV nn") trên mọi màn giảng viên, ứng dụng không tắt được.
    # Dùng khi trình chiếu mà chưa có sự đồng ý của cô hướng dẫn.
    [switch]$ForceAnonymize,
    # 28/11 (P6): trên real_v4 mặc định LUÔN ẩn danh màn giảng viên ("SV nn") vì là buổi trình chiếu;
    # -AllowNames chỉ dùng khi cô hướng dẫn đã đồng ý cho hiện họ tên/MSSV.
    [switch]$AllowNames,
    # 28/11 (chủ dự án): buổi bảo vệ đăng nhập bằng TÀI KHOẢN THẬT (MSSV / tên đăng nhập LMS của người dùng trong dữ liệu
    # thật, app.user_accounts tạo bởi tools\Demo-Accounts.ps1 -Init). Trên real_v4 mặc định BẬT (DEMO_MODE=on cho backend);
    # -NoRealAccounts để tắt.
    [switch]$NoRealAccounts
)
$ErrorActionPreference = 'Stop'
# V2-O1 demo launcher. Every long-running service gets its OWN PowerShell window (Start-Process), so
# nothing depends on the console or Claude session that ran this script. Order:
#   0 checks -> 1 PostgreSQL -> 2 wait 55432 -> 3 backend -> 4 wait /health UP -> 5 emulator (C >= 15 GiB)
#   -> 6 wait boot -> 7 adb reverse -> 8 open the app.
# -PhysicalDevice: step 5 waits for a USB phone instead of starting the emulator; step 8 installs the
# final APK when the phone does not have it yet.
# Steps already running are reused. No secret or row data is printed. Stop with tools\Stop-Demo.ps1.

$root = Split-Path $PSScriptRoot
$tools = $PSScriptRoot
$sdk = 'D:\DLU-LMS\Android\Sdk'
$adb = Join-Path $sdk 'platform-tools\adb.exe'
$emulatorExe = Join-Path $sdk 'emulator\emulator.exe'
$pgBin = 'D:\DLU-LMS\Toolchains\pgsql-18-verified\bin'
$api = 'http://127.0.0.1:8081/api/v1'
$package = 'com.example.lms_mobile_app'
$pidFile = Join-Path $root '.local\demo-pids.json'
$shell = (Get-Command pwsh -ErrorAction SilentlyContinue).Source
if (-not $shell) { $shell = (Get-Command powershell).Source }

function Step([string]$n, [string]$text) { Write-Host "[$n] $text" -ForegroundColor Cyan }
function Ok([string]$text) { Write-Host "      OK  $text" -ForegroundColor Green }
function Fail([string]$text, [string]$hint) {
    Write-Host "      LỖI $text" -ForegroundColor Red
    Write-Host "      Cách xử lý: $hint" -ForegroundColor Yellow
    exit 1
}
function FreeC { [math]::Round((Get-PSDrive C).Free / 1GB, 1) }

function Save-Pid([string]$name, [int]$id) {
    $map = @{}
    if (Test-Path -LiteralPath $pidFile) {
        try { (Get-Content -Raw -LiteralPath $pidFile | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $map[$_.Name] = $_.Value } } catch { }
    }
    $map[$name] = $id
    $map | ConvertTo-Json | Set-Content -LiteralPath $pidFile -Encoding utf8
}

# Opens a separate, persistent PowerShell window running $command; returns the window process.
function Open-Window([string]$title, [string]$command) {
    $full = "`$Host.UI.RawUI.WindowTitle = '$title'; $command"
    Start-Process -FilePath $shell -ArgumentList @('-NoExit', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $full) -PassThru
}

function Test-Port([int]$port) {
    $client = [Net.Sockets.TcpClient]::new()
    try { return $client.ConnectAsync('127.0.0.1', $port).Wait(1000) -and $client.Connected } catch { return $false } finally { $client.Dispose() }
}

# REAL-DATA-2: /health is public (status only); no sign-in is needed, so this works on real where the
# passwordless demo login is refused.
function Get-Health {
    try { return Invoke-RestMethod -Uri "$api/health" -TimeoutSec 10 } catch { return $null }
}

# Serial of the target device (emulator or USB phone), or $null.
# adb writes progress to stderr ("daemon not running; starting now", monkey, install, pull). Under
# Windows PowerShell 5.1 with ErrorActionPreference=Stop that stderr becomes a terminating
# NativeCommandError even with 2>$null, so adb runs with Continue and its stderr is dropped;
# success is judged by $LASTEXITCODE and stdout only.
function Invoke-Adb {
    $ErrorActionPreference = 'Continue'
    & $adb @args 2>$null | ForEach-Object { "$_" }
}
function Get-Serial {
    $pattern = if ($PhysicalDevice) { '^(?!emulator-)(\S+)\s+device$' } else { '^(emulator-\d+)\s+device$' }
    $m = (Invoke-Adb devices) | Select-String $pattern | Select-Object -First 1
    if ($m) { $m.Matches[0].Groups[1].Value } else { $null }
}
function Get-Devices { Get-Serial }
function Adb { Invoke-Adb -s $script:serial @args }

$finalApk = 'D:\DLU-LMS\Artifacts\final\dlu-lms-group-final-debug.apk'
$deviceName = 'chưa có'
$isRealDb = $Database -in @('real', 'real_v2', 'real_v3', 'real_v4')
# 01/12 (chủ dự án): không ép ẩn danh nữa; công tắc "Chế độ trình chiếu" trong app quyết định (tắt = MSSV thật, bật = "SV nn").
# -ForceAnonymize vẫn dùng được khi muốn ép ẩn danh bất kể công tắc; -AllowNames giữ để tương thích, không còn tác dụng.
# real_v3 is on the separate test cluster (D:\DLU-LMS\RealData\pgtest\data, port 55499).
$pgPort = if ($Database -in 'real_v3', 'real_v4') { 55499 } else { 55432 }

# ---------------------------------------------------------------- 0. checks
Step '0/8' "Kiểm tra cấu hình (DB $Database, Portal, ổ C)"
if ((FreeC) -lt 15) { Fail "Ổ C còn $(FreeC) GiB (< 15)" 'Dọn ổ C (Thùng rác, %TEMP%, bản tải về) rồi chạy lại.' }
if ((FreeC) -lt 22) { Write-Host "      CẢNH BÁO ổ C còn $(FreeC) GiB (< 22): emulator có thể làm pagefile tăng ~6 GiB. Nên dọn trước buổi bảo vệ." -ForegroundColor Yellow }
$config = Join-Path $root '.local\backend.json'
if (-not (Test-Path -LiteralPath $config)) { Fail 'Thiếu .local\backend.json' 'Chạy tools\New-LocalBackendConfig.ps1 (owner).' }
& (Join-Path $tools 'Set-LocalBackendDatabase.ps1') -Target $Database | Out-Null
$cfg = [IO.File]::ReadAllText($config) | ConvertFrom-Json
# REAL-DATA-2: on real the Portal API (simulated data) is off by design; transcript comes from the student's file.
$portalOn = $cfg.PORTAL -and $cfg.PORTAL.enabled -eq $true -and -not $isRealDb
$portalBase = if ($portalOn) { [string]$cfg.PORTAL.baseUrl } else { '' }
$cfg = $null

# POLISH-4: read-only readiness checks for the defense room. They only warn; nothing on Windows is changed.
$issues = [Collections.Generic.List[string]]::new()
function Warn([string]$text) { Write-Host "      CẢNH BÁO $text" -ForegroundColor Yellow; $issues.Add($text) }
if ((FreeC) -lt 22) { $issues.Add("Ổ C còn $(FreeC) GiB (< 22)") }
try {
    $battery = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction Stop)
    # BatteryStatus 1 = discharging (on battery); 2 = on AC power.
    if ($battery.Count -gt 0 -and @($battery | Where-Object { $_.BatteryStatus -eq 1 }).Count -gt 0) {
        Warn "Máy đang chạy pin ($([int]($battery | Measure-Object EstimatedChargeRemaining -Average).Average)%): cắm sạc trước khi demo"
    }
} catch { }
$rebootKeys = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired',
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
$pendingRename = $null
try {
    $pendingRename = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' `
        -Name PendingFileRenameOperations -ErrorAction Stop).PendingFileRenameOperations
} catch { }
if (@($rebootKeys | Where-Object { Test-Path $_ }).Count -gt 0 -or $pendingRename) {
    Warn 'Windows đang chờ khởi động lại (cập nhật): khởi động lại máy TRƯỚC buổi demo, không để nó tự khởi động giữa chừng'
}
if ($portalOn -and $portalBase) {
    try {
        Invoke-WebRequest -Uri $portalBase -Method Head -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop | Out-Null
    } catch {
        # Any HTTP answer (even 404/405) means the Portal host is reachable; only a timeout/DNS/connect error is a problem.
        if (-not $_.Exception.Response) { Warn 'Không có internet hoặc Portal không trả lời trong 5 s: phần Học vụ/Lớp cố vấn có thể không chạy' }
    }
}
Ok "backend.json -> lms_mobile_group_$Database; Portal: $(if ($portalOn) { 'bật' } elseif ($isRealDb) { 'TẮT trên real (Học vụ đọc bảng điểm sinh viên nhập)' } else { 'TẮT (màn Học vụ sẽ báo chưa kết nối)' })"
if ($PhysicalDevice -and $NoEmulator) { Fail '-PhysicalDevice và -NoEmulator không dùng chung' 'Chọn một trong hai.' }
if (-not (Test-Path $adb) -and -not $NoEmulator) { Fail "Không thấy adb ở $adb" 'Kiểm tra Android SDK tại D:\DLU-LMS\Android\Sdk.' }

# ---------------------------------------------------------------- 1-2. PostgreSQL
Step '1/8' "PostgreSQL 127.0.0.1:$pgPort"
if (Test-Port $pgPort) {
    Ok 'đang chạy, dùng lại'
} else {
    if ((FreeC) -lt 15) { Fail "Ổ C còn $(FreeC) GiB (< 15)" 'Dọn ổ C (Thùng rác, %TEMP%, bản tải về) rồi chạy lại.' }
    if ($pgPort -eq 55499) {
        # 23/11: cụm thử 55499 chạy TÁCH RỜI (console ẩn riêng, không gắn cửa sổ/terminal nào). Trước đây nó nằm trong
        # cửa sổ 'DLU Demo - PostgreSQL': đóng cửa sổ hoặc Stop-Demo (kill cửa sổ) làm PostgreSQL chết không sạch
        # (pg.log: 0xC000013A). Dừng đúng cách: Stop-Demo (pg_ctl stop -m fast). Không dùng -Wait (chờ cả cây tiến trình).
        $env:TEMP = 'D:\DLU-LMS\Temp'; $env:TMP = $env:TEMP
        Start-Process -FilePath (Join-Path $pgBin 'pg_ctl.exe') -WindowStyle Hidden -ArgumentList @(
            '-D', 'D:\DLU-LMS\RealData\pgtest\data', '-l', 'D:\DLU-LMS\RealData\pgtest\pg.log', '-w', 'start') | Out-Null
        Ok 'khởi động PostgreSQL 55499 tách rời (log D:\DLU-LMS\RealData\pgtest\pg.log)'
    } else {
        $p = Open-Window 'DLU Demo - PostgreSQL' "& '$tools\Use-LocalPostgres.ps1' -Action Start"
        Save-Pid 'postgresWindow' $p.Id
        Ok "mở cửa sổ PostgreSQL (PID $($p.Id))"
    }
}
Step '2/8' 'Chờ PostgreSQL nhận kết nối'
$ready = $false
for ($i = 0; $i -lt 60 -and -not $ready; $i++) {
    & (Join-Path $pgBin 'pg_isready.exe') -h 127.0.0.1 -p $pgPort -q
    if ($LASTEXITCODE -eq 0) { $ready = $true } else { Start-Sleep 1 }
}
if (-not $ready) { Fail 'PostgreSQL không sẵn sàng sau 60 s' "Xem cửa sổ 'DLU Demo - PostgreSQL' và D:\DLU-LMS\PostgreSQL\logs\pg_ctl.log; nếu báo cổng bận: Stop-Demo.ps1 rồi chạy lại." }
Ok 'accepting connections'

# ---------------------------------------------------------------- 3-4. backend
Step '3/8' 'Backend 127.0.0.1:8081'
if (Test-Port 8081) {
    Ok 'cổng 8081 đã có tiến trình, dùng lại (nếu là bản cũ: Stop-Demo.ps1 rồi chạy lại)'
} else {
    $accounts = if ($Database -eq 'real_v4' -and -not $NoRealAccounts) { "`$env:DEMO_MODE = 'on'; " } else { "`$env:DEMO_MODE = `$null; " }
    $p = Open-Window 'DLU Demo - Backend' "$accounts& '$tools\Start-LocalBackend.ps1' -DemoCache$(if ($ForceAnonymize) { ' -ForceAnonymize' })$(if ($AttendanceTestData) { ' -AttendanceTestData' })"
    Save-Pid 'backendWindow' $p.Id
    Ok "mở cửa sổ Backend (PID $($p.Id)); lần đầu Maven có thể mất 1-2 phút"
}
Step '4/8' 'Chờ /api/v1/health = UP'
$health = $null
for ($i = 0; $i -lt 90 -and -not ($health -and $health.status -eq 'UP'); $i++) { Start-Sleep 2; $health = Get-Health }
if (-not ($health -and $health.status -eq 'UP')) { Fail 'Backend chưa UP sau 180 s' "Xem cửa sổ 'DLU Demo - Backend' (lỗi DB/mật khẩu sẽ in ở đó)." }
Ok "status UP, database $($health.database), portal $($health.portal)"
if ($isRealDb) {
    Ok "backend tự làm nóng cache cho các tài khoản đăng nhập (xem 'làm nóng' ở bảng SẴN SÀNG)"
}
if ($portalOn -and $health.portal -ne 'UP') { Write-Host "      CẢNH BÁO Portal = $($health.portal): màn Học vụ sẽ báo chưa kết nối; phần LMS vẫn chạy." -ForegroundColor Yellow }

$portalState = if (-not $portalOn) { 'TẮT' } elseif ($health.portal -eq 'UP') { 'UP' } else { "DOWN ($($health.portal))" }
if ($portalOn -and $health.portal -ne 'UP') { $issues.Add("Portal $($health.portal): bỏ đoạn Học vụ/Lớp cố vấn trong DEMO_SCRIPT") }
$apkShort = 'chưa kiểm'
function Summary {
    $h = Get-Health
    $prewarm = if ($h -and $h.prewarm) { "làm nóng $($h.prewarm)" } else { 'làm nóng tắt' }
    Write-Host ''
    Write-Host '==== SẴN SÀNG? ====' -ForegroundColor Green
    Write-Host ("  {0,-9}: {1}" -f 'DB', "lms_mobile_group_$Database")
    Write-Host ("  {0,-9}: {1}" -f 'Backend', $(if ($h) { "/health $($h.status), database $($h.database)" } else { 'không trả lời' }))
    Write-Host ("  {0,-9}: {1}" -f 'Portal', "$portalState, $prewarm")
    Write-Host ("  {0,-9}: {1}" -f 'Thiết bị', $deviceName)
    Write-Host ("  {0,-9}: {1}" -f 'APK', $apkShort)
    Write-Host ("  {0,-9}: {1}" -f 'Ổ C', "$(FreeC) GiB")
    if ($issues.Count -eq 0) {
        Write-Host ("  {0,-9}: {1}" -f 'Kết luận', 'SẴN SÀNG') -ForegroundColor Green
    } else {
        Write-Host ("  {0,-9}: CẦN XỬ LÝ" -f 'Kết luận') -ForegroundColor Yellow
        foreach ($i in $issues) { Write-Host "             - $i" -ForegroundColor Yellow }
    }
    Write-Host '  Tắt      : tools\Stop-Demo.ps1'
}
if ($NoEmulator) { $deviceName = 'không (-NoEmulator)'; Summary; exit 0 }

# ---------------------------------------------------------------- 5-6. emulator
if ($PhysicalDevice) {
    Step '5/8' 'Điện thoại thật qua USB'
    for ($i = 0; $i -lt 60 -and -not (Get-Serial); $i++) {
        if ($i -eq 0) { Write-Host '      Cắm cáp USB, bật "Gỡ lỗi USB" và bấm "Cho phép" trên điện thoại...' -ForegroundColor Yellow }
        Start-Sleep 2
    }
    if (-not (Get-Serial)) { Fail 'Không thấy điện thoại sau 120 s' 'Kiểm tra cáp, bật Tùy chọn nhà phát triển > Gỡ lỗi USB, chấp nhận khóa RSA; "adb devices" phải ghi "device" (không phải "unauthorized").' }
    Ok "thấy máy $(Get-Serial)"
} elseif (Get-Devices) {
    Ok 'đã có emulator đang chạy, dùng lại'
} else {
    if ((FreeC) -lt 15) { Fail "Ổ C còn $(FreeC) GiB (< 15), không bật emulator" 'Dọn ổ C rồi chạy lại; backend vẫn đang chạy.' }
    # Measured 2026-11-10: booting the emulator took ~6 GiB of C (Windows pagefile grows).
    if ((FreeC) -lt 22) { Write-Host "      CẢNH BÁO C còn $(FreeC) GiB; emulator làm pagefile trên C tăng ~6 GiB khi khởi động. Nên dọn C trước buổi bảo vệ." -ForegroundColor Yellow }
    $cmd = "`$env:ANDROID_SDK_ROOT='$sdk'; `$env:ANDROID_EMULATOR_HOME='D:\DLU-LMS\Android\EmulatorHome'; " +
        "`$env:TEMP='D:\DLU-LMS\Temp'; `$env:TMP=`$env:TEMP; & '$emulatorExe' -avd $Avd -no-snapshot-save -no-audio"
    $p = Open-Window 'DLU Demo - Emulator' $cmd
    Save-Pid 'emulatorWindow' $p.Id
    Ok "mở cửa sổ Emulator (PID $($p.Id)), C còn $(FreeC) GiB"
}
Step '6/8' 'Chờ Android khởi động xong (sys.boot_completed = 1)'
$booted = $false
for ($i = 0; $i -lt 120 -and -not $booted; $i++) {
    $script:serial = Get-Serial
    if ($script:serial -and ((Adb shell getprop sys.boot_completed 2>$null) -join '').Trim() -eq '1') { $booted = $true } else { Start-Sleep 2 }
}
if (-not $booted) { Fail 'Emulator chưa khởi động xong sau 240 s' "Đóng cửa sổ Emulator, chạy: & '$emulatorExe' -avd $Avd -no-snapshot-load (cold boot), rồi chạy lại script." }
Ok 'boot_completed'
$model = ((Adb shell getprop ro.product.model 2>$null) -join '').Trim()
$deviceName = "$($script:serial) ($model)"

# ---------------------------------------------------------------- 7-8. adb reverse + app
Step '7/8' 'adb reverse tcp:8081 tcp:8081'
Adb reverse tcp:8081 tcp:8081 | Out-Null
if ($LASTEXITCODE -ne 0) { Fail 'adb reverse lỗi' 'Chạy: adb kill-server; adb start-server; rồi chạy lại script.' }
Ok ((Adb reverse --list) -join '; ')

Step '8/8' 'Mở ứng dụng'
# REAL-DATA-1: the real target needs the build that reads dataProfile from the login response.
$realApk = 'D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk'
# 28/11 (P6): real_v4 dùng bản cài đã kiểm cho buổi bảo vệ (chép bản cuối vào đây; SHA so với máy ở dưới).
if ($Database -eq 'real_v4') { $realApk = 'D:\DLU-LMS\Artifacts\real\dlu-lms-group-defense.apk' }
if (-not $Apk -and $isRealDb) {
    if (-not (Test-Path -LiteralPath $realApk)) { Fail "Thiếu $realApk" 'Build APK mới (tools\Test-Flutter.ps1 -BuildApk) rồi chép vào đó.' }
    $Apk = $realApk
}
if (-not $Apk) {
    $Apk = if (Test-Path -LiteralPath $finalApk) { $finalApk } else {
        Get-ChildItem 'D:\DLU-LMS\Artifacts\dlu-lms-group-*.apk' -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
    }
}
$installed = (Adb shell pm list packages $package) -match $package
# Which APK this script last installed on this device (by SHA-256); a phone may still carry an older build.
$marker = Join-Path $root ".local\device-apk-$($script:serial -replace '[^\w.-]', '_').txt"
$apkHash = if ($Apk -and (Test-Path -LiteralPath $Apk)) { (Get-FileHash -LiteralPath $Apk -Algorithm SHA256).Hash } else { $null }
$stale = $PhysicalDevice -and $apkHash -and (-not (Test-Path -LiteralPath $marker) -or (Get-Content -Raw -LiteralPath $marker).Trim() -ne $apkHash)
if ($installed -and $apkHash) {
    $p0 = ((Adb shell pm path $package 2>$null) -join '') -replace '^package:', ''
    $s0 = if ($p0) { (((Adb shell sha256sum $p0.Trim() 2>$null) -join '') -split '\s+')[0] } else { '' }
    if ($s0.ToUpper() -ne $apkHash) { $stale = $true }
}
if (-not $installed -or $stale) {
    if (-not $apkHash) { Fail 'Ứng dụng chưa cài và không tìm thấy APK' 'Truyền -Apk <đường dẫn .apk>.' }
    Adb install -r -t $Apk | Out-Null
    if ($LASTEXITCODE -ne 0) { Fail 'Cài APK lỗi' 'Kiểm tra dung lượng máy hoặc gỡ app cũ: adb uninstall com.example.lms_mobile_app (khác chữ ký thì phải gỡ).' }
    Set-Content -LiteralPath $marker -Value $apkHash -Encoding ascii
    Ok "đã cài $(Split-Path $Apk -Leaf) (SHA-256 $($apkHash.Substring(0, 12))…)"
} else {
    Ok 'ứng dụng đã có trên máy'
}
$installedPath = ((Adb shell pm path $package 2>$null) -join '') -replace '^package:', ''
$installedSha = if ($installedPath) { (((Adb shell sha256sum $installedPath.Trim() 2>$null) -join '') -split '\s+')[0] } else { '' }
if ($installedSha) {
    $apkShort = $installedSha.Substring(0, 12).ToUpper()
    if (Test-Path -LiteralPath $finalApk) {
        $finalSha = (Get-FileHash -LiteralPath $finalApk -Algorithm SHA256).Hash
        if ($isRealDb) { if ($installedSha.ToUpper() -eq $apkHash) { $apkShort += ' (= bản real)' } }
        elseif ($finalSha -ne $installedSha.ToUpper()) { $issues.Add("APK trên máy ($apkShort) khác bản cuối ($($finalSha.Substring(0, 12))): cài lại bằng -Apk") }
        else { $apkShort += ' (= bản cuối)' }
    }
}
Adb shell monkey -p $package -c android.intent.category.LAUNCHER 1 2>$null | Out-Null
Ok 'đã mở ứng dụng'
Summary
