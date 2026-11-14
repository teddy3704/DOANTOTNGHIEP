# Báo cáo hoàn thiện cho buổi Thứ Ba 17/11 (cập nhật 14/11 chiều) — HOÀN THÀNH MỘT PHẦN

1. **Lỗi đã sửa / việc đã làm (commit cục bộ, không push):** 71094c9 tài khoản thử cho mọi người dùng hợp lệ (tệp local, DEMO_MODE, DB kiểm lại mỗi lần đăng nhập) + DbCheck chặt cho runner; 36123a9 runner e2e-3 đối chiếu độc lập; 4d4a9a5 bỏ định danh thật khỏi Git; 97444c0 bước gỡ blocker quản trị; 286c78c sửa "1 khóa Xanh" → "học phần" + quét thuật ngữ cả model; trước đó (14/11 sáng–trưa) e3c4953, 17ae431, abc0aed.
2. **Gate:** backend 393 lượt (392 đạt, 0 không đạt, 1 bỏ qua); Flutter 430/430 bản gọn + 430/430 bản đầy đủ, analyze sạch; Test-DbCheck 10/10; độ bao phủ màn GV 96,3%, SV 80,8%.
3. **3 lượt E2E nghiệm thu (APK 42d651ed, runner e2e-3 @286c78c, DB lms_mobile_group_real, DEMO_MODE bật, emulator-5554):** nt1 7/7, nt2 7/7, nt3 7/7 PASS, 0 chạm/gõ lại. Lượt hỏng giữ trong lịch sử (`BAO_CAO_KIEM_THU.md` mục 9).
4. **APK:** `D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk`, SHA-256 `42d651edd29b14d1f504cd10cb67e2147810885e9ea18a778311ef10b1d8b3c2`, build từ commit 286c78c (cây frontend sạch, ghi trong SHA256.txt).
5. **Bằng chứng:** `D:\DLU-LMS\RealData\e2e\nt1..3-14-11\result.json`, ảnh `D:\DLU-LMS\RealData\screens\gon\nt1..3-14-11\` (đã tự xem; ảnh GV ẩn danh); đăng nhập API `D:\DLU-LMS\RealData\verify-accounts-20261114-132259.json`.
6. **Tài khoản:** người dùng trong dữ liệu 2.996; hợp lệ 2.930 (2.906 SV, 24 GV); đã cấu hình 2.930 (còn thiếu 0); đã kiểm chứng đăng nhập: API 2.930/2.930, giao diện 4 tài khoản (2 của kịch bản, 2 ngoài AUTH_REAL). Không cấp: 52 SV không có MSSV 7 chữ số hợp lệ, 14 người không có vai trò SV/GV. 4 tài khoản AUTH_REAL vẫn dùng được khi tắt DEMO_MODE.
7. **Database:** ứng dụng dùng `lms_mobile_group_real`. **v2 chưa bật** (chỉ có trên bản sao: 19/19 học kỳ khớp).
8. **BLOCKED: thiếu credential quản trị PostgreSQL** cho thao tác tạo `lms_mobile_group_real_v2` và bảng `app.user_accounts` trên cụm 55432. Bước tối thiểu: owner chạy `.\tools\Set-PgAdminCredential.ps1` (gõ mật khẩu postgres một lần vào ô ẩn); rồi `.\tools\Complete-AdminSteps.ps1 -NonInteractive`.
9. **Hạn chế khác:** thời gian mở màn là cận trên (độ phân giải ~2,3 s, không phải thời gian API); E2E điểm cần đạt chỉ gặp trường hợp chưa có bài chấm; lịch sử Git cũ còn định danh thật (không viết lại).
10. **6 việc của người dùng (15/11, máy ảo, agent bấm qua giao diện thật):** 21 ĐẠT, 0 KHÔNG ĐẠT, 3 KHÔNG ÁP DỤNG trên 5 SV + 2 GV;
    số bấm = thiết kế (0/2/3/1, GV 0/2); điểm cần đạt có bài đã chấm đã kiểm (45,8%, tính lại 45,85%). Chi tiết:
    `BAO_CAO_CAI_TIEN_HOI_DONG.md`. Điện thoại thật: owner quyết định 15/11 là không bắt buộc; chưa có người mới tự thử.
11. **Lệnh đã kiểm chứng:**
    `cd D:\DLU-LMS-Group; $env:DEMO_MODE='on'; .\tools\Start-Demo.ps1 -Database real`
    `$env:DLU_TEST_PASSWORD = Read-Host 'Mật khẩu thử'; .\tools\Run-E2E.ps1 -RunLabel kiem-tra -Screens`
    `.\tools\Demo-Accounts.ps1 -Check; .\tools\Verify-DemoAccounts.ps1; .\tools\Stop-Demo.ps1 -KeepPostgres`
12. **Trạng thái khi dừng:** PostgreSQL 55432 chạy; backend, máy ảo, daemon build, cụm sao chép đã tắt; tài khoản thử giữ nguyên.
