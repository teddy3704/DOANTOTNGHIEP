# Hướng dẫn dự phòng cho buổi bảo vệ (28/11/2026)

Tài liệu này không có số liệu hay dữ liệu cá nhân. Kịch bản trình diễn và câu trả lời phản biện (có số liệu) nằm ở
`D:\DLU-LMS\RealData\bao-cao-27-11\KICH_BAN_TRINH_DIEN_28-11.md`, ngoài repo.

## 1. Khởi động và kiểm tra (một lệnh mỗi việc)

| Việc | Lệnh | Kết quả mong đợi |
|---|---|---|
| Bật cả chuỗi | `tools\Start-Demo.ps1` | PG 55499 tách rời; backend real_v4 với đăng nhập bằng tài khoản thật (MSSV / tên đăng nhập LMS), màn giảng viên hiện MSSV thật hay "SV nn" theo công tắc "Chế độ trình chiếu" trong app (Tài khoản); emulator; `adb reverse 8081`; cài bản `dlu-lms-group-defense.apk` nếu SHA trên máy khác |
| Kiểm tra sức khỏe | `tools\Test-DemoHealth.ps1` | Từng thành phần ĐẠT; dòng cuối "KẾT LUẬN: ĐẠT"; mã thoát 0 |
| Tắt | `tools\Stop-Demo.ps1` | PG dừng bằng `pg_ctl stop -m fast` (không đóng cửa sổ chứa PG) |

Từ 01/12 backend không ép ẩn danh: tắt "Chế độ trình chiếu" = MSSV thật trong CSDL, bật = "SV 01", "SV 02"…. Muốn ép ẩn danh bất kể công tắc: `tools\Start-Demo.ps1 -ForceAnonymize`.

## 2. Phương án dự phòng

| Sự cố | Cách xử lý | Thời gian |
|---|---|---|
| Backend không lên hoặc Test-DemoHealth báo backend KHÔNG ĐẠT | Chuyển sang video ở `D:\DLU-LMS\RealData\video-bao-ve\` (đúng thứ tự kịch bản), vừa phát vừa nói theo kịch bản | dưới 30 giây |
| Emulator treo hoặc ANR | Đóng cửa sổ emulator, chạy lại `tools\Start-Demo.ps1` (dùng lại PG và backend đang chạy). Trong lúc chờ (khoảng 1–2 phút) phát video | 1–2 phút |
| Ứng dụng trên máy sai bản | `adb install -r -t D:\DLU-LMS\Artifacts\real\dlu-lms-group-defense.apk`, rồi chạy `Test-DemoHealth.ps1` | 1 phút |
| Bản mới lỗi | Bản cũ đã kiểm: `D:\DLU-LMS\Artifacts\real\dlu-lms-group-v4a-29DDB73E.apk` (1.2.1+13). Mức cảnh báo vẫn đúng vì máy chủ tính, nhưng bản này chưa có dòng "Số liệu tính đến …", và các chữ "quá hạn N ngày" / "còn N ngày" tính theo giờ thực của máy | 1 phút |
| CSDL v4 hỏng | Khôi phục vào một CSDL MỚI, không ghi đè: `createdb -h 127.0.0.1 -p 55499 -U postgres <tên mới>`, rồi `pg_restore -h 127.0.0.1 -p 55499 -U postgres -d <tên mới> D:\DLU-LMS\RealData\backups\lms_mobile_group_real_v4-<giờ>.dump`, rồi trỏ backend sang tên đó. Không làm việc này giữa buổi: dùng video | ngoài buổi |
| Mất điện hoặc máy khởi động lại | PG 55499 tự phục hồi khi bật lại (đã gặp 24/11 và 28/11). Chạy lại `Start-Demo.ps1` | 3–5 phút |

## 3. Những thứ không làm khi trình chiếu

- Không bấm "Gửi nhắc riêng", "Nhắc N SV" hay "Xuất CSV".
- Không mở màn có dữ liệu của sinh viên khác khi chưa bật "Chế độ trình chiếu" (nếu không muốn lộ MSSV trên màn chiếu).
- Toàn bộ buổi trình diễn dùng dữ liệu thật (real_v4) và tài khoản thật, không dùng CSDL demo.

## 4. Tài khoản đăng nhập (dữ liệu thật)

Đăng nhập bằng MSSV (sinh viên) hoặc tên đăng nhập LMS (giảng viên) của người dùng có trong dữ liệu thật, với mật khẩu dùng chung của nhóm
(`.local\test-password.txt`, ngoài Git). Tài khoản nằm trong bảng `app.user_accounts` của real_v4.

| Việc | Lệnh (PowerShell 7, tại thư mục repo) |
|---|---|
| Tạo tài khoản trước buổi (bỏ `-Logins` = mọi người dùng hợp lệ của dữ liệu; 29/11 đã mở 2.930: 2.906 SV, 24 GV) | `$env:DEMO_MODE='on'; $env:DEMO_PASSWORD_POLICY='local-test'; $env:DLU_TEST_PASSWORD=(Get-Content -Raw .local\test-password.txt).Trim(); .\tools\Demo-Accounts.ps1 -Init [-Logins <MSSV>,<tên GV>]` |
| Kiểm số tài khoản | `.\tools\Demo-Accounts.ps1 -Check` |
| Thu hồi sau buổi | `.\tools\Demo-Accounts.ps1 -Revoke` rồi khởi động lại backend |

## 5. Bằng chứng đã chạy (29/11/2026, trên real_v4 + tài khoản thật)

| Việc | Kết quả |
|---|---|
| Kiểm tra sức khỏe | 7/7 ĐẠT |
| E2E trên emulator (lượt `v4b-29-11i`) | 18/18 ĐẠT, gồm S7 và G11 |
| Lỗi có kiểm soát D1–D5 + D3b (lượt `faults-v4b-29-11c`) | 6/6 ĐẠT |
| Video dự phòng | `D:\DLU-LMS\RealData\video-bao-ve\` (`phan-1-sinh-vien.mp4`; `phan-2-giang-vien.mp4` ở chế độ trình chiếu), bấm giờ `bam-gio.csv`: phần sinh viên khoảng 1 phút 40 giây, phần giảng viên khoảng 45 giây |
| Dữ liệu điểm danh thử còn lại | 0 |

Chạy lại E2E: backend phải hiện MSSV (`Start-Demo.ps1 -AttendanceTestData`, tắt "Chế độ trình chiếu"; E2E tự tắt công tắc này) vì kịch bản đối chiếu
dòng trên màn với API theo MSSV; xong thì dọn bằng `tools\Remove-AttendanceTestData.ps1 -Apply` và bật lại `Start-Demo.ps1`.

## 6. Bản cài 1.2.3+15 (01/12/2026)

- Thay đổi: ở màn Phân tích của học phần (giảng viên), "Lịch sử vào học theo tuần" và "Dự báo qua môn" mặc định ẩn danh sách sinh viên;
  bấm "Xem lịch sử vào học của N sinh viên" / "Xem cả N sinh viên" (hoặc chạm một nhóm dự báo) mới hiện, có nút "Thu gọn".
- `D:\DLU-LMS\Artifacts\real\dlu-lms-group-defense.apk` = `dlu-lms-group-v4c-A330B95C.apk` (SHA-256 A330B95C92AB…), đã cài trên điện thoại thật.
- Kiểm: flutter analyze sạch; flutter test 554/554 ở cả hai chế độ; kiểm tay trên điện thoại (mở/thu gọn, ẩn danh). E2E trên emulator CHƯA chạy lại cho bản này.
- Bản trước đã qua E2E 18/18: `dlu-lms-group-v4b-6750987B.apk` (1.2.2+14), dùng nếu bản mới có vấn đề: `adb install -r -d -t <tệp>`.
- Điện thoại thật: `tools\Start-Demo.ps1 -PhysicalDevice`.

## 7. Bản cài 1.2.4+16 (01/12/2026)

- Thay đổi: hồ sơ sinh viên phía giảng viên › Hoạt động trên LMS › biểu đồ "Hoạt động theo tuần": chạm một cột → bảng 7 ngày của tuần
  (ngày nào vào học, số thao tác, giờ đầu–cuối; ngày sau mốc dữ liệu ghi "Sau ngày xuất dữ liệu"). Máy chủ trả thêm `daily`
  (chỉ cho giảng viên), cùng nguồn nhật ký với biểu đồ tuần.
- Kiểm: mvn 453/0/1 (gồm IT v4: tổng theo ngày = tổng theo tuần); flutter analyze sạch; flutter test 555/555 cả hai chế độ.
  E2E trên emulator CHƯA chạy lại cho bản này.
- `dlu-lms-group-defense.apk` = `dlu-lms-group-v4d-20DDD5A3.apk`; đã cài trên điện thoại thật. Bản trước: v4c (1.2.3), v4b (1.2.2, đã qua E2E).
