# 24/11 — kịch bản bổ sung cho Run-E2E-V3.ps1 (dot-source trong runner, dùng chung Scenario/Assert/Get-Api/Shot/$state).
# Mọi buổi điểm danh tạo ra là dữ liệu thử (is_test); mục kế hoạch/phiên học thử có ghi chú "E2E" và được xóa ở cuối kịch bản.
# Kịch bản xung đột: phiên A = ứng dụng trên emulator, phiên B = API (cùng giảng viên, như một thiết bị khác). Đây KHÔNG phải
# hai thiết bị thật; báo cáo ghi đúng loại kiểm thử.

function New-Guid4 { [guid]::NewGuid().ToString() }
function Put-Api([string]$path, $body, $s) {
    Invoke-RestMethod "$Api$path" -Method Put -Headers @{ Authorization = "Bearer $($s.token)" } -ContentType 'application/json; charset=utf-8' `
        -Body ($body | ConvertTo-Json -Depth 5 -Compress) -TimeoutSec 60
}
function Session-Get([int]$sid, [string]$q = 'limit=100') { Get-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/${sid}?$q" $state.gv }
function Row-Chip([int]$i, [string]$label) {
    $nodes = Get-UiNodes
    $rows = @($nodes | Where-Object { $_.Label -match '^\d{7} · |^Không có MSSV' } | Sort-Object Y)
    $y1 = $rows[$i].Y; $y2 = if ($i + 1 -lt $rows.Count) { $rows[$i + 1].Y } else { 9999 }
    @($nodes | Where-Object { $_.Label -eq $label -and $_.Y -gt $y1 -and $_.Y -lt $y2 })[0]
}

function Run-G6 {
# G6 (đang ở màn buổi vừa chốt của G3): sửa sau chốt bắt buộc lý do → nhật ký trước/sau.
Scenario 'G6-sua-sau-chot' {
    $sid = $state.session.sessionId
    $chip = Row-Chip 3 'Vắng có phép'
    Assert ([bool]$chip) 'chip của dòng 4'
    Tap-Node $chip; Start-Sleep -Milliseconds 600
    Assert ([bool](Wait-Ui 'Chưa lưu: 1 thay đổi' 10)) 'một thay đổi chưa lưu'
    Tap-Ui '^Lưu sửa$' 10 -Clickable | Out-Null
    Assert ([bool](Wait-Ui 'Sửa buổi đã chốt' 10)) 'hỏi lý do khi sửa sau chốt'
    if ($env:DLU_E2E_DEBUG) { Dump-Ui 'G6-1-dialog' }
    Start-Sleep 1; Tap-Node (Dialog-Field)
    if ($env:DLU_E2E_DEBUG) { Dump-Ui 'G6-2-tapped' }
    Send-Text 'E2E sua sau chot'
    if ($env:DLU_E2E_DEBUG) { Dump-Ui 'G6-3-typed' }
    # Không ẩn bàn phím: hộp thoại vẫn hiện đủ nút; Back/ESC sẽ đóng luôn hộp thoại.
    Shot 'G6-ly-do'
    Tap-Ui '^Xác nhận$' 10 -Clickable | Out-Null
    Assert ([bool](Wait-Ui '^Đã lưu$' 20)) 'đã lưu'
    $audit = Get-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/$sid/audit" $state.gv
    Assert ($audit[0].action -eq 'EDIT_FINAL' -and $audit[0].reason -eq 'E2E sua sau chot') 'nhật ký: sửa sau chốt + lý do'
    Tap-Node (@(Get-UiNodes | Where-Object { $_.Clickable -and $_.Y -lt 300 -and $_.X -gt 900 })[-1]); Start-Sleep 1
    Tap-Ui '^Lịch sử thay đổi$' 10 | Out-Null
    Assert ([bool](Wait-Ui 'Sửa sau khi chốt' 15)) 'màn lịch sử có bước sửa sau chốt'
    Shot 'G6-lich-su'
    Back; Start-Sleep 1
    # Cập nhật trạng thái SV mà S2 sẽ kiểm (dòng 4 đổi Vắng → Vắng có phép).
    $state.marked = @((Session-Get $sid).items | Where-Object { $_.status })
    Back; Start-Sleep 1; Back; Start-Sleep 1; Back; Start-Sleep 1; Hide-Keyboard; Start-Sleep 1
}

}

function Run-Extra {
# G7: hai phiên (A = app, B = API) trên một buổi thử mới; mất mạng; hủy buổi.
Scenario 'G7-xung-dot-mat-mang-huy' {
    Restart-App
    if (Find-Ui '^Đăng nhập$' -Clickable) { Sign-In $tLogin 'lượt ghi danh' 'GV đăng nhập (G7)' }
    $cls = $state.cls
    $search = @(Get-UiNodes | Where-Object Editable)[0]
    Tap-Node $search; Start-Sleep -Milliseconds 400; Clear-Field; Send-Text "$($cls.courseId)"; Hide-Keyboard
    Tap-Node (Wait-Ui ("^" + [regex]::Escape(($cls.courseName -split '\s+')[0])) 20 -Clickable)
    Tap-Ui '^Điểm danh' 30 -Clickable | Out-Null
    Assert ([bool](Wait-Ui 'Trên LMS \(chỉ đọc\)' 30)) 'màn điểm danh lớp'
    Tap-Ui 'Tạo buổi điểm danh' 10 -Clickable | Out-Null; Tap-Ui '^Tạo$' 10 -Clickable | Out-Null
    Assert ([bool](Wait-Ui 'Chưa ghi nhận \d+ / \d+' 30)) 'buổi mới (G7)'
    $sid = @((Get-Api "/dev/teachers/$($state.gv.userId)/classes/$($cls.courseId)/attendance" $state.gv).app.sessions)[0].sessionId
    $state.g7 = $sid
    $items = @((Session-Get $sid).items | Sort-Object { $_.student_code })
    $rows = @(Get-UiNodes | Where-Object { $_.Label -match '^\d{7} · |^Không có MSSV' } | Sort-Object Y)
    $codeOf0 = ($rows[0].Label -split ' · ')[0]
    $u0 = @((Session-Get $sid).items | Where-Object { $_.student_code -eq $codeOf0 })[0].userId
    Assert ([bool]$u0) 'xác định SV dòng 1 qua API'

    # Vòng 1: A chọn Có mặt (chưa lưu); B lưu Vắng; A đổi lọc (nhận version mới); A lưu → hộp thoại, giữ kết quả B.
    Tap-Node (Row-Chip 0 'Có mặt'); Start-Sleep -Milliseconds 500
    $v = (Session-Get $sid 'limit=1').session.version
    Put-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/$sid/marks" @{ requestId = (New-Guid4); version = $v; merge = $true
        marks = @(@{ userId = $u0; status = 'ABSENT'; expected = 'UNMARKED' }) } $state.gv | Out-Null
    Tap-Ui '^Tất cả$' 10 -Clickable | Out-Null
    Assert ([bool](Wait-Ui 'Nơi khác vừa lưu: Vắng' 20)) 'dòng bị sửa ở nơi khác được đánh dấu sau khi đổi lọc'
    Shot 'G7-noi-khac-vua-luu'
    Tap-Ui '^Lưu nháp$' 10 -Clickable | Out-Null
    Assert ([bool](Wait-Ui 'vừa được ghi nhận ở nơi khác' 20)) 'hộp thoại xung đột'
    Shot 'G7-hop-thoai-xung-dot'
    Tap-Ui '^Áp dụng và lưu$' 10 -Clickable | Out-Null; Start-Sleep 3
    $st = @((Session-Get $sid).items | Where-Object { $_.userId -eq $u0 })[0].status
    Assert ($st -eq 'ABSENT') 'không ghi đè: giữ kết quả của phiên B'

    # Vòng 2: A chọn Đi trễ; B lưu Có mặt; A lưu và chọn "dùng lựa chọn của tôi".
    Tap-Node (Row-Chip 0 'Đi trễ'); Start-Sleep -Milliseconds 500
    $v = (Session-Get $sid 'limit=1').session.version
    Put-Api "/dev/teachers/$($state.gv.userId)/attendance/sessions/$sid/marks" @{ requestId = (New-Guid4); version = $v; merge = $true
        marks = @(@{ userId = $u0; status = 'PRESENT'; expected = 'ABSENT' }) } $state.gv | Out-Null
    Tap-Ui '^Lưu nháp$' 10 -Clickable | Out-Null
    Assert ([bool](Wait-Ui 'vừa được ghi nhận ở nơi khác' 20)) 'hộp thoại xung đột (vòng 2)'
    Tap-Node (@(Get-UiNodes | Where-Object { $_.Class -match 'Switch' })[0]); Start-Sleep -Milliseconds 400
    Tap-Ui '^Áp dụng và lưu$' 10 -Clickable | Out-Null; Start-Sleep 3
    $st = @((Session-Get $sid).items | Where-Object { $_.userId -eq $u0 })[0].status
    Assert ($st -eq 'LATE') 'chọn giữ thay đổi của mình: áp dụng có chủ ý'

    # Mất mạng khi lưu: không báo thành công; có mạng lại → lưu một lần.
    $v0 = (Session-Get $sid 'limit=1').session.version
    Tap-Node (Row-Chip 1 'Vắng'); Start-Sleep -Milliseconds 500
    # Gỡ reverse KHÔNG cắt kết nối keep-alive đang mở: reconnect để cắt hẳn (giống mất mạng thật).
    Adb reverse --remove tcp:8081 | Out-Null
    & $script:AdbExe -s $script:Serial reconnect 2>$null | Out-Null; Start-Sleep 3
    & $script:AdbExe -s $script:Serial wait-for-device 2>$null | Out-Null
    try {
        Tap-Ui '^Lưu nháp$' 10 -Clickable | Out-Null; Start-Sleep 3
        Assert ([bool](Find-Ui 'Chưa lưu: 1 thay đổi')) 'mất mạng: vẫn Chưa lưu'
        Shot 'G7-mat-mang'
    } finally { Adb reverse tcp:8081 tcp:8081 | Out-Null }
    Tap-Ui '^Lưu nháp$' 10 -Clickable | Out-Null
    Assert ([bool](Wait-Ui '^Đã lưu$' 20)) 'có mạng lại: đã lưu'
    Assert ((Session-Get $sid 'limit=1').session.version -eq $v0 + 1) 'chỉ một lần ghi'

    # Hủy buổi thử theo quyền, có lý do.
    Tap-Node (@(Get-UiNodes | Where-Object { $_.Clickable -and $_.Y -lt 300 -and $_.X -gt 900 })[-1]); Start-Sleep 1
    Tap-Ui '^Hủy buổi$' 10 | Out-Null
    Start-Sleep 1; Tap-Node (Dialog-Field); Send-Text 'E2E huy buoi thu'; Start-Sleep -Milliseconds 500
    Tap-Ui '^Xác nhận$' 10 -Clickable | Out-Null; Start-Sleep 3
    Assert ((Session-Get $sid 'limit=1').session.status -eq 'CANCELLED') 'buổi đã hủy'
    Shot 'G7-da-huy'
    Back; Start-Sleep 1; Back; Start-Sleep 1; Back; Start-Sleep 1
}

# 25/11: G8 và S3 thay bằng bản chặt hơn (Scenarios-25-11.ps1).
Run-G8Strict
Run-S3Strict
}
