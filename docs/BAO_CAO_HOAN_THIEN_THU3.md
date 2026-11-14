# Báo cáo hoàn thiện cho buổi Thứ Ba 17/11 (làm ngày 14/11)

1. **Đã làm (commit cục bộ, không push):** fbcaa80 script quản trị đọc pgpass/không treo + chính sách mật khẩu thử local; e3c4953, 17ae431 sửa lỗi thấy trên máy ảo (dự báo "Chưa có điểm", GPA ≤ thang 4, ẩn "Chế độ demo", Tổng quan 3 thẻ, tên học phần đầy đủ, "Xếp loại dự kiến") + runner E2E; 6a860ee, commit cuối runner; abc0aed sửa `setState` trả Future + 7 test giảng viên; commit tài liệu cuối.
2. **Test:** backend 387 lượt (386 đạt, 0 không đạt, 1 bỏ qua); Flutter 426/426 bản gọn + 426/426 bản đầy đủ, analyze sạch; độ bao phủ màn giảng viên 96,3% (trước 59,5%), sinh viên 80,8%; AccuracyBacktestIT chạy lại trên bản sao: đạt.
3. **E2E máy ảo (7 tình huống, đăng nhập qua giao diện):** 3 lượt cuối bc1/bc2/bc3 = 7/7, 7/7, 7/7 PASS, 0 chạm lại. Lượt hỏng giữ trong lịch sử: run0 (lỗi runner), chot3 (chạm tab không nhận), final1 (mã đăng nhập cũ còn trong ô) — `docs/BAO_CAO_KIEM_THU.md` mục 9.
4. **APK:** `D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk`, SHA-256 `dfbfe8a3cb1347cd0c21c6d984426524176a0ccefffff69f805b45a06e4892f8` (commit abc0aed).
5. **Database:** ứng dụng dùng `lms_mobile_group_real` (cụm 55432). **v2 chưa bật**: chưa tạo được trên cụm chính vì thiếu quyền quản trị PostgreSQL; trên bản sao: 2.989 học phần, 45.577 dòng ghi danh, 19/19 học kỳ khớp.
6. **Tài khoản:** `AUTH_REAL` 4 tài khoản theo kịch bản (3 SV, 1 GV), mật khẩu thử của owner (BCrypt), đã xác minh trong dữ liệu. `Demo-Accounts -Check`: chưa có bảng `app.user_accounts` (cần quyền quản trị); trên bản sao 2.930 người dùng hợp lệ (2.906 SV, 24 GV).
7. **Ảnh và thời gian:** `D:\DLU-LMS\RealData\screens\gon\01..10-*.png` (đã tự xem; ảnh GV ẩn danh "SV nn"). Thời gian mở màn: `Run-E2E.ps1` (chạm → `uiautomator dump` thấy nội dung), cận trên, độ phân giải ~2,3 s; bảng ở `BAO_CAO_TIEN_DO_LAN_2.md` 6.2.
8. **Dữ liệu trùng:** đã xóa `RealData\Data_11-2026\tu-repo-20261114` sau khi 20 tệp khớp SHA-256 và bản quiz đang dùng đã làm trống password/subnet (0/150 dòng).
9. **Blocker còn lại:** (a) tạo v2 và `app.user_accounts` trên 55432 cần owner gõ mật khẩu postgres hoặc có pgpass; (b) emulator từng đóng băng màn hình (đã có kiểm `SCREENSHOT_STALE`); (c) thời gian đo là cận trên, chưa có số đo trên điện thoại.
10. **Cần điện thoại/người:** đo trên điện thoại thật; Vương thử 6 việc phía sinh viên, Luật phía giảng viên (chưa làm, không có kết quả).
11. **Lệnh đã kiểm chứng để mở lại demo:**
    `cd D:\DLU-LMS-Group; .\tools\Start-Demo.ps1 -Database real`
    `$env:DLU_TEST_PASSWORD = Read-Host 'Mật khẩu thử'; .\tools\Run-E2E.ps1 -RunLabel kiem-tra` (tùy chọn)
    `.\tools\Stop-Demo.ps1 -KeepPostgres`
12. **Trạng thái khi dừng:** PostgreSQL chính 55432 đang chạy; backend, máy ảo, daemon Gradle/Kotlin và cụm sao chép đã tắt.
