> LỊCH SỬ (17/11). Hiện hành: docs/BAO_CAO_SAU_GOP_Y_20-11.md, docs/NGHIEM_THU_21-11.md.

# Chạy demo tối 17/11 (máy ảo, CSDL `lms_mobile_group_real`, APK `abc4608e…`, commit 9ad3edf)

1. Cắm sạc. Không khởi động lại Windows giữa buổi (máy đang chờ cập nhật: khởi động lại TRƯỚC buổi, rồi làm bước 2).
2. Máy tắt hoặc đã khởi động lại: mở PowerShell, `cd D:\DLU-LMS-Group; $env:DEMO_MODE='on'; .\tools\Start-Demo.ps1 -Database real`
   rồi chờ bảng "SẴN SÀNG?" ghi `APK : ABC4608E20F7 (= bản real)`, `/health UP`, `emulator-5554` (khoảng 3–5 phút).
3. Tài khoản: SV-A (MSSV của thành viên nhóm) và GV-A (tên đăng nhập trong `D:\DLU-LMS\RealData\kich-ban-demo-gon.txt`); mật khẩu thử tự gõ.
4. Sinh viên: Tổng quan → chạm thẻ cảnh báo cao nhất ("Vì sao", "Làm gì") → tab Điểm cần đạt → tab GPA dự kiến (học kỳ hiện tại,
   chọn B cho học phần Desktop, Xóa giả định) → Cá nhân › Đăng xuất.
5. Giảng viên: đăng nhập → Cá nhân/Tài khoản › bật **Chế độ trình chiếu** → Cần hỗ trợ → chạm một em mức Đỏ → Nhắc riêng → **Hủy**
   → tab Dự báo qua môn → tab Phân tích (chạm dòng mức Đỏ). Không bấm Gửi, Nhắc N SV hay Xuất CSV.
6. Màn trắng / ảnh đứng: `.\tools\Stop-Demo.ps1 -KeepPostgres` rồi chạy lại bước 2. Không dùng `-gpu swiftshader_indirect`.
7. Đăng nhập báo lỗi máy chủ: chạy lại bước 2 (dùng lại phần đang chạy, báo phần hỏng kèm "Cách xử lý").
8. Máy ảo không lên trong 5 phút: trình bày bằng ảnh `D:\DLU-LMS\RealData\screens\gon\nt1-14-11\` (01–10 theo đúng thứ tự trên; ảnh 14/11, các màn trong ứng dụng không đổi).
9. Kịch bản lời nói: `docs/KICH_BAN_DEMO_90_GIAY.md`. Tắt sau buổi: `.\tools\Stop-Demo.ps1`.
