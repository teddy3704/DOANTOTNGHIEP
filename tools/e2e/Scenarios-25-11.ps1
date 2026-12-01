# 25/11 — kịch bản E2E chặt hơn (dot-source trong Run-E2E-V3.ps1 sau Scenarios-24-11.ps1; dùng chung Scenario/Assert/Get-Api/Shot/$state).
# Không dựa vào "có chữ giống ngày bất kỳ" hay "có chữ Đã học": mỗi bước đối chiếu ĐÚNG mục (id), ĐÚNG ngày, ĐÚNG số với API.
# Dữ liệu thử: buổi điểm danh is_test (G2/G7), mục kế hoạch có ghi chú "E2E <RunLabel>"; xóa ở cuối kịch bản.

function Vi-Dm([datetime]$d) { "$($d.Day)/$($d.Month)" }
function Vi-Wd([datetime]$d) { @('CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7')[[int]$d.DayOfWeek] }
function Post-Api([string]$path, $body, $s) {
    Invoke-RestMethod "$Api$path" -Method Post -Headers @{ Authorization = "Bearer $($s.token)" } -ContentType 'application/json; charset=utf-8' `
        -Body ($body | ConvertTo-Json -Depth 5 -Compress) -TimeoutSec 60
}
function Del-Api([string]$path, $s) { Invoke-RestMethod "$Api$path" -Method Delete -Headers @{ Authorization = "Bearer $($s.token)" } -TimeoutSec 60 }
function Plan-Items($s) { @((Get-Api "/dev/students/$($s.userId)/study-plan" $s).days | ForEach-Object { $_.items }) }
# Chờ theo trạng thái API (có giới hạn), không ngủ cố định.
function Wait-Api([scriptblock]$cond, [int]$TimeoutSec = 15) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec) { $r = & $cond; if ($r) { return $r }; Start-Sleep -Milliseconds 500 }
    return $null
}
# Mọi lớp của GV qua API (đủ các trang).
function All-Classes($s) {
    $all = @(); $off = 0
    do {
        $p = Get-Api "/dev/teachers/$($s.userId)/classes?groupBy=term&offset=$off&limit=100" $s
        $all += @($p.items); $off += 100
    } while ($off -lt $p.total)
    Assert ($all.Count -eq $p.total) "đủ trang ($($all.Count)/$($p.total))"
    return $all
}
function Compare-Set([long[]]$got, [long[]]$want, [string]$what) {
    $missing = @($want | Where-Object { $_ -notin $got }); $extra = @($got | Where-Object { $_ -notin $want })
    $dup = $got.Count - @($got | Sort-Object -Unique).Count
    if ($missing.Count -or $extra.Count -or $dup) {
        throw "ASSERT: $what — thiếu $($missing.Count) [$(($missing | Select-Object -First 5) -join ',')], thừa $($extra.Count) [$(($extra | Select-Object -First 5) -join ',')], trùng $dup"
    }
}

# G5 (thay bản cũ): mở lại app → Lớp tôi dạy → đúng lớp → Điểm danh → đúng buổi (đã chốt) → số trên màn = API.
function Run-G5Strict {
Scenario 'G5-mo-lai-app' {
    Restart-App
    if (Find-Ui '^Đăng nhập$' -Clickable) { Sign-In $tLogin 'lượt ghi danh' 'GV đăng nhập lại' }
    $sid = $state.session.sessionId
    $d = Get-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/${sid}?limit=5" $state.gv
    $wantExcused = @($state.marked | Where-Object { $_.status -eq 'EXCUSED' }).Count
    Assert ($d.session.status -eq 'FINAL' -and $d.counts.excused -eq $wantExcused) 'API: buổi còn nguyên sau khi mở lại app'
    $cls = $state.cls
    $search = @(Get-UiNodes | Where-Object Editable)[0]
    Tap-Node $search; Start-Sleep -Milliseconds 400; Clear-Field; Send-Text "$($cls.courseId)"; Hide-Keyboard
    Tap-Node (Wait-Ui ("^" + [regex]::Escape(($cls.courseName -split '\s+')[0])) 20 -Clickable)
    Tap-Ui '^Điểm danh' 30 -Clickable | Out-Null
    Assert ([bool](Wait-Ui 'Trên LMS \(chỉ đọc\)' 30)) 'màn điểm danh lớp'
    # Buổi trong danh sách: dòng "Đã chốt · đã ghi m/N" của đúng buổi (API: thứ tự mới nhất trước, buổi G5 là buổi FINAL mới nhất).
    $sessions = @((Get-Api "/dev/teachers/$($state.gv.userId)/classes/$($cls.courseId)/attendance" $state.gv).app.sessions)
    $idx = [array]::IndexOf(@($sessions | ForEach-Object { $_.sessionId }), $sid)
    Assert ($idx -ge 0) 'API: buổi có trong danh sách của lớp'
    $marked = $d.counts.total - $d.counts.unmarked
    $rows = @(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -match "· đã ghi \d+/\d+" } | Sort-Object Y)
    Assert ($rows.Count -gt $idx) 'dòng buổi hiện trên màn'
    Assert ($rows[$idx].Label -match "Đã chốt · đã ghi $marked/$($d.counts.total)") "dòng thứ $($idx + 1): Đã chốt, đã ghi $marked/$($d.counts.total)"
    Tap-Node $rows[$idx]
    $want = "Có mặt $($d.counts.present) · Trễ $($d.counts.late) · Có phép $($d.counts.excused) · Vắng $($d.counts.absent) · Chưa ghi nhận $($d.counts.unmarked) / $($d.counts.total)"
    Assert ([bool](Wait-Ui ([regex]::Escape($want)) 30)) 'màn buổi: số đếm = API'
    Assert ([bool](Find-Ui '^Đã chốt')) 'màn buổi: Đã chốt'
    Shot 'G5-mo-lai-buoi'
    Back; Start-Sleep 1; Back; Start-Sleep 1; Back; Start-Sleep 1
    Sign-Out
}
}

# A*: mỗi GV — đủ các trang, so TẬP courseId với nguồn phân công (CSV), báo thiếu/thừa; số tổng trên màn = API.
function Run-AllTeachersStrict {
    $k = 0
    foreach ($f in $files) {
        $k++
        Scenario "A$k-GV-$k" {
            $l = LoginOf $f
            Sign-In $l 'lượt ghi danh' "GV-$k đăng nhập"
            $s = Login-Api $l
            $sum = Get-Api "/dev/teachers/$($s.userId)/classes/summary?groupBy=term" $s
            $want = @(In-Db @((Get-Content -Raw $f.FullName | ConvertFrom-Json).course_ids | ForEach-Object { [long]$_ }))
            $got = @(All-Classes $s | ForEach-Object { [long]$_.courseId })
            Compare-Set $got $want "GV-${k}: tập lớp API = nguồn phân công"
            Assert ($sum.totals.classes -eq $want.Count) 'số tổng API = nguồn'
            Assert ([bool](Find-Ui ([regex]::Escape((TotalsText $sum))))) 'số tổng trên màn = API'
            Shot "A$k-GV"
            Sign-Out
        }
    }
}

# G8 (thay bản cũ): đổi học kỳ và môn trên màn; tập lớp, n/N, nhóm thiếu dữ liệu (không %), xếp hạng chỉ khi cùng môn.
$script:ReasonLabel = @{ ROSTER_ONLY = 'Chỉ có danh sách ghi danh, không có hoạt động'; NO_GRADED_ACTIVITY = 'Không có hoạt động có chấm điểm'; NO_STUDENT_DATA = 'Chưa sinh viên nào có số liệu' }
function Cmp-Ids($c) { @(@($c.comparable) + @($c.lowCoverage) + @($c.noData) | ForEach-Object { [long]$_.courseId }) }
function Pick-Dropdown([string]$current, [string]$target) {
    $dd = @(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -like "*$current*" -and $_.Y -lt 900 } | Sort-Object Y)[0]
    Assert ([bool]$dd) "ô chọn đang là '$current'"
    Tap-Node $dd
    $opt = Wait-Ui ("^" + [regex]::Escape($target) + '$') 10
    Assert ([bool]$opt) "menu có '$target'"
    Tap-Node (@(Find-Ui ("^" + [regex]::Escape($target) + '$'))[-1]); Start-Sleep 2
}
# Kiểm một trạng thái của màn so sánh với API $c (học kỳ $termKey, môn $subj hoặc tất cả).
function Check-Comparison($c, $classes, [string]$termKey, [string]$what) {
    $total = @(Cmp-Ids $c).Count
    Assert ([bool](Wait-Ui "^$total lớp · dữ liệu LMS \(bản xuất\) đến" 30)) "${what}: số lớp trên màn = API ($total)"
    $want = @($classes | Where-Object { $termKey -eq 'all' -or ($(if ($_.termKey) { $_.termKey } else { '_none' })) -eq $termKey } | ForEach-Object { [long]$_.courseId })
    if ($c.subject -eq 'all') { Compare-Set (Cmp-Ids $c) $want "${what}: tập lớp so sánh = tập lớp của GV trong phạm vi" }
    foreach ($r in @($c.noData)) { Assert ($null -eq $r.averageProgress) "${what}: lớp thiếu dữ liệu không có % (API)" }
}
function Run-G8Strict {
Scenario 'G8-so-sanh-lop' {
    if (-not (Find-Ui '^So sánh tiến độ các lớp$' -Clickable)) { Restart-App; if (Find-Ui '^Đăng nhập$' -Clickable) { Sign-In $tLogin 'lượt ghi danh' 'GV đăng nhập (G8)' } }
    $classes = All-Classes $state.gv
    Timed 'mở So sánh tiến độ' { Tap-Ui '^So sánh tiến độ các lớp$' 10 -Clickable | Out-Null } '\d+ lớp · dữ liệu LMS' 60 | Out-Null
    $base = Get-Api "/dev/teachers/$($state.gv.userId)/classes/comparison" $state.gv
    $terms = @($base.terms)
    $t0 = $terms[0]
    $c = Get-Api "/dev/teachers/$($state.gv.userId)/classes/comparison?term=$([uri]::EscapeDataString($t0.key))" $state.gv
    Check-Comparison $c $classes $t0.key "mặc định ($($t0.label))"
    Assert ([bool](Find-Ui 'chọn một môn để xếp hạng') -or @($c.comparable).Count -eq 0) 'chưa chọn môn: không xếp hạng'
    Assert (-not (Find-Ui '^1\. ')) 'chưa chọn môn: không có số thứ hạng'
    Shot 'G8-mac-dinh'
    # Đổi sang "Tất cả học kỳ": tập lớp = mọi lớp của GV.
    Pick-Dropdown "$($t0.label) ($($t0.classes))" 'Tất cả học kỳ'
    $ca = Get-Api "/dev/teachers/$($state.gv.userId)/classes/comparison?term=all" $state.gv
    Check-Comparison $ca $classes 'all' 'tất cả học kỳ'
    Assert (@(Cmp-Ids $ca).Count -eq $classes.Count) "tất cả học kỳ: $($classes.Count) lớp"
    # Đổi sang học kỳ khác (nếu có).
    $cur = 'Tất cả học kỳ'; $tk = 'all'; $cc = $ca
    if ($terms.Count -gt 1) {
        $t1 = $terms[1]
        Pick-Dropdown $cur "$($t1.label) ($($t1.classes))"
        $cc = Get-Api "/dev/teachers/$($state.gv.userId)/classes/comparison?term=$([uri]::EscapeDataString($t1.key))" $state.gv
        Check-Comparison $cc $classes $t1.key "học kỳ $($t1.label)"
        $cur = "$($t1.label) ($($t1.classes))"; $tk = $t1.key
    }
    # Nhóm thiếu dữ liệu: đúng số, lý do + sĩ số, không phần trăm.
    if (@($cc.noData).Count -gt 0) {
        $h = Scroll-To "^Chưa có dữ liệu tiến độ \($(@($cc.noData).Count)\)"
        Assert ([bool]$h) 'nhóm Chưa có dữ liệu tiến độ đúng số'
        Tap-Node $h; Start-Sleep 1
        $r0 = @($cc.noData)[0]
        $line = Wait-Ui ([regex]::Escape("$($script:ReasonLabel[$r0.reason]) · $($r0.roster) SV")) 10
        Assert ([bool]$line) 'dòng thiếu dữ liệu: lý do + sĩ số'
        Assert ($line.Label -notmatch '\d+([,.]\d+)?\s*%') 'dòng thiếu dữ liệu không có %'
        Shot 'G8-thieu-du-lieu'
        Swipe-Down 3000; Start-Sleep 1
    }
    # Chọn một môn (ưu tiên môn có ≥ 2 lớp) → có xếp hạng khi đủ dữ liệu; n/N = API.
    $subj = @($cc.subjects | Where-Object { $_.key -ne '_nocode' } | Sort-Object { - $_.classes } | Select-Object -First 1)[0]
    if ($subj) {
        Pick-Dropdown 'Tất cả môn' "$($subj.label) ($($subj.classes))"
        $cs = Get-Api "/dev/teachers/$($state.gv.userId)/classes/comparison?term=$([uri]::EscapeDataString($tk))&subject=$([uri]::EscapeDataString($subj.key))" $state.gv
        Check-Comparison $cs $classes $tk "môn $($subj.label)"
        Assert (@(Cmp-Ids $cs).Count -eq $subj.classes) 'số lớp của môn = số trong menu'
        if (@($cs.comparable).Count -gt 0) {
            $r = $cs.comparable[0]
            Assert ([bool](Wait-Ui ([regex]::Escape("$($r.withProgress)/$($r.roster) SV có số liệu")) 10)) 'n/N của lớp đầu = API'
            Assert ([bool](Find-Ui '^Đủ dữ liệu để so sánh')) 'cùng môn: nhóm xếp hạng'
            if (@($cs.comparable).Count -ge 2) { Assert ([bool](Find-Ui '^1\. ')) 'cùng môn: có thứ hạng 1.' }
        }
        Shot 'G8-cung-mon'
    }
    Back; Start-Sleep 1
}
}

# G9: tài khoản nhiều lớp nhất (vd. 109 lớp): màn so sánh "Tất cả học kỳ" = đủ tập lớp; API mọi GV: tập lớp so sánh = tập lớp.
function Run-G9ManyClasses {
Scenario 'G9-so-sanh-nhieu-lop' {
    $best = $null
    foreach ($f in $files) {
        $l = LoginOf $f; $s = Login-Api $l
        $cls = All-Classes $s
        $ca = Get-Api "/dev/teachers/$($s.userId)/classes/comparison?term=all" $s
        Compare-Set (Cmp-Ids $ca) @($cls | ForEach-Object { [long]$_.courseId }) "${l}: so sánh tất cả học kỳ = tập lớp"
        if (-not $best -or $cls.Count -gt $best.n) { $best = @{ login = $l; s = $s; n = $cls.Count; ca = $ca; cls = $cls } }
    }
    Sign-In $best.login 'lượt ghi danh' "GV nhiều lớp ($($best.n)) đăng nhập"
    Timed 'mở So sánh (nhiều lớp)' { Tap-Ui '^So sánh tiến độ các lớp$' 10 -Clickable | Out-Null } '\d+ lớp · dữ liệu LMS' 60 | Out-Null
    $base = Get-Api "/dev/teachers/$($best.s.userId)/classes/comparison" $best.s
    $t0 = @($base.terms)[0]
    Pick-Dropdown "$($t0.label) ($($t0.classes))" 'Tất cả học kỳ'
    Check-Comparison $best.ca $best.cls 'all' "GV $($best.n) lớp"
    Shot 'G9-nhieu-lop'
    # Xếp hạng cùng môn: tìm (qua API) môn có ≥ 2 lớp đủ dữ liệu trong "Tất cả học kỳ", chọn trên màn, kiểm thứ tự = API.
    $rk = $null
    foreach ($sj in @($best.ca.subjects | Where-Object { $_.classes -ge 2 -and $_.key -ne '_nocode' })) {
        $cs = Get-Api "/dev/teachers/$($best.s.userId)/classes/comparison?term=all&subject=$([uri]::EscapeDataString($sj.key))" $best.s
        if (@($cs.comparable).Count -ge 2) { $rk = @{ sj = $sj; cs = $cs }; break }
    }
    if ($rk) {
        Pick-Dropdown 'Tất cả môn' "$($rk.sj.label) ($($rk.sj.classes))"
        Assert ([bool](Wait-Ui "^$(@(Cmp-Ids $rk.cs).Count) lớp · dữ liệu LMS" 30)) 'môn đã chọn: số lớp = API'
        Assert ([bool](Find-Ui '^Đủ dữ liệu để so sánh')) 'cùng môn: nhóm xếp hạng'
        # Số hạng nằm chung nút với tên lớp: "1. <tên> …".
        $one = Wait-Ui '^1\. ' 10; $two = Find-Ui '^2\. ' | Select-Object -First 1
        Assert ([bool]$one -and [bool]$two -and $one.Y -lt $two.Y) 'có thứ hạng 1., 2. theo thứ tự'
        $r1 = $rk.cs.comparable[0]
        Assert ([bool](Find-Ui ([regex]::Escape("$($r1.withProgress)/$($r1.roster) SV có số liệu")))) 'hạng 1: n/N = API (lớp tiến độ cao nhất)'
        Shot 'G9-xep-hang-cung-mon'
    } else { $notes['G9-so-sanh-nhieu-lop'] = 'không môn có mã nào có ≥ 2 lớp đủ dữ liệu: xếp hạng cùng môn NOT_RUN trên UI' }
    # "Chưa có mã môn" gom nhiều môn: có lớp đủ dữ liệu nhưng KHÔNG xếp hạng.
    $nc = @($best.ca.subjects | Where-Object { $_.key -eq '_nocode' })[0]
    if ($nc) {
        $cur = if ($rk) { "$($rk.sj.label) ($($rk.sj.classes))" } else { 'Tất cả môn' }
        Pick-Dropdown $cur "$($nc.label) ($($nc.classes))"
        Assert ([bool](Wait-Ui "^$($nc.classes) lớp · dữ liệu LMS" 30)) 'Chưa có mã môn: số lớp = menu'
        $cn = Get-Api "/dev/teachers/$($best.s.userId)/classes/comparison?term=all&subject=_nocode" $best.s
        if (@($cn.comparable).Count -gt 0) {
            Assert ([bool](Wait-Ui 'lớp chưa có mã môn, không xếp hạng' 10)) 'Chưa có mã môn: nói rõ không xếp hạng'
            Assert (-not (Find-Ui '^1\. ')) 'Chưa có mã môn: không có số thứ hạng'
        }
        Shot 'G9-chua-co-ma-mon'
    }
    Back; Start-Sleep 1
    Sign-Out
}
}

# S3 (thay bản cũ): đúng việc, đúng ngày, đúng id/thời lượng/ghi chú; đổi ngày giữ id; lịch → đúng mục; đã học → API → mở lại app; chống trùng.
function Run-S3Strict {
Scenario 'S3-ke-hoach-ca-nhan' {
    $note = "E2E $RunLabel"
    Sign-In $SvPlan 'Tổng quan' 'SV kế hoạch đăng nhập'
    $s = Login-Api $SvPlan
    # Dọn mục thử còn sót của lượt trước (chỉ mục có ghi chú bắt đầu bằng "E2E ").
    foreach ($o in @(Plan-Items $s | Where-Object { $_.note -like 'E2E *' })) { Del-Api "/dev/students/$($s.userId)/study-plan/items/$($o.id)" $s | Out-Null }
    $today = (Get-Date).Date; $d1 = $today.AddDays(1); $d2 = $today.AddDays(2)
    Tap-Node (Nav 2); Assert ([bool](Wait-Ui '^\d+ việc' 30)) 'Việc cần làm mở'
    # Kế hoạch ghi loại 'assign'/'quiz', danh sách việc ghi 'assignment'/'quiz'.
    # Thẻ đầu có nút "Thêm vào kế hoạch": tiêu đề thẻ = nút gần nhất phía trên → việc trong API.
    $nodes = Get-UiNodes
    $btn = @($nodes | Where-Object { $_.Clickable -and $_.Label -eq 'Thêm vào kế hoạch' } | Sort-Object Y)[0]
    Assert ([bool]$btn) 'có nút Thêm vào kế hoạch'
    $tasks = @((Get-Api "/dev/students/$($s.userId)/tasks" $s) | ForEach-Object { $_ } | Where-Object { $_.task_status -in 'pending', 'overdue', 'due_unclear' })
    $above = @($nodes | Where-Object { $_.Y -lt $btn.Y -and $_.Label } | Sort-Object Y -Descending)
    $task = $null
    foreach ($n in $above) { $task = @($tasks | Where-Object { $n.Label -like "*$($_.title)*" })[0]; if ($task) { break } }
    Assert ([bool]$task) 'xác định đúng việc của thẻ qua API'
    Tap-Node $btn
    Tap-Ui ("^Ngày mai " + [regex]::Escape((Vi-Dm $d1)) + '$') 10 | Out-Null
    Tap-Ui '^45 phút$' 5 | Out-Null
    if ($env:DLU_E2E_DEBUG) { Dump-Ui 'S3-1-sheet' }
    Tap-Node (@(Get-UiNodes | Where-Object Editable)[-1]); Send-Text $note
    if ($env:DLU_E2E_DEBUG) { Dump-Ui 'S3-2-typed' }
    Start-Sleep -Milliseconds 500   # không ẩn bàn phím: Back/ESC đóng luôn bảng nhập
    # Bấm đúp nút lưu (hai lần chạm liên tiếp): chỉ được tạo MỘT mục.
    $save = @(Find-Ui '^Thêm vào kế hoạch$' -Clickable | Sort-Object Y)[-1]
    Adb-Ok shell "input tap $($save.X) $($save.Y); input tap $($save.X) $($save.Y)" | Out-Null
    $mine = Wait-Api { $m = @(Plan-Items $s | Where-Object { $_.note -eq $note }); if ($m.Count -ge 1) { , $m } } 15
    Start-Sleep 2; $mine = @(Plan-Items $s | Where-Object { $_.note -eq $note })
    Assert ($mine.Count -eq 1) "bấm đúp: đúng MỘT mục (có $($mine.Count))"
    $it = $mine[0]
    Assert ($it.date -eq $d1.ToString('yyyy-MM-dd')) "API: ngày = ngày mai ($($it.date))"
    Assert ($it.minutes -eq 45 -and $it.origin -eq 'manual' -and [long]$it.sourceId -eq [long]$task.source_id -and $it.sourceType -eq ($task.task_type -replace '^assignment$', 'assign')) 'API: 45 phút, mục cá nhân, đúng việc'
    $id = $it.id
    # Chống trùng (1) cùng việc, CÙNG ngày: chặn ngay trong phiếu, không tạo gì.
    Tap-Node (@(Find-Ui '^Trong kế hoạch: ' -Clickable | Sort-Object Y)[0])
    Tap-Ui ("^Ngày mai " + [regex]::Escape((Vi-Dm $d1)) + '$') 10 | Out-Null
    Tap-Node (@(Find-Ui '^Thêm vào kế hoạch$' -Clickable | Sort-Object Y)[-1])
    Assert ([bool](Wait-Ui 'Việc này đã có trong kế hoạch ngày này' 10)) 'chống trùng cùng ngày: báo ngay trong phiếu'
    # (2) cùng việc, NGÀY KHÁC: hỏi trước khi thêm buổi nữa → "Không thêm".
    Tap-Ui ("^" + (Vi-Wd $d2) + " " + [regex]::Escape((Vi-Dm $d2)) + '$') 10 | Out-Null
    Tap-Node (@(Find-Ui '^Thêm vào kế hoạch$' -Clickable | Sort-Object Y)[-1])
    Assert ([bool](Wait-Ui '^Việc này đã có trong kế hoạch$' 10)) 'ngày khác: hỏi trước khi thêm buổi nữa'
    Tap-Ui '^Không thêm$' 5 -Clickable | Out-Null; Start-Sleep 1
    if (Find-Ui '^45 phút$|^60 phút$') { Back; Start-Sleep 1 }
    Assert (@(Plan-Items $s | Where-Object { [long]$_.sourceId -eq [long]$task.source_id -and $_.note -eq $note }).Count -eq 1 -and
            @(Plan-Items $s | Where-Object { [long]$_.sourceId -eq [long]$task.source_id }).Count -eq 1) 'chống trùng: vẫn đúng một mục của việc này'
    # Tiêu đề ngày của Kế hoạch tuần nằm chung nút với "Đã học x/y phút": khớp đầu nhãn, không đòi hết nhãn.
    # Lịch → đúng ngày → đúng mục → Kế hoạch tuần mở đúng ngày.
    Tap-Node (Nav 0); Start-Sleep 2
    $cal = Scroll-To '^Lịch hạn nộp'
    Tap-Node (@(Find-Ui '^Lịch hạn nộp' -Clickable)[0])
    Assert ([bool](Wait-Ui '^Lịch hạn nộp và kế hoạch$' 20)) 'mở lịch'
    Tap-Ui '^Tuần$' 10 -Clickable | Out-Null; Start-Sleep 2
    if ($d1.DayOfWeek -eq 'Monday') { Tap-Node (@(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -match 'Tuần sau|tiếp' })[0]); Start-Sleep 2 }
    $head = Scroll-To ("^" + (Vi-Wd $d1) + " " + [regex]::Escape((Vi-Dm $d1)) + '( · Hôm nay)?$')
    Assert ([bool]$head) 'lịch tuần có ngày của mục'
    $ev = @(Get-UiNodes | Where-Object { $_.Clickable -and $_.Y -gt $head.Y -and $_.Label -like "*$($task.title)*" } | Sort-Object Y)[0]
    Assert ([bool]$ev) 'lịch: mục kế hoạch nằm dưới đúng ngày'
    Tap-Node $ev
    Assert ([bool](Wait-Ui ("^" + (Vi-Wd $d1) + ", " + [regex]::Escape((Vi-Dm $d1)) + '( |$)') 20)) 'Kế hoạch tuần mở ĐÚNG ngày của mục'
    $row = Wait-Ui ([regex]::Escape($note)) 10
    Assert ([bool]$row) 'đúng mục trong ngày'
    Shot 'S3-lich-dung-ngay'
    # Đổi ngày (giữ id).
    $menu = @(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -eq 'Tùy chọn' -and [math]::Abs($_.Y - $row.Y) -lt 150 })[0]
    Assert ([bool]$menu) 'menu của đúng mục'
    Tap-Node $menu; Tap-Ui '^Đổi ngày, thời lượng$' 10 | Out-Null
    Tap-Ui ("^" + (Vi-Wd $d2) + " " + [regex]::Escape((Vi-Dm $d2)) + '$') 10 | Out-Null
    Tap-Ui '^Lưu thay đổi$' 10 -Clickable | Out-Null
    $moved = Wait-Api { $m = @(Plan-Items $s | Where-Object { $_.id -eq $id -and $_.date -eq $d2.ToString('yyyy-MM-dd') }); if ($m.Count -eq 1) { $m[0] } } 15
    Assert ([bool]$moved) 'API: cùng id, ngày mới'
    Assert ($moved.minutes -eq 45 -and $moved.note -eq $note) 'API: giữ thời lượng, ghi chú'
    # Mở ngày mới bằng ô ngày (nhãn có số phút của ngày) → đánh dấu đã học → API đúng id.
    Tap-Node (@(Get-UiNodes | Where-Object { $_.Label -match ("^" + (Vi-Wd $d2) + " " + [regex]::Escape((Vi-Dm $d2)) + ", \d+ phút trong kế hoạch") })[0]); Start-Sleep 1
    Assert ([bool](Wait-Ui ("^" + (Vi-Wd $d2) + ", " + [regex]::Escape((Vi-Dm $d2)) + '( |$)') 10)) 'ô ngày mở đúng ngày mới'
    $cb = @(Get-UiNodes | Where-Object { $_.Class -match 'CheckBox' -and $_.Label -match [regex]::Escape($note) })[0]
    Assert ([bool]$cb -and -not $cb.Checked) 'mục chưa đánh dấu'
    Tap-Node $cb
    $done = Wait-Api { $m = @(Plan-Items $s | Where-Object { $_.id -eq $id -and $_.status -eq 'done' }); if ($m.Count -eq 1) { $m[0] } } 15
    Assert ([bool]$done) 'API: đúng mục chuyển done'
    Assert (@(Plan-Items $s | Where-Object { $_.status -eq 'done' -and $_.note -like 'E2E *' -and $_.id -ne $id }).Count -eq 0) 'không mục nào khác bị đổi'
    Shot 'S3-da-hoc'
    # Mở lại app → lịch → ngày mới → mục vẫn đã đánh dấu.
    # Tắt hẳn rồi mở lại: app chỉ nhớ tên đăng nhập, không lưu phiên → đăng nhập lại (giống G5).
    Restart-App
    if (Find-Ui '^Đăng nhập$' -Clickable) { Sign-In $SvPlan 'Tổng quan' 'SV đăng nhập lại (S3)' }
    Assert ([bool](Wait-Ui '^Việc ưu tiên$|Tổng quan' 40)) 'mở lại app'
    Scroll-To '^Lịch hạn nộp' | Out-Null
    Tap-Node (@(Find-Ui '^Lịch hạn nộp' -Clickable)[0]); Assert ([bool](Wait-Ui '^Lịch hạn nộp và kế hoạch$' 20)) 'mở lịch (sau khi mở lại)'
    Tap-Ui '^Tuần$' 10 -Clickable | Out-Null; Start-Sleep 2
    if ($d2.DayOfWeek -in 'Monday', 'Tuesday' -and $today.DayOfWeek -eq 'Sunday') { }   # tuần hiển thị bắt đầu từ T2
    $head = Scroll-To ("^" + (Vi-Wd $d2) + " " + [regex]::Escape((Vi-Dm $d2)) + '( · Hôm nay)?$')
    if ($head) {
        Tap-Node (@(Get-UiNodes | Where-Object { $_.Clickable -and $_.Y -gt $head.Y -and $_.Label -like "*$($task.title)*" } | Sort-Object Y)[0])
        Assert ([bool](Wait-Ui ("^" + (Vi-Wd $d2) + ", " + [regex]::Escape((Vi-Dm $d2)) + '( |$)') 20)) 'sau mở lại: đúng ngày'
        $cb = @(Get-UiNodes | Where-Object { $_.Class -match 'CheckBox' -and $_.Label -match [regex]::Escape($note) })[0]
        Assert ([bool]$cb -and $cb.Checked) 'sau mở lại: mục vẫn đã đánh dấu'
        Shot 'S3-sau-mo-lai'
    } else { $notes['S3-ke-hoach-ca-nhan'] = 'ngày mới ở tuần sau trên lịch: kiểm sau mở lại qua API' }
    # Dọn: xóa mục thử qua menu (mục done không còn "Đổi ngày" nhưng vẫn xóa được).
    $row = Wait-Ui ([regex]::Escape($note)) 5
    if ($row) {
        $menu = @(Get-UiNodes | Where-Object { $_.Clickable -and $_.Label -eq 'Tùy chọn' -and [math]::Abs($_.Y - $row.Y) -lt 150 })[0]
        Tap-Node $menu; Tap-Ui '^Xóa khỏi kế hoạch$' 10 | Out-Null; Tap-Ui '^Xóa$' 10 -Clickable | Out-Null
    }
    $gone = Wait-Api { if (@(Plan-Items $s | Where-Object { $_.note -eq $note }).Count -eq 0) { $true } } 15
    if (-not $gone) { foreach ($o in @(Plan-Items $s | Where-Object { $_.note -eq $note })) { Del-Api "/dev/students/$($s.userId)/study-plan/items/$($o.id)" $s | Out-Null } }
    if ($row) { Assert ([bool]$gone) 'đã xóa mục thử qua giao diện' }
    else {
        # 29/11: ngày mới ở tuần sau (vd. chạy vào Chủ nhật) → mục không có trên màn tuần này; đã dọn qua API.
        Assert (@(Plan-Items $s | Where-Object { $_.note -eq $note }).Count -eq 0) 'mục thử (tuần sau) đã dọn qua API'
        $notes['S3-ke-hoach-ca-nhan'] = 'ngày mới ở tuần sau: kiểm sau mở lại và dọn qua API'
    }
    Back; Start-Sleep 1; Back; Start-Sleep 1
    Sign-Out
}
}

# S4 Học vụ: mỗi mục đối chiếu NỘI DUNG với API của chính chủ tài khoản; mục không có nguồn phải báo thiếu rõ ràng.
function Vn([double]$v, [int]$d = 2) { $v.ToString("F$d", [Globalization.CultureInfo]::InvariantCulture).Replace('.', ',') }
function Run-S4HocVu {
Scenario 'S4-hoc-vu-noi-dung' {
    Sign-In $SvPlan 'Tổng quan' 'SV học vụ đăng nhập'
    $s = Login-Api $SvPlan
    Assert ((Status-Api "/dev/students/$($s.userId + 1)/portal/transcript" $s) -eq 403) 'không đọc được học vụ của người khác (403)'
    $missing = 'Chưa có dữ liệu Portal cho MSSV này'
    Tap-Node (Nav 4); Assert ([bool](Wait-Ui '^Học vụ$' 30)) 'mở Học vụ'
    $checks = [ordered]@{
        # Một khối số liệu có thể là MỘT nút trợ năng ("2,30 GPA … 6,47 Hệ 10 135 …"): so khớp theo từ, không theo đầu nhãn.
        'Bảng điểm' = { param($r) $x = $r.summary
            @((Vn $x.cumulativeGpa4), (Vn $x.cumulativeGpa10), (Vn $x.cumulativeCredits 0)) | ForEach-Object { "(^|\s)$([regex]::Escape($_))(\s|$)" } }
        'Rèn luyện' = { param($r) $last = @($r.terms)[-1]
            @("(^|\s)$([regex]::Escape((Vn $last.finalScore 0)))(\s|$)") + $(if ($last.classification) { @("(^|\s)$([regex]::Escape($last.classification))(\s|$)") } else { @() }) }
        'Chương trình đào tạo' = $null
        'Quyết định học vụ' = $null
    }
    $paths = @{ 'Bảng điểm' = 'transcript'; 'Rèn luyện' = 'conduct'; 'Chương trình đào tạo' = 'program'; 'Quyết định học vụ' = 'decisions' }
    $seen = [ordered]@{}
    foreach ($entry in $checks.Keys) {
        $code = Status-Api "/dev/students/$($s.userId)/portal/$($paths[$entry])" $s
        # 01/12: không có nguồn → nút không hiện (không còn màn "chưa có dữ liệu Portal").
        if ($code -eq 404) {
            Start-Sleep 2
            Assert (-not (Find-Ui ("^" + [regex]::Escape($entry) + "(\s|$)") -Clickable)) "${entry}: không có nguồn → không hiện nút"
            $seen[$entry] = 'thiếu nguồn (404) → không hiện nút'
            continue
        }
        Tap-Ui ("^" + [regex]::Escape($entry) + "(\s|$)") 10 -Clickable | Out-Null
        Assert ([bool](Wait-Ui ("^" + [regex]::Escape($entry) + "$") 10)) "mở $entry"
        if ($code -eq 404) {
            Assert ([bool](Wait-Ui ([regex]::Escape($missing)) 20)) "${entry}: không có nguồn → báo thiếu rõ ràng"
            $seen[$entry] = 'thiếu nguồn (404) → màn báo thiếu'
        } elseif ($code -eq 200 -and $checks[$entry]) {
            $r = Get-Api "/dev/students/$($s.userId)/portal/$($paths[$entry])" $s
            foreach ($pat in (& $checks[$entry] $r)) { Assert ([bool](Wait-Ui $pat 20)) "${entry}: giá trị trên màn = API ($pat)" }
            Assert (-not (Find-Ui ([regex]::Escape($missing)))) "${entry}: có nguồn thì không báo thiếu"
            $seen[$entry] = 'có nguồn → giá trị khớp API'
        } elseif ($code -eq 200) {
            Assert (-not (Find-Ui ([regex]::Escape($missing)))) "${entry}: có nguồn thì không báo thiếu"
            $seen[$entry] = 'có nguồn (chỉ kiểm không báo thiếu)'
        } else { throw "ASSERT: ${entry}: API trả $code" }
        # Màn trạng thái trống ít màu: không qua bước "ảnh trắng" của Shot; nội dung đã kiểm qua cây UI ở trên.
        if ($code -eq 404) { Save-Screen (Join-Path $shots ("S4-" + $paths[$entry] + ".png")) } else { Shot ("S4-" + ($paths[$entry])) }
        Back; Start-Sleep 1
        Assert ([bool](Wait-Ui '^Học vụ$' 10)) "quay lại từ $entry"
    }
    $notes['S4-hoc-vu-noi-dung'] = ($seen.GetEnumerator() | ForEach-Object { "$($_.Key): $($_.Value)" }) -join '; '
    Sign-Out
}
}
