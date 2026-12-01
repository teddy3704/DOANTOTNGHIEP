<#
  01/12 — Quay VIDEO DEMO ĐẦY ĐỦ trên điện thoại thật (USB), từng đoạn theo chức năng, kèm mốc thời gian từng thao tác
  để ghép chú thích (tools\e2e\Build-DemoVideo.py). Phía sinh viên: tài khoản của chủ dự án (đã đồng ý). Phía giảng
  viên: tài khoản giảng viên trong dữ liệu thật; danh sách sinh viên bật chế độ trình chiếu ("SV nn") trước khi mở.
  KHÔNG bấm Gửi nhắc / Nhắc N SV / Xuất CSV (chỉ mở hộp thoại rồi đóng). Điểm danh: buổi thử (is_test), dọn sau khi quay.
  Video có dữ liệu thật → chỉ ở D:\DLU-LMS\RealData\video-demo-01-12\ (ngoài Git). Mật khẩu: $env:DLU_TEST_PASSWORD.
#>
param(
    [string]$Out = 'D:\DLU-LMS\RealData\video-demo-01-12',
    [string]$Serial = 'R5CYA2GFBPA',
    [string]$Student = '2212472',
    [string]$Teacher = (Get-Content (Join-Path $PSScriptRoot '..\..\.local\demo-teachers.txt'))[1],
    [string[]]$Only = @()
)
$ErrorActionPreference = 'Stop'
$script:Serial = $Serial
. (Join-Path $PSScriptRoot 'AdbUi.ps1')
. (Join-Path $PSScriptRoot 'Session.ps1')
New-Item -ItemType Directory -Force $Out | Out-Null
$adbExe = 'D:\DLU-LMS\Android\Sdk\platform-tools\adb.exe'
$package = 'com.example.lms_mobile_app'
$clock = [Diagnostics.Stopwatch]::new()
$segments = [Collections.Generic.List[object]]::new()
# Quay lại vài đoạn (-Only): giữ các đoạn đã quay trước đó, thay đoạn trùng tên.
$segFile = Join-Path $Out 'segments.json'
$prev = @(if (Test-Path $segFile) { Get-Content -Raw $segFile | ConvertFrom-Json })
function Save-Segments {
    $all = @{}
    foreach ($x in $prev) { $all[$x.name] = $x }
    foreach ($x in $segments) { $all[$x.name] = $x }
    $ordered = @($all.Values | Sort-Object @{ e = { if ($_.name -like 'sv*') { 0 } else { 1 } } }, name)
    ConvertTo-Json -InputObject $ordered -Depth 5 | Set-Content -Encoding utf8 $segFile
}
$script:cur = $null

function Nav([int]$i) {
    for ($k = 0; $k -lt 6; $k++) {
        $n = @(Get-UiNodes | Where-Object { $_.Y -gt 2000 -and $_.Clickable -and $_.Label -match 'Thẻ \d+ trong \d+' } | Sort-Object X)
        if ($n.Count -gt $i) { return $n[$i] }
        Start-Sleep -Milliseconds 600
    }
    throw "không thấy thẻ $i"
}
function Top { for ($i = 0; $i -lt 6; $i++) { Swipe-Down 1400; Start-Sleep -Milliseconds 250 }; Start-Sleep 1 }
function Slow-Scroll([int]$times = 3, [int]$dist = 700, [int]$pause = 2) { for ($i = 0; $i -lt $times; $i++) { Swipe-Up $dist; Start-Sleep $pause } }
function Tap-Text([string]$pattern, [int]$wait = 10) {
    $n = Wait-Ui $pattern $wait -Clickable
    if (-not $n) { $n = Scroll-To $pattern 6 }
    if (-not $n) { throw "không thấy '$pattern'" }
    Tap-Node $n
}
function Start-Seg([string]$name, [string]$title) {
    $script:cur = [pscustomobject]@{ name = $name; title = $title; steps = [Collections.Generic.List[object]]::new(); file = "$name.mp4" }
    Start-Process -FilePath $adbExe -ArgumentList @('-s', $Serial, 'shell', 'screenrecord', '--time-limit', '180', '--bit-rate', '6000000', "/sdcard/$name.mp4") -WindowStyle Hidden | Out-Null
    Start-Sleep 2; $clock.Restart()
}
function Stop-Seg {
    Start-Sleep 1
    & $adbExe -s $Serial shell pkill -INT screenrecord | Out-Null; Start-Sleep 3
    & $adbExe -s $Serial pull "/sdcard/$($script:cur.name).mp4" (Join-Path $Out $script:cur.file) 2>$null | Out-Null
    & $adbExe -s $Serial shell rm -f "/sdcard/$($script:cur.name).mp4" | Out-Null
    $segments.Add($script:cur)
    Save-Segments
}
# Một thao tác: chú thích hiện từ lúc bắt đầu thao tác; lỗi thì ghi lại và chạy tiếp.
function Step([string]$caption, [scriptblock]$b, [int]$hold = 2) {
    $t0 = [math]::Round($clock.Elapsed.TotalSeconds, 1)
    $ok = $true
    try { & $b; Start-Sleep $hold } catch { $ok = $false; Write-Host "  LỖI [$($script:cur.name)] ${caption}: $($_.Exception.Message)" -ForegroundColor Yellow }
    $script:cur.steps.Add([pscustomobject]@{ t = $t0; caption = $caption; ok = $ok })
    Write-Host ("  {0,6}s {1} {2}" -f $t0, $(if ($ok) { 'OK ' } else { 'LỖI' }), $caption)
}
function Want([string]$n) { -not $Only -or $n -in $Only }
function Fresh {
    Adb-Ok shell am force-stop $package | Out-Null
    Adb-Ok shell monkey -p $package -c android.intent.category.LAUNCHER 1 | Out-Null
    Wait-Ui '^Đăng nhập$|Tổng quan|lượt ghi danh' 60 | Out-Null
}
function Back-To-Tab([int]$i) { for ($k = 0; $k -lt 4 -and @(Get-UiNodes | Where-Object { $_.Y -gt 2000 -and $_.Label -match 'Thẻ \d+ trong' }).Count -eq 0; $k++) { Back; Start-Sleep 1 }; Tap-Node (Nav $i); Start-Sleep 2 }
function Set-Presentation([bool]$on) {
    Tap-Ui '^Tài khoản$' 10 -Clickable | Out-Null; Start-Sleep 2
    $sw = Wait-Ui 'Chế độ trình chiếu' 10
    $isOn = (Adb-Ok shell 'uiautomator dump /sdcard/ui.xml >/dev/null; cat /sdcard/ui.xml' | Out-String) -match 'Chế độ trình chiếu[^>]*checked="true"'
    if ($sw -and ($isOn -ne $on)) { Tap-Node $sw; Start-Sleep 2 }
    Back; Start-Sleep 1
}

Adb shell settings put system font_scale 1.0 | Out-Null
try {
    # ===================================================== SINH VIÊN
    if (Want 'sv01') {
        Fresh; Quick-SignOut
        Start-Seg 'sv01-dang-nhap' 'Sinh viên · Đăng nhập'
        Step 'Màn đăng nhập: mã số sinh viên hoặc tên đăng nhập LMS' { Start-Sleep 2 }
        Step 'Nhập mã số sinh viên và mật khẩu, bấm Đăng nhập' {
            $ed = @(Get-UiNodes | Where-Object Editable)
            Tap-Node $ed[0]; Start-Sleep -Milliseconds 400; Clear-Field; Send-Text $Student; Hide-Keyboard
            $ed = @(Get-UiNodes | Where-Object Editable)
            Tap-Node $ed[1]; Start-Sleep -Milliseconds 300; Clear-Field; Send-Text $env:DLU_TEST_PASSWORD; Hide-Keyboard
            Tap-Ui '^Đăng nhập$' 10 -Clickable | Out-Null
            Wait-Ui 'Tổng quan|^Bỏ qua$' 60 | Out-Null
            if (Find-Ui '^Bỏ qua$' -Clickable) { Tap-Ui '^Bỏ qua$' 5 -Clickable | Out-Null; Wait-Ui 'Tổng quan' 30 | Out-Null }
        } 3
        Stop-Seg
    }
    if (Want 'sv02') {
        Start-Seg 'sv02-tong-quan' 'Sinh viên · Tổng quan'
        Step 'Tổng quan: học phần cần chú ý nhất và việc nên làm ngay' { Tap-Node (Nav 0); Top } 4
        Step 'Việc ưu tiên: bài quá hạn và sắp đến hạn, mở thẳng bài trên LMS' { Slow-Scroll 1 600 } 3
        Step 'Tiếp tục học: tài liệu vừa xem trên LMS' { Slow-Scroll 1 700 } 3
        Step 'Công cụ học tập và GPA tích lũy' { Slow-Scroll 1 700 } 3
        Step 'Số liệu tính đến mốc dữ liệu 12/11/2026 20:51' { Slow-Scroll 2 800 } 3
        Stop-Seg
    }
    if (Want 'sv03') {
        Start-Seg 'sv03-vi-sao' 'Sinh viên · Vì sao ở mức này'
        Step 'Chạm thẻ cảnh báo để xem lý do' { Tap-Node (Nav 0); Top; Tap-Node (@(Find-Ui 'Cảnh báo cao nhất|Mức Đỏ|Mức Vàng')[0]) } 3
        Step 'Từng dấu hiệu, giá trị thật và số điểm cộng' { Slow-Scroll 1 600 } 3
        Step 'Làm gì để lên mức tốt hơn: việc cụ thể, tính lại bằng chính quy tắc' { Scroll-To 'Làm gì để lên mức|lên mức' 6 | Out-Null } 4
        Step 'Quay lại Tổng quan' { Back } 1
        Stop-Seg
    }
    if (Want 'sv04') {
        Start-Seg 'sv04-hoc-phan' 'Sinh viên · Học phần'
        Step 'Học phần theo học kỳ, mức cảnh báo và tiến độ từng học phần' { Tap-Node (Nav 1); Top } 3
        Step 'Lọc: Còn việc' { Tap-Ui '^Còn việc$' 10 -Clickable | Out-Null } 2
        Step 'Lọc: Có bài quá hạn' { Tap-Ui '^Có bài quá hạn$' 10 -Clickable | Out-Null } 2
        Step 'Bỏ lọc, mở chi tiết một học phần' { Tap-Ui '^Tất cả$' 10 -Clickable | Out-Null; Start-Sleep 1; Tap-Node (@(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -match 'Phát triển ứng dụng Desktop' -and $_.Y -gt 400 } | Sort-Object Y)[0]) } 4
        Step 'Chi tiết học phần: điểm, việc cần làm, điểm danh' { Slow-Scroll 1 700 } 3
        Step 'Điểm danh của bạn: tỷ lệ có mặt và từng buổi (dữ liệu từ Portal đào tạo)' {
            $n = Scroll-To '^Chuyên cần|^Điểm danh' 8
            if ($n -and $n.Clickable) { Tap-Node $n; Start-Sleep 3; Slow-Scroll 1 500; Back }
        } 4
        Step 'Hoạt động trên LMS: lần vào gần nhất, số ngày hoạt động' { Scroll-To 'Hoạt động trên LMS|Lần cuối bạn vào|ngày hoạt động' 8 | Out-Null } 3
        Step 'So sánh với lớp: chạm một cột để xem số sinh viên' {
            $c = Scroll-To 'So sánh|bạn ở khoảng|Tiến độ' 8
            $bars = Find-Ui 'Biểu đồ phân bố lớp'
            if ($bars) { Tap-Xy ($bars[0].X) ($bars[0].Y + 20) }
        } 4
        Step 'Quay lại danh sách học phần' { Back } 1
        Stop-Seg
    }
    if (Want 'sv05') {
        Start-Seg 'sv05-viec-can-lam' 'Sinh viên · Việc cần làm'
        Step 'Việc cần làm: quá hạn, sắp hạn, đã xong' { Tap-Node (Nav 2); Start-Sleep 2; Wait-Ui '^Chưa làm$' 30 -Clickable | Out-Null } 3
        Step 'Lọc: Quá hạn' { Tap-Ui '^Quá hạn$' 30 -Clickable | Out-Null } 3
        Step 'Mỗi việc: mở LMS để nộp bài, thêm vào kế hoạch' { Slow-Scroll 1 600 } 3
        Step 'Thêm một việc vào kế hoạch: chọn ngày và thời lượng' { Tap-Node (@(Find-Ui '^Thêm vào kế hoạch$' -Clickable | Sort-Object Y)[0]); Start-Sleep 2 } 4
        Step 'Đóng (không lưu)' { Back; Start-Sleep 1; if (Find-Ui '^Ngày học$') { Back } } 1
        Step 'Lọc: Đã xong' { $n = Scroll-To '^Đã xong$' 0; if (-not $n) { Swipe-Down 900; Start-Sleep 1; Swipe-Down 900; Start-Sleep 2 }; Tap-Ui '^Đã xong$' 30 -Clickable | Out-Null } 3
        Step 'Tất cả việc' { Tap-Ui '^Tất cả$' 30 -Clickable | Out-Null } 2
        Stop-Seg
    }
    if (Want 'sv06') {
        Start-Seg 'sv06-diem-can-dat' 'Sinh viên · Điểm cần đạt'
        Step 'Điểm cần đạt: điểm hiện tại và khoảng có thể đạt' { Tap-Node (Nav 3); Top } 3
        Step 'Chọn mục tiêu 70%' { Tap-Ui '^70%$' 10 -Clickable | Out-Null } 3
        Step 'Chọn mục tiêu 80%' { Tap-Ui '^80%$' 10 -Clickable | Out-Null } 3
        Step 'Điểm cần ở từng bài còn lại theo trọng số Moodle' { Slow-Scroll 1 700 } 3
        Step 'Thử điểm cho các bài còn lại bằng thanh kéo' {
            $s = @(Get-UiNodes | Where-Object { $_.Label -match 'giả sử được' } | Sort-Object Y)[0]
            Slow-Scroll 1 500
            Adb-Ok shell input swipe 540 900 900 900 600 | Out-Null
        } 3
        Step 'Mục tiêu: Qua môn' { Top; Tap-Ui '^Qua môn$' 10 -Clickable | Out-Null } 2
        Stop-Seg
    }
    if (Want 'sv07') {
        Start-Seg 'sv07-hoc-vu' 'Sinh viên · Học vụ và GPA dự kiến'
        Step 'Học vụ: học phần học kỳ này, số tín chỉ' { Tap-Node (Nav 4); Top } 3
        Step 'GPA dự kiến và mục tiêu xếp loại' { Scroll-To 'GPA dự kiến' 6 | Out-Null; Slow-Scroll 1 500 } 4
        Step 'Nếu tôi được…: chọn điểm chữ dự kiến cho từng học phần' {
            Scroll-To 'Nếu tôi được' 8 | Out-Null; Start-Sleep 1
            $a = @(Find-Ui '^A$' -Clickable | Sort-Object Y)[0]; if ($a) { Tap-Node $a }
        } 4
        Step 'GPA dự kiến thay đổi ngay theo lựa chọn' { Swipe-Down 900 } 3
        Step 'Bỏ lựa chọn' { Scroll-To 'Nếu tôi được' 8 | Out-Null; $a = @(Find-Ui '^A$' -Clickable | Sort-Object Y)[0]; if ($a) { Tap-Node $a } } 2
        Stop-Seg
    }
    if (Want 'sv08') {
        Start-Seg 'sv08-bang-diem' 'Sinh viên · Bảng điểm và Rèn luyện'
        Step 'Bảng điểm: GPA tích lũy, hệ 10, tín chỉ tích lũy' { Tap-Node (Nav 4); Top; Tap-Ui '^Bảng điểm$' 10 -Clickable | Out-Null } 3
        Step 'Chạm biểu đồ: GPA học kỳ và GPA tích lũy của học kỳ đó' { Tap-Xy 700 560; Start-Sleep 2; Tap-Xy 950 560 } 4
        Step 'Điểm từng học phần theo học kỳ' { Slow-Scroll 1 800; $e = @(Find-Ui 'TB học kỳ' -Clickable)[0]; if ($e) { Tap-Node $e } } 4
        Step 'Quay lại Học vụ, mở Rèn luyện' { Back; Start-Sleep 2; Tap-Ui '^Rèn luyện$' 10 -Clickable | Out-Null } 3
        Step 'Chạm một cột: điểm rèn luyện và xếp loại của học kỳ' { Tap-Xy 900 640 } 4
        Step 'Điểm rèn luyện từng học kỳ' { Slow-Scroll 1 700 } 2
        Step 'Quay lại' { Back } 1
        Stop-Seg
    }
    if (Want 'sv09') {
        Start-Seg 'sv09-cong-cu' 'Sinh viên · Công cụ học tập'
        Step 'Công cụ học tập: lịch, kế hoạch, học tập trung, thẻ ôn tập, mục tiêu, nhắc nhở' { Tap-Node (Nav 0); Top; Tap-Text '^Tất cả$' } 4
        Step 'Lịch hạn nộp và kế hoạch theo ngày' { Tap-Text 'Lịch hạn nộp' } 4
        Step 'Quay lại; mở Kế hoạch tuần' { Back; Start-Sleep 1; Tap-Text '^Kế hoạch tuần' } 4
        Step 'Kế hoạch tuần: chia việc học theo ngày, đánh dấu đã học' { Slow-Scroll 1 600 } 3
        Step 'Quay lại; mở Học tập trung' { Back; Start-Sleep 1; Tap-Text 'Học tập trung' } 4
        Step 'Phút học 7 ngày: chạm một cột để xem số phút của ngày đó' { Scroll-To 'Phút học 7 ngày' 6 | Out-Null; $c = @(Find-Ui 'Phút học 7 ngày')[0]; if ($c) { Tap-Xy 540 ($c.Y + 300) } } 4
        Step 'Quay lại; mở Thẻ ôn tập' { Back; Start-Sleep 1; Tap-Text 'Thẻ ôn tập' } 3
        Step 'Quay lại; mở Mục tiêu học tập' { Back; Start-Sleep 1; Tap-Text 'Mục tiêu' } 3
        Step 'Quay lại; mở Nhắc nhở' { Back; Start-Sleep 1; Tap-Text '^Nhắc nhở' } 3
        Step 'Quay lại' { Back; Start-Sleep 1; Back } 1
        Stop-Seg
    }
    if (Want 'sv10') {
        Start-Seg 'sv10-ca-nhan' 'Sinh viên · Thông báo, Cá nhân, giao diện tối'
        Step 'Thông báo trong ứng dụng' { Tap-Node (Nav 0); Top; Tap-Ui '^Thông báo$' 10 -Clickable | Out-Null } 3
        Step 'Quay lại; mở Cá nhân' { Back; Start-Sleep 1; Tap-Ui '^Cá nhân$' 10 -Clickable | Out-Null } 3
        Step 'Giao diện tối' { Tap-Text '^Tối$' } 3
        Step 'Trở lại giao diện sáng' { Tap-Text '^Sáng$' } 2
        Step 'Đăng xuất' { Scroll-To '^Đăng xuất$' 6 | Out-Null; Tap-Node (@(Find-Ui '^Đăng xuất$' -Clickable)[-1]); Start-Sleep 1; $c = @(Find-Ui '^Đăng xuất$' -Clickable); if ($c.Count) { Tap-Node $c[-1] } } 2
        Stop-Seg
    }

    # ===================================================== GIẢNG VIÊN
    if (Want 'gv01') {
        Fresh; Quick-SignOut
        Start-Seg 'gv01-dang-nhap' 'Giảng viên · Đăng nhập và Lớp tôi dạy'
        Step 'Giảng viên đăng nhập bằng tên đăng nhập LMS' {
            $ed = @(Get-UiNodes | Where-Object Editable)
            Tap-Node $ed[0]; Start-Sleep -Milliseconds 400; Clear-Field; Send-Text $Teacher; Hide-Keyboard
            $ed = @(Get-UiNodes | Where-Object Editable)
            Tap-Node $ed[1]; Start-Sleep -Milliseconds 300; Clear-Field; Send-Text $env:DLU_TEST_PASSWORD; Hide-Keyboard
            Tap-Ui '^Đăng nhập$' 10 -Clickable | Out-Null
            Wait-Ui 'lượt ghi danh|^Bỏ qua$' 60 | Out-Null
            if (Find-Ui '^Bỏ qua$' -Clickable) { Tap-Ui '^Bỏ qua$' 5 -Clickable | Out-Null; Wait-Ui 'lượt ghi danh' 30 | Out-Null }
        } 3
        Step 'Lớp tôi dạy: các lớp được phân công trong CSDL LMS, theo học kỳ' { Start-Sleep 1 } 3
        Step 'Chạm số tổng để xem cách đếm' { Tap-Text 'lượt ghi danh'; Start-Sleep 2 } 3
        Step 'Đóng' { Back } 1
        Step 'Nhóm theo môn' { Tap-Ui '^Môn$' 10 -Clickable | Out-Null } 3
        Step 'Nhóm theo học kỳ' { Tap-Ui '^Học kỳ$' 10 -Clickable | Out-Null } 2
        Stop-Seg
    }
    if (Want 'gv02') {
        # Máy chủ chạy -ForceAnonymize khi quay: mọi danh sách là "SV nn" bất kể công tắc.
        Start-Seg 'gv02-chi-tiet-lop' 'Giảng viên · Chi tiết lớp và hồ sơ sinh viên'
        Step 'Mở một lớp: sĩ số, đồng giảng, các chức năng của lớp' { Top; Tap-Node (@(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -match '\d+ SV' -and $_.Y -gt 500 } | Sort-Object Y)[0]) } 4
        Step 'Danh sách sinh viên của lớp (chế độ trình chiếu: SV 01, SV 02…)' { Tap-Text '^Sinh viên \d+ sinh viên'; Wait-Ui '^SV \d+' 30 | Out-Null } 4
        Step 'Hồ sơ học tập của một sinh viên' { Tap-Node (@(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -match '^SV \d+' } | Sort-Object Y)[0]) } 4
        Step 'Hoạt động trên LMS: lần vào gần nhất, số ngày hoạt động, theo tuần' { Scroll-To 'Hoạt động theo tuần|Hoạt động trên LMS' 10 | Out-Null } 3
        Step 'Chạm một cột tuần: sinh viên vào học ngày nào, mấy giờ' {
            Scroll-To 'Chạm vào một cột' 6 | Out-Null
            $w = @(Get-UiNodes | Where-Object { $_.Label -match '^Tuần \d+/\d+: \d+ hoạt động' } | Sort-Object X)
            if ($w.Count) { Tap-Node $w[[math]::Max(0, $w.Count - 2)] } else { throw 'không thấy cột tuần' }
        } 5
        Step 'Đóng bảng chi tiết' { Back } 1
        Step 'Quay lại lớp' { Back; Start-Sleep 1; Back } 1
        Stop-Seg
    }
    if (Want 'gv03') {
        Start-Seg 'gv03-can-ho-tro' 'Giảng viên · Sinh viên cần hỗ trợ'
        Step 'Cần hỗ trợ: sinh viên mức Đỏ, Vàng kèm lý do' { Back-To-Tab 1 } 4
        Step 'Lọc mức Đỏ' { Wait-Ui '^Học phần' 60 | Out-Null; Tap-Ui '^Đỏ$' 30 -Clickable | Out-Null } 3
        Step 'Lọc mức Vàng' { Tap-Ui '^Vàng$' 10 -Clickable | Out-Null } 3
        Step 'Mở một sinh viên: lý do, ghi chú, nhắc riêng' { Tap-Ui '^Tất cả$' 10 -Clickable | Out-Null; Start-Sleep 1; Tap-Node (@(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -match 'bài quá hạn|Chưa từng nộp' -and $_.Y -gt 600 } | Sort-Object Y)[0]) } 4
        Step 'Nhắc riêng: chọn mẫu tin nhắn (không gửi trong demo)' { $r = Scroll-To 'Nhắc riêng|Gửi nhắc' 6; if ($r) { Tap-Node $r; Start-Sleep 2; Back } } 3
        Step 'Quay lại' { Back } 1
        Stop-Seg
    }
    if (Want 'gv04') {
        Start-Seg 'gv04-du-bao' 'Giảng viên · Dự báo qua môn'
        Step 'Dự báo qua môn theo điểm thật đã chấm và trọng số từng bài' { Back-To-Tab 2; Top } 4
        Step 'Chạm một nhóm để xem danh sách' { Tap-Node (@(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -match '\(\d+\)$' } | Sort-Object X)[0]) } 4
        Step 'Điểm cần ở các bài còn lại của từng sinh viên' { Slow-Scroll 1 700 } 3
        Step 'Định nghĩa các nhóm' { Top; Tap-Text 'Định nghĩa các nhóm' } 4
        Stop-Seg
    }
    if (Want 'gv05') {
        Start-Seg 'gv05-phan-tich' 'Giảng viên · Phân tích lớp'
        Step 'Phân tích lớp: mức độ cần hỗ trợ, tiến độ và điểm' { Back-To-Tab 3; Top } 4
        Step 'Bài tập, hoạt động ít sinh viên hoàn thành, so với tuần trước' { Slow-Scroll 2 800 } 3
        Step 'Biểu đồ chi tiết của học phần' { Tap-Text 'Xem biểu đồ chi tiết' } 4
        Step 'Lịch sử vào học theo tuần (danh sách ẩn, bấm để xem)' { Scroll-To 'Xem lịch sử vào học của' 10 | Out-Null } 3
        Step 'Mở danh sách lịch sử vào học' { Tap-Text 'Xem lịch sử vào học của' } 4
        Step 'Dự báo qua môn trong phân tích: chạm nhóm để xem' { Scroll-To 'Xem cả \d+ sinh viên' 14 | Out-Null } 3
        Step 'Quay lại' { Back } 1
        Stop-Seg
    }
    if (Want 'gv06') {
        Start-Seg 'gv06-so-sanh' 'Giảng viên · So sánh tiến độ các lớp'
        Step 'So sánh tiến độ các lớp: cùng mẫu số, chỉ xếp hạng khi cùng môn' { Back-To-Tab 0; Tap-Ui 'So sánh tiến độ các lớp' 10 -Clickable | Out-Null } 4
        Step 'Các lớp đủ dữ liệu và lớp ít dữ liệu' { Slow-Scroll 2 700 } 3
        Step 'Quay lại' { Back } 1
        Stop-Seg
    }
    if (Want 'gv07') {
        Start-Seg 'gv07-diem-danh' 'Giảng viên · Điểm danh (dữ liệu từ Portal đào tạo)'
        Step 'Mở lớp, chọn Điểm danh' { Back-To-Tab 0; Top; Tap-Node (@(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -match '\d+ SV' -and $_.Y -gt 500 } | Sort-Object Y)[0]); Start-Sleep 3; Tap-Text '^Điểm danh' } 4
        Step 'Chuyên cần của lớp: số buổi, tỷ lệ có mặt (ứng dụng chỉ xem)' { Wait-Ui '^Chuyên cần$' 20 | Out-Null } 4
        Step 'Vắng nhiều: vắng từ 3 buổi hoặc có mặt dưới 80%' { Tap-Ui '^Vắng nhiều \(' 10 -Clickable | Out-Null; Slow-Scroll 1 500 } 4
        Step 'Đi học đều: có mặt từ 90%, vắng không quá 1 buổi' { Top; Tap-Ui '^Đi học đều \(' 10 -Clickable | Out-Null } 4
        Step 'Danh sách các buổi học' { Scroll-To '^Các buổi học' 12 | Out-Null; Slow-Scroll 1 500 } 3
        Step 'Mở một buổi: trạng thái từng sinh viên' { $b = Scroll-To 'Buổi \d+ Có mặt' 30; if (-not $b) { throw 'không thấy buổi' }; Tap-Node $b; Wait-Ui '^Tất cả$' 20 | Out-Null } 4
        Step 'Lọc sinh viên vắng của buổi' { Tap-Ui '^Vắng$' 20 -Clickable | Out-Null } 4
        Step 'Quay lại' { Back; Start-Sleep 1; Back; Start-Sleep 1; Back } 1
        Stop-Seg
    }
    if (Want 'gv08') {
        Start-Seg 'gv08-trinh-chieu' 'Giảng viên · Chế độ trình chiếu'
        Step 'Tài khoản: bật/tắt Chế độ trình chiếu' { Back-To-Tab 1; Tap-Ui '^Tài khoản$' 10 -Clickable | Out-Null } 3
        Step 'Tắt: hiện mã số sinh viên thật cho giảng viên; bật: thay bằng SV 01, SV 02… khi chiếu màn hình' { Start-Sleep 3 } 4
        Step 'Video giữ chế độ trình chiếu để không lộ mã số sinh viên' { Back } 3
        Stop-Seg
    }
} finally {
    & $adbExe -s $Serial shell pkill -INT screenrecord 2>$null | Out-Null
    Save-Segments
}
$segments | ForEach-Object { "{0,-24} {1,3} bước, lỗi {2}" -f $_.name, $_.steps.Count, @($_.steps | Where-Object { -not $_.ok }).Count }
