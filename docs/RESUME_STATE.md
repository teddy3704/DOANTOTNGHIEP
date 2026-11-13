# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-13 11:25 (+07) · Branch update-bao-ve (cây mã = codex/group-stack-takeover + PHONE 13/11) · Writer: Claude Code
Nguồn việc: PHONE HOÀN THIỆN 13/11 (owner): demo 14:00 trên điện thoại của Vương, chiếu bằng scrcpy. Không push.
Luật: dữ liệu cá nhân thật (không commit/không copy vào docs/log/fixture/APK/HANDOFF); không đọc/gõ mật khẩu
(người demo tự gõ); không sửa demo/dev; không gọi lms.dlu.edu.vn; không import; không đổi cài đặt điện thoại qua adb.

## Trạng thái
- Mở khóa code có giới hạn đến 12:30 cho 3 việc (a) lỗi giao diện điện thoại, (b) Back/← ở màn gốc mất phiên,
  (c) Start-Demo dừng vì stderr adb. Cả 3 đã sửa và commit cục bộ:
  50d9b8a (a) biểu đồ tiến độ GV: khe ≥ 64 dp/khóa, cuộn ngang, nhãn không đè;
  9b33858 (b) PopScope ở StudentMainScreen/TeacherMainScreen: Back/← về Trang chủ, ở Trang chủ không làm gì;
  690a1be, 1935fae (c) Start-Demo: adb chạy qua Invoke-Adb (Continue, bỏ stderr); -PhysicalDevice ra SẴN SÀNG (PS 5.1).
- Test: flutter analyze sạch; flutter test 348/348 (thêm test/phone_demo_fixes_test.dart, đỏ trên mã cũ). Backend không đổi (mvn không chạy lại).
- APK real mới: SHA-256 d33fc6680115ec72edeed18df4c25cc028363b7f751f3b0225d179a72641451c
  (D:\DLU-LMS\Artifacts\real\, SHA256.txt). Bản trước 80e646fc… ở Artifacts\real\prev-80e646fc\.
  Đã cài trên điện thoại R5CYA2GFBPA (SM-S936B, Android 17). Máy ảo: đang cài qua Start-Demo.
- scrcpy 5.0.1 (SHA-256 khớp GitHub) ở D:\DLU-LMS\tools\scrcpy\; D:\DLU-LMS\tools\Chieu-Dien-Thoai.cmd (CRLF) đã chạy, cửa sổ "Demo" mở.
- Ảnh chẩn đoán: D:\DLU-LMS\RealData\screens\phone\ (gv-01..08, sv-01..07, phone-110051 = lỗi biểu đồ).
- 2212496: có trong lms_mobile_group_real, AUTH_REAL có hash BCrypt, userId khớp; file bảng điểm đọc mỗi lần gọi
  (không cache, không cần khởi động lại backend); HK3 2023-2024 xếp giữa HK2 2023-2024 và HK1 2024-2025.
- Hạn chế nhỏ không sửa: tab thứ 5 ở chi tiết khóa nằm ngoài mép phải 384 dp, vuốt dải tab.

## Còn lại (cần người cầm điện thoại)
- Vương đăng nhập 2212496: kiểm GPA 2,31 / 6,46 / 135 TC, Rèn luyện TB 75,5, Mô phỏng GPA.
- Bấm thử Back/← ở màn gốc trên bản mới; chụp lại vào RealData\screens\phone\sau-sua\.
- Kết thúc: điện thoại và máy ảo đăng nhập 2212472 ở Trang chủ. KHÓA CODE lại ngay sau đó.

NEXT_ACTION: kiểm trên điện thoại sau khi Vương đăng nhập; sau đó khóa code.
NEXT_ACTION_IS_MUTATING: no (chỉ chạm/chụp trên app).

## DO_NOT_REPEAT
- Không làm lại REAL-DATA-1/2, không import lại, không chép dữ liệu vào repo, không chạy shift_demo_dates lên real. CẤM push.
- Không ghi đè D:\DLU-LMS\RealData\portal\*_bangdiem.csv / _renluyen.csv (2212472, 2212496).
- Nhắc riêng / "Nhắc N SV" chỉ bấm Hủy; không tạo ghi chú/dữ liệu cho sinh viên thật.
- Không quay video. Không đổi cài đặt điện thoại qua adb.
