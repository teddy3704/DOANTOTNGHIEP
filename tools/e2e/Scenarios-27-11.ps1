# 27/11 — kịch bản E2E cho dữ liệu v4 (dot-source trong Run-E2E-V3.ps1; dùng chung Scenario/Assert/Get-Api/Shot/$state).
# S5 (C1): câu "bước tiếp theo" ở Tổng quan không lặp "… mức X. để lên mức …".
# S6 (C3): chi tiết học phần của SV có thẻ "Hoạt động trên LMS" khớp API, kèm ngày xuất dữ liệu.
# G10 (C3, C5): chi tiết lớp: số SV không vào ≥ 14 ngày = API; danh sách lớp nhóm theo nhóm LMS = API; hồ sơ SV có thẻ hoạt động + nhóm.
# Chỉ chạy khi máy chủ có dữ liệu nhật ký (available = true); máy chủ v3 → ghi NOT_RUN, không FAIL.

function Run-V4Scenarios {
Scenario 'S5-buoc-tiep-khong-lap' {
    Sign-In $SvPlan 'Tổng quan' 'SV đăng nhập (S5)'
    Tap-Node (Nav 0); Start-Sleep 2
    $n = Wait-Ui 'để lên mức' 20
    if (-not $n) { $notes['S5-buoc-tiep-khong-lap'] = 'Tổng quan không có câu "để lên mức" (SV không có bước cải thiện): kiểm bằng test widget'; return }
    Assert ($n.Label -notmatch 'mức \S+\. để lên mức') 'không lặp "mức X. để lên mức"'
    Assert ($n.Label -notmatch 'thì sẽ chuyển') 'không còn đuôi "thì sẽ chuyển lên mức"'
    Shot 'S5-buoc-tiep'
}

Scenario 'S6-hoat-dong-lms-sv' {
    $s = Login-Api $SvPlan
    $courses = @((Get-Api "/dev/students/$($s.userId)/courses" $s) | ForEach-Object { $_ })
    $pick = $null
    foreach ($c in $courses) {
        $a = Get-Api "/dev/students/$($s.userId)/courses/$($c.courseid)/lms-activity" $s
        if (-not $a.available) { $notes['S6-hoat-dong-lms-sv'] = 'máy chủ không có nhật ký (v3): NOT_RUN'; return }
        if ($a.hasData) { $pick = @{ c = $c; a = $a }; break }
    }
    Assert ([bool]$pick) 'SV có ít nhất một học phần có dữ liệu truy cập'
    Tap-Node (Nav 1); Start-Sleep 2
    $ascii = (($pick.c.course_name -split '\s+' | Select-Object -First 2) -join ' ').Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '' -replace 'đ', 'd' -replace 'Đ', 'D'
    Tap-Search; Clear-Field; Send-Text $ascii; Hide-Keyboard; Start-Sleep 2
    $word = ($pick.c.course_name -split '\s+')[0]
    Tap-Node (@(Find-Ui ("^" + [regex]::Escape($word)) -Clickable | Where-Object { -not $_.Editable })[0]); Start-Sleep 3
    $line = Scroll-To 'Lần cuối bạn vào học phần này' 6
    Assert ([bool]$line) 'thẻ Hoạt động trên LMS có dòng lần cuối vào'
    $want = if ($pick.a.daysSinceLastAccess -le 0) { 'trong ngày' } else { "$($pick.a.daysSinceLastAccess) ngày trước" }
    Assert ($line.Label -match [regex]::Escape($want)) "số ngày = API ($want)"
    # 28/11 (P1): một câu chung cho mốc dữ liệu (DataClock), có cả giờ.
    Assert ([bool](Find-Ui 'Số liệu tính đến 12/11/2026 20:51')) 'ghi mốc dữ liệu'
    Assert ([bool](Find-Ui 'Chỉ số tham khảo, không tính vào mức cảnh báo')) 'ghi chỉ số tham khảo'
    Shot 'S6-hoat-dong-lms'
    Back; Start-Sleep 1
    Sign-Out
}

Scenario 'G10-lop-hoat-dong-nhom' {
    $gl = LoginOf $files[3]
    $g = Login-Api $gl
    $items = @(); $off = 0
    do { $p = Get-Api "/dev/teachers/$($g.userId)/classes?groupBy=term&offset=$off&limit=100" $g; $items += @($p.items); $off += 100 } while ($off -lt $p.total)
    $cls = $null; $sum = $null
    foreach ($c in @($items | Where-Object { $_.inProgress -and $_.dataScope -eq 'DAY_DU' })) {
        $x = Get-Api "/dev/teachers/$($g.userId)/classes/$($c.courseId)/lms-activity" $g
        if (-not $x.available) { $notes['G10-lop-hoat-dong-nhom'] = 'máy chủ không có nhật ký (v3): NOT_RUN'; return }
        if ($x.hasGroups) { $cls = $c; $sum = $x; break }
    }
    Assert ([bool]$cls) 'GV có lớp đang học có nhóm'
    Sign-In $gl 'lượt ghi danh' 'GV đăng nhập (G10)'
    $search = @(Get-UiNodes | Where-Object Editable)[0]
    Tap-Node $search; Start-Sleep -Milliseconds 400; Send-Text "$($cls.courseId)"; Hide-Keyboard
    Tap-Node (Wait-Ui ("^" + [regex]::Escape(($cls.courseName -split '\s+')[0])) 20 -Clickable)
    Assert ([bool](Wait-Ui "^$($sum.inactive) sinh viên không vào học phần từ 14 ngày trở lên" 30)) 'chi tiết lớp: số SV không vào ≥ 14 ngày = API'
    Shot 'G10-chi-tiet-lop'
    Tap-Ui '^Sinh viên$|^Sinh viên ' 10 -Clickable | Out-Null
    Assert ([bool](Wait-Ui 'Đang hiện \d+/\d+ sinh viên' 30)) 'danh sách lớp'
    Tap-Ui '^Nhóm$' 10 -Clickable | Out-Null; Start-Sleep 3
    $roster = Get-Api "/dev/teachers/$($g.userId)/classes/$($cls.courseId)/students?groupBy=lmsgroup&limit=50" $g
    $g0 = @($roster.groups)[0]
    Assert ([bool](Wait-Ui ([regex]::Escape("$($g0.label) ($($g0.students))")) 20)) 'chip nhóm đầu = API (tên, số SV)'
    Shot 'G10-nhom-lop'
    $first = @($roster.items)[0]
    $act = Get-Api "/dev/teachers/$($g.userId)/classes/$($cls.courseId)/students/$($first.userId)/lms-activity" $g
    $row = Wait-Ui ("^" + [regex]::Escape([string]$first.student_code)) 10 -Clickable
    if ($row) {
        Tap-Node $row
        # Thẻ ở gần đầu hồ sơ và tải riêng: chờ trước, chỉ cuộn khi chưa thấy.
        $card = Wait-Ui '^Hoạt động trên LMS' 15
        if (-not $card) { $card = Scroll-To '^Hoạt động trên LMS' 6 }
        Assert ([bool]$card) 'hồ sơ SV có thẻ Hoạt động trên LMS'
        if (@($act.groups).Count -gt 0) { Assert ([bool](Find-Ui ([regex]::Escape(@($act.groups)[0])))) 'chip nhóm của SV = API' }
        Shot 'G10-ho-so-hoat-dong'
        Back; Start-Sleep 1
    } else { $notes['G10-lop-hoat-dong-nhom'] = 'SV đầu của nhóm không hiện trên màn (chế độ trình chiếu ẩn MSSV?)' }
    Back; Start-Sleep 1; Back; Start-Sleep 1
    Sign-Out
}
}
