# 24/11 — chụp các màn tiêu biểu ở nhiều cỡ màn hình / cỡ chữ trên emulator (đặt lại cấu hình gốc ở cuối).
# 1080 px rộng: density 480 ≈ 360 dp, 420 (gốc) ≈ 411 dp, 402 ≈ 430 dp. Cỡ chữ: settings system font_scale.
param([string]$Out = 'D:\DLU-LMS\RealData\screens\24-11-sizes', [string]$Serial = 'emulator-5554')
. (Join-Path $PSScriptRoot 'AdbUi.ps1'); $script:Serial = $Serial
. (Join-Path $PSScriptRoot 'Session.ps1')
New-Item -ItemType Directory -Force $Out | Out-Null
$configs = @(@{ name = '360dp-chu1.3'; density = 480; font = '1.3' }, @{ name = '430dp-chu1.0'; density = 402; font = '1.0' })
try {
    foreach ($c in $configs) {
        Adb shell wm density $c.density | Out-Null
        Adb shell settings put system font_scale $c.font | Out-Null
        Adb-Ok shell am force-stop $script:package | Out-Null
        Adb-Ok shell monkey -p $script:package -c android.intent.category.LAUNCHER 1 | Out-Null
        Start-Sleep 8
        if (-not (Wait-Ui '^Đăng nhập$' 90 -Clickable)) { Start-Sleep 5 }
        Save-Screen (Join-Path $Out "$($c.name)-dang-nhap.png")
        Quick-SignIn '2212472' 'Tổng quan'; Start-Sleep 3
        Save-Screen (Join-Path $Out "$($c.name)-sv-tong-quan.png")
        $nav = @(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -match '^Việc cần làm$' })
        if ($nav) { Tap-Node $nav[0]; Start-Sleep 3; Save-Screen (Join-Path $Out "$($c.name)-sv-viec.png")
            $add = @(Find-Ui '^Thêm vào kế hoạch$|^Trong kế hoạch' -Clickable)
            if ($add) { Tap-Node $add[0]; Start-Sleep 2; Save-Screen (Join-Path $Out "$($c.name)-sv-them-ke-hoach.png"); Back; Start-Sleep 1 } }
        Quick-SignIn ((Get-Content (Join-Path $PSScriptRoot '..\..\.local\demo-teachers.txt'))[0]) 'lượt ghi danh'; Start-Sleep 3
        Save-Screen (Join-Path $Out "$($c.name)-gv-lop-toi-day.png")
        $cmp = @(Find-Ui '^So sánh tiến độ các lớp$' -Clickable)
        if ($cmp) { Tap-Node $cmp[0]; Wait-Ui 'lớp · dữ liệu LMS' 60 | Out-Null; Save-Screen (Join-Path $Out "$($c.name)-gv-so-sanh.png"); Back; Start-Sleep 1 }
    }
} finally {
    Adb shell wm density reset | Out-Null
    Adb shell settings put system font_scale 1.0 | Out-Null
}
Get-ChildItem $Out -Filter *.png | Select-Object Name
