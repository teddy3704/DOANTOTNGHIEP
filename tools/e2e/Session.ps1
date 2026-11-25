# 23/11: sign-in/sign-out helpers shared by the E2E runners and manual review (dot-source after AdbUi.ps1).
# The password comes only from $env:DLU_TEST_PASSWORD (or .local\test-password.txt, git-ignored); never printed.
$script:package = 'com.example.lms_mobile_app'
if ([string]::IsNullOrEmpty($env:DLU_TEST_PASSWORD)) {
    $pwFile = Join-Path (Split-Path (Split-Path $PSScriptRoot)) '.local\test-password.txt'
    if (Test-Path -LiteralPath $pwFile) { $env:DLU_TEST_PASSWORD = (Get-Content -Raw -LiteralPath $pwFile).Trim() }
}

function Ensure-App {
    $top = ((Adb shell dumpsys activity activities) | Select-String 'mResumedActivity|topResumedActivity' | Select-Object -First 1) -join ''
    if ($top -notmatch [regex]::Escape($script:package)) {
        Adb-Ok shell monkey -p $script:package -c android.intent.category.LAUNCHER 1 | Out-Null
        Wait-Ui '^Đăng nhập$|Lớp tôi dạy|Tổng quan' 40 | Out-Null
    }
}

function Quick-SignOut {
    Ensure-App
    if (Wait-Ui '^Đăng nhập$' 3 -Clickable) { return }
    for ($k = 0; $k -lt 4 -and -not (Find-Ui '^Tài khoản$|^Cá nhân$' -Clickable); $k++) {
        if (Find-Ui '^Đăng nhập$' -Clickable) { return }
        Back; Start-Sleep 1
    }
    Tap-Node (@(Find-Ui '^Tài khoản$|^Cá nhân$' -Clickable)[0]); Start-Sleep 2
    if (-not (Find-Ui '^Đăng xuất$' -Clickable)) { Scroll-To '^Đăng xuất$' | Out-Null }
    Tap-Node (@(Find-Ui '^Đăng xuất$' -Clickable)[-1]); Start-Sleep 1
    $c = @(Find-Ui '^Đăng xuất$' -Clickable); if ($c.Count -gt 0) { Tap-Node $c[-1] }
    Wait-Ui '^Đăng nhập$' 20 -Clickable | Out-Null
}

function Quick-SignIn([string]$login, [string]$ready = 'Tổng quan|lượt ghi danh') {
    Quick-SignOut
    $ed = @(); for ($w = 0; $w -lt 20 -and $ed.Count -lt 2; $w++) { $ed = @(Get-UiNodes | Where-Object Editable); if ($ed.Count -lt 2) { Start-Sleep 1 } }
    Tap-Node $ed[0]; Start-Sleep -Milliseconds 400; Clear-Field; Send-Text $login; Hide-Keyboard; Start-Sleep -Milliseconds 500
    $ed = @(Get-UiNodes | Where-Object Editable)
    Tap-Node $ed[1]; Start-Sleep -Milliseconds 300; Clear-Field; Send-Text $env:DLU_TEST_PASSWORD; Hide-Keyboard; Start-Sleep -Milliseconds 500
    # Bàn phím có thể vẫn che nút (ESC không đóng được ở một số cấu hình): thử Back một lần.
    if (-not (Wait-Ui '^Đăng nhập$' 5 -Clickable)) { Back; Start-Sleep 1 }
    Tap-Ui '^Đăng nhập$' 15 -Clickable | Out-Null
    $n = Wait-Ui "$ready|^Bỏ qua$" 60
    if (Find-Ui '^Bỏ qua$' -Clickable) { Tap-Ui '^Bỏ qua$' 5 -Clickable | Out-Null; Wait-Ui $ready 40 | Out-Null }
}

function Shot-To([string]$dir, [string]$name) { New-Item -ItemType Directory -Force $dir | Out-Null; Save-Screen (Join-Path $dir "$name.png") }
