# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-13 11:38 (+07) · Branch update-bao-ve (cây mã = codex/group-stack-takeover + PHONE 13/11) · Writer: Claude Code
Nguồn việc: PHONE HOÀN THIỆN 13/11 (owner): demo 14:00 trên điện thoại của Vương, chiếu bằng scrcpy. Không push.
Luật: dữ liệu cá nhân thật (không commit/không copy vào docs/log/fixture/APK/HANDOFF); không đọc/gõ mật khẩu
(người demo tự gõ); không sửa demo/dev; không gọi lms.dlu.edu.vn; không import; không đổi cài đặt điện thoại qua adb.

## Trạng thái
- KHÓA CODE LẠI từ 11:38 13/11 (không sửa code, không build, không đổi cấu hình). Đợt mở khóa đến 12:30 đã xong 3 việc (a) lỗi giao diện điện thoại, (b) Back/← ở màn gốc mất phiên,
  (c) Start-Demo dừng vì stderr adb. Cả 3 đã sửa và commit cục bộ:
  50d9b8a (a) biểu đồ tiến độ GV: khe ≥ 64 dp/khóa, cuộn ngang, nhãn không đè;
  9b33858 (b) PopScope ở StudentMainScreen/TeacherMainScreen: Back/← về Trang chủ, ở Trang chủ không làm gì;
  690a1be, 1935fae (c) Start-Demo: adb chạy qua Invoke-Adb (Continue, bỏ stderr); -PhysicalDevice ra SẴN SÀNG (PS 5.1).
- Test: flutter analyze sạch; flutter test 348/348 (thêm test/phone_demo_fixes_test.dart, đỏ trên mã cũ). Backend không đổi (mvn không chạy lại).
- APK real mới: SHA-256 d33fc6680115ec72edeed18df4c25cc028363b7f751f3b0225d179a72641451c
  (D:\DLU-LMS\Artifacts\real\, SHA256.txt). Bản trước 80e646fc… ở Artifacts\real\prev-80e646fc\.
  Đã cài trên điện thoại R5CYA2GFBPA (SM-S936B, Android 17) và máy ảo emulator-5554 (đăng nhập 2212472).
  Máy ảo 11:30 không lên khi RAM trống ~1,7 GB (daemon Gradle/Kotlin sót lại); đã tắt daemon, khởi động nguội (-no-snapshot-load) thì lên ~60 s.
- scrcpy 5.0.1 (SHA-256 khớp GitHub) ở D:\DLU-LMS\tools\scrcpy\; D:\DLU-LMS\tools\Chieu-Dien-Thoai.cmd (CRLF) đã chạy, cửa sổ "Demo" mở.
- Ảnh chẩn đoán: D:\DLU-LMS\RealData\screens\phone\ (gv-01..08, sv-01..07, phone-110051 = lỗi biểu đồ).
- 2212496: có trong lms_mobile_group_real, AUTH_REAL có hash BCrypt, userId khớp; file bảng điểm đọc mỗi lần gọi
  (không cache, không cần khởi động lại backend); HK3 2023-2024 xếp giữa HK2 2023-2024 và HK1 2024-2025.
- Hạn chế nhỏ không sửa: tab thứ 5 ở chi tiết khóa nằm ngoài mép phải 384 dp, vuốt dải tab.

## Kiểm sau khi cài (11:30–11:38)
- 2212496: GPA 2,31 / 6,46 / 135 TC; HK3 2023-2024 đúng thứ tự; Rèn luyện TB 75,5; Mô phỏng GPA chạy.
- Back/← ở màn gốc: SV 6/6 giữ phiên, GV (danh sách khóa) giữ phiên. Biểu đồ GV: nhãn rõ, vuốt ngang
  (ảnh RealData\screens\phone\sau-sua\). Không màn nào còn đang tải sau ~2,5 s chờ mỗi bước.
- Start-Demo -PhysicalDevice (PS 5.1): 8/8, Kết luận SẴN SÀNG. Chieu-Dien-Thoai.cmd: cửa sổ Demo mở; owner xác nhận bấm chuột.

NEXT_ACTION: điện thoại đăng nhập lại 2212472 (người demo), để Trang chủ; 13:30 theo DEMO_DAY_REAL.md §1b. Không sửa code.
NEXT_ACTION_IS_MUTATING: no (chỉ chạm/chụp trên app).

## DO_NOT_REPEAT
- Không làm lại REAL-DATA-1/2, không import lại, không chép dữ liệu vào repo, không chạy shift_demo_dates lên real. CẤM push.
- Không ghi đè D:\DLU-LMS\RealData\portal\*_bangdiem.csv / _renluyen.csv (2212472, 2212496).
- Nhắc riêng / "Nhắc N SV" chỉ bấm Hủy; không tạo ghi chú/dữ liệu cho sinh viên thật.
- Không quay video. Không đổi cài đặt điện thoại qua adb.
