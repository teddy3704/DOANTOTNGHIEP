<#
  27/11 — Ảnh cho báo cáo đồ án (390 dp, chữ 1,0, sáng). Phía giảng viên: BẬT chế độ trình chiếu ("SV nn").
  Mỗi ảnh kèm tệp văn bản hiển thị (cây giao diện) trong _text\ để kiểm quyền riêng tư (tools\privacy\scan_names.py + quét
  MSSV). Ảnh và văn bản chứa dữ liệu thật → chỉ dưới D:\DLU-LMS\RealData\ (ngoài Git). Trả cấu hình emulator ở cuối.
#>
param([string]$Out = 'D:\DLU-LMS\RealData\screens\bao-cao-27-11', [string]$Serial = 'emulator-5554',
      [string]$Student = '2212472', [string]$Teacher = (Get-Content (Join-Path $PSScriptRoot '..\..\.local\demo-teachers.txt'))[0],
      [ValidateSet('all', 'student', 'teacher')][string]$Part = 'all',
      # Chỉ chụp các phần này (chụp bù); trống = tất cả.
      [string[]]$OnlyParts = @())
$ErrorActionPreference = 'Stop'
$script:Serial = $Serial
. (Join-Path $PSScriptRoot 'AdbUi.ps1')
. (Join-Path $PSScriptRoot 'Session.ps1')
$txt = Join-Path $Out '_text'
New-Item -ItemType Directory -Force $Out, $txt | Out-Null
$log = [Collections.Generic.List[object]]::new()
function Snap([string]$name) {
    Start-Sleep 2
    Save-Screen (Join-Path $Out "$name.png")
    (Get-UiNodes | ForEach-Object { $_.Label }) -join "`n" | Set-Content (Join-Path $txt "$name.txt") -Encoding utf8
    $log.Add([pscustomobject]@{ screen = $name; ok = $true })
}
function Part([string]$what, [scriptblock]$b) { if ($OnlyParts -and $what -notin $OnlyParts) { return }; try { & $b } catch { $log.Add([pscustomobject]@{ screen = "BỎ QUA $what"; ok = $_.Exception.Message }) } }
function Nav([int]$i) { @(Get-UiNodes | Where-Object { $_.Y -gt 1900 -and $_.Clickable -and $_.Label -match "Thẻ $($i + 1) trong \d+" })[0] }
function Fresh([string]$login, [string]$ready) {
    Adb-Ok shell am force-stop $script:package | Out-Null
    Adb-Ok shell monkey -p $script:package -c android.intent.category.LAUNCHER 1 | Out-Null
    Wait-Ui '^Đăng nhập$' 60 -Clickable | Out-Null
}
$api = 'http://127.0.0.1:8081/api/v1'
function LoginApi($l) { Invoke-RestMethod "$api/auth/login" -Method Post -ContentType 'application/json' -Body (@{ login = $l; password = $env:DLU_TEST_PASSWORD } | ConvertTo-Json) }
function GetApi($p, $s) { Invoke-RestMethod "$api$p" -Headers @{ Authorization = "Bearer $($s.token)" } }
try {
    Adb shell wm density 443 | Out-Null
    Adb shell settings put system font_scale 1.0 | Out-Null
    Adb shell cmd uimode night no | Out-Null
    Fresh
    if (-not $OnlyParts) { Snap 'dang-nhap' }
    # ---------------- sinh viên
    if ($Part -ne 'teacher') {
    Quick-SignIn $Student 'Tổng quan'
    Part 'sv-tong-quan' { Tap-Node (Nav 0); Snap 'sv-tong-quan' }
    Part 'sv-vi-sao' { $c = Wait-Ui 'overview-top-cause|: ' 5; $n = @(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -match 'Vì sao|lý do|quá hạn' })[0]
        Tap-Node (@(Find-Ui 'để lên mức')[0]); Start-Sleep 2
        if (-not (Find-Ui 'Vì sao ở mức này|Chỉ số cần chú ý')) { Back; Start-Sleep 1; Tap-Node (@(Get-UiNodes | Where-Object { $_.Clickable -and $_.Y -gt 300 -and $_.Y -lt 900 })[0]); Start-Sleep 2 }
        Scroll-To 'Vì sao ở mức này|Làm gì để lên mức' 6 | Out-Null; Snap 'sv-vi-sao-o-muc-nay'; Back; Start-Sleep 1 }
    Part 'sv-hoc-phan' { Tap-Node (Nav 1); Snap 'sv-hoc-phan' }
    Part 'sv-chi-tiet' {
        $s = LoginApi $Student
        $c = $null
        foreach ($x in @((GetApi "/dev/students/$($s.userId)/courses" $s) | ForEach-Object { $_ })) {
            if ((GetApi "/dev/students/$($s.userId)/courses/$($x.courseid)/lms-activity" $s).hasData) { $c = $x; break }
        }
        $ascii = (($c.course_name -split '\s+' | Select-Object -First 2) -join ' ').Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '' -replace 'đ', 'd' -replace 'Đ', 'D'
        $e = @(Get-UiNodes | Where-Object Editable)[0]; Tap-Xy $e.X ([int]($e.Y - $e.H / 2 + 60)); Clear-Field; Send-Text $ascii; Hide-Keyboard; Start-Sleep 2
        Tap-Node (@(Find-Ui ("^" + [regex]::Escape(($c.course_name -split '\s+')[0])) -Clickable | Where-Object { -not $_.Editable })[0]); Start-Sleep 3
        Wait-Ui 'Lần cuối bạn vào học phần này' 15 | Out-Null
        Snap 'sv-chi-tiet-hoc-phan'; Back; Start-Sleep 1 }
    Part 'sv-du-bao' { Tap-Node (Nav 3); Start-Sleep 3; Snap 'sv-du-bao-diem' }
    Part 'sv-hoc-vu' { Tap-Node (Nav 4); Snap 'sv-hoc-vu' }
    Part 'sv-thong-bao' { Tap-Node (Nav 0); Start-Sleep 1; Tap-Ui '^Thông báo' 10 -Clickable | Out-Null; Start-Sleep 2; Snap 'sv-thong-bao'; Back; Start-Sleep 1 }
    Part 'sv-ke-hoach' {
        Tap-Node (@(Find-Ui '^Cá nhân$' -Clickable)[0]); Start-Sleep 1
        Tap-Ui '^Công cụ học tập' 10 -Clickable | Out-Null; Start-Sleep 1
        Scroll-To '^Kế hoạch tuần' 6 | Out-Null; Tap-Node (@(Find-Ui '^Kế hoạch tuần' -Clickable)[0])
        Wait-Ui 'Đã học \d+/\d+ phút' 20 | Out-Null; Snap 'sv-ke-hoach-tuan'
        Tap-Ui '^Thêm việc học$' 10 -Clickable | Out-Null; Start-Sleep 2; Snap 'sv-them-ke-hoach'
        Back; Start-Sleep 1; Back; Start-Sleep 1; Back; Start-Sleep 1; Back; Start-Sleep 1 }
    }
    # ---------------- giảng viên (chế độ trình chiếu)
    if ($Part -ne 'student') {
    Fresh
    Quick-SignIn $Teacher 'lượt ghi danh'
    Tap-Ui '^Tài khoản$' 10 -Clickable | Out-Null; Start-Sleep 2
    $sw = @(Get-UiNodes | Where-Object { $_.Label -match 'Chế độ trình chiếu' })[0]
    if ($sw -and -not ($sw.Checked -or $sw.Selected)) { Tap-Node $sw; Start-Sleep 1 }
    if (-not $sw) { throw 'không thấy công tắc chế độ trình chiếu' }
    Back; Start-Sleep 1
    Part 'gv-lop' { Snap 'gv-lop-toi-day' }
    Part 'gv-chi-tiet-lop' {
        $g = LoginApi $Teacher
        $items = @(); $off = 0
        do { $p = GetApi "/dev/teachers/$($g.userId)/classes?groupBy=term&offset=$off&limit=100" $g; $items += @($p.items); $off += 100 } while ($off -lt $p.total)
        $cls = $null
        foreach ($c in @($items | Where-Object { $_.inProgress -and $_.dataScope -eq 'DAY_DU' })) { if ((GetApi "/dev/teachers/$($g.userId)/classes/$($c.courseId)/lms-activity" $g).hasGroups) { $cls = $c; break } }
        $e = @(Get-UiNodes | Where-Object Editable)[0]; Tap-Node $e; Send-Text "$($cls.courseId)"; Hide-Keyboard
        Tap-Node (Wait-Ui ("^" + [regex]::Escape(($cls.courseName -split '\s+')[0])) 20 -Clickable); Wait-Ui 'sinh viên không vào học phần' 30 | Out-Null
        Snap 'gv-chi-tiet-lop'
        Tap-Ui '^Sinh viên$|^Sinh viên ' 10 -Clickable | Out-Null; Wait-Ui 'Đang hiện \d+/\d+' 30 | Out-Null
        Tap-Ui '^Nhóm$' 10 -Clickable | Out-Null; Start-Sleep 3; Snap 'gv-danh-sach-theo-nhom'
        $row = @(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -match '^SV \d+' } | Sort-Object Y)[0]
        if ($row) { Tap-Node $row; Wait-Ui '^Hoạt động trên LMS' 15 | Out-Null; Snap 'gv-ho-so-sinh-vien'; Back; Start-Sleep 1 }
        Back; Start-Sleep 1
        Tap-Ui '^Điểm danh' 10 -Clickable | Out-Null; Wait-Ui 'Trên LMS' 30 | Out-Null; Snap 'gv-diem-danh'; Back; Start-Sleep 1
        Back; Start-Sleep 1 }
    Part 'gv-so-sanh' { Tap-Ui '^So sánh tiến độ các lớp$' 10 -Clickable | Out-Null; Wait-Ui 'lớp · dữ liệu LMS' 60 | Out-Null; Snap 'gv-so-sanh-lop'; Back; Start-Sleep 1 }
    Part 'gv-can-ho-tro' { Tap-Node (Nav 1); Wait-Ui 'sinh viên cần hỗ trợ|Không có sinh viên cần hỗ trợ' 90 | Out-Null; Snap 'gv-can-ho-tro' }
    }
} finally {
    Adb shell wm density reset | Out-Null
    Adb shell settings put system font_scale 1.0 | Out-Null
    $log | Export-Csv (Join-Path $Out 'shots.csv') -Encoding utf8
}
$log | Format-Table -AutoSize | Out-String -Width 200
