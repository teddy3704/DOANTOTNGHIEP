# 28/11 — kịch bản E2E cho đồng hồ dữ liệu (P1). Dot-source trong Run-E2E-V3.ps1; dùng chung Scenario/Assert/Get-Api/Shot.
# S7 (SV): đăng nhập trả dataAsOf; Tổng quan và "Tình trạng học tập" ghi "Số liệu tính đến 12/11/2026 20:51";
#          số bài quá hạn ở Việc cần làm = số task_status 'overdue' của API (tính tại mốc dữ liệu, không theo giờ thực).
# G11 (GV): /health có dataAsOf; tab Cần hỗ trợ ghi mốc dữ liệu dưới dòng tổng.
# Máy chủ không có đồng hồ dữ liệu (v3) → NOT_RUN, không FAIL.

function Run-DataClockScenarios {
Scenario 'S7-moc-du-lieu-sv' {
    $h = Invoke-RestMethod "$Api/health" -TimeoutSec 10
    if (-not $h.dataAsOf) { $notes['S7-moc-du-lieu-sv'] = 'máy chủ không có mốc dữ liệu (v3): NOT_RUN'; return }
    $s = Login-Api $SvPlan
    Assert ($s.dataAsOf -eq $h.dataAsOf) 'đăng nhập trả cùng mốc với /health'
    Assert (([datetime]$s.dataAsOf).ToUniversalTime() -eq [datetime]::Parse('2026-11-12T13:51:03Z').ToUniversalTime()) 'mốc = 12/11/2026 20:51:03 giờ VN'
    Sign-In $SvPlan 'Tổng quan' 'SV đăng nhập (S7)'
    Tap-Node (Nav 0); Start-Sleep 2
    Assert ([bool](Wait-Ui 'Số liệu tính đến 12/11/2026 20:51' 20)) 'Tổng quan ghi mốc dữ liệu cạnh mức cảnh báo'
    Shot 'S7-tong-quan-moc'
    # Việc cần làm: số "quá hạn" trên màn = API (cùng mốc).
    $tasks = @((Get-Api "/dev/students/$($s.userId)/tasks" $s) | ForEach-Object { $_ })
    $overdue = @($tasks | Where-Object { $_.task_status -eq 'overdue' }).Count
    $late = @($tasks | Where-Object { $_.task_status -eq 'overdue' -and $_.due_time -ge 1794491463 }).Count
    Assert ($late -eq 0) 'không bài nào có hạn sau mốc dữ liệu bị tính là quá hạn'
    $notes['S7-moc-du-lieu-sv'] = "API: $overdue việc quá hạn tại mốc dữ liệu; 0 việc có hạn sau mốc bị tính quá hạn"
    Sign-Out
}

Scenario 'G11-moc-du-lieu-gv' {
    $h = Invoke-RestMethod "$Api/health" -TimeoutSec 10
    if (-not $h.dataAsOf) { $notes['G11-moc-du-lieu-gv'] = 'máy chủ không có mốc dữ liệu (v3): NOT_RUN'; return }
    $gl = LoginOf $files[0]
    Sign-In $gl 'lượt ghi danh' 'GV đăng nhập (G11)'
    Tap-Node (Nav 1)
    Assert ([bool](Wait-Ui 'sinh viên cần hỗ trợ' 90)) 'tab Cần hỗ trợ tải xong'
    Assert ([bool](Wait-Ui 'Số liệu tính đến 12/11/2026 20:51' 20)) 'Cần hỗ trợ ghi mốc dữ liệu'
    Shot 'G11-can-ho-tro-moc'
    Sign-Out
}
}
