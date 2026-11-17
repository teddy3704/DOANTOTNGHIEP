# Thay đổi so với lần báo cáo trước (13/11 → 17/11)

Mốc so sánh: commit `dd12bf5` (13/11 12:53, "code locked", bản mang đi báo cáo 13/11). Hiện tại: nhánh `tinh-gon-sau-bao-ve`,
commit `82ff6ff` (17/11: bỏ băng chữ "Chế độ thử nghiệm cho hội đồng" ở màn Đăng nhập) và commit tài liệu sau đó. Từ mốc: 39 commit, 139 tệp, +12.034 / −249 dòng (`git diff --shortstat dd12bf5 HEAD`).
Chỉ ghi điều có bằng chứng. Không có dữ liệu cá nhân; SV-A, GV-A là bí danh.

## 1. Góp ý của hội đồng 13/11 → đã làm gì → bằng chứng

| Góp ý | Đã làm gì | Bằng chứng |
|---|---|---|
| Quá nhiều chức năng | Công tắc `APP_MODE`, mặc định **bản gọn**: SV 4 tab (Tổng quan, Điểm cần đạt, GPA dự kiến, Cá nhân), GV Cần hỗ trợ, Dự báo qua môn, Lớp cố vấn (chỉ cố vấn). Chức năng phụ chuyển vào Cá nhân, không xóa code | `fee98c8`, `8c5da47`; `frontend/lib/core/app_features.dart`; `test/gon_mode_test.dart` |
| Chưa rõ khác Moodle | Bảng "Việc / LMS hoặc Portal đã làm / Ứng dụng làm thêm"; mỗi màn chính có câu hỏi + dòng ⓘ "Khác LMS"; 3 trang giới thiệu lần đầu | `5b894bd` `docs/DIEM_MOI_SO_VOI_MOODLE.md`; `8c5da47`, `fc8b1ed` |
| Phân tích lớp của giảng viên (17/11, owner: không để ẩn) | Tab **Phân tích** trong bản gọn: lớp chia theo mức Đỏ/Vàng/Xanh (chạm để xem sinh viên), tiến độ và điểm trung bình có đơn vị, bài nộp/quá hạn (chạm để xem em quá hạn), hoạt động ít người làm, so với tuần trước, bài kiểm tra; nút mở biểu đồ chi tiết cũ | `lib/screens/gon/teacher_analytics_gon.dart`; `test/teacher_analytics_gon_test.dart` (5) |
| Đào sâu chức năng làm tốt | "Vì sao ở mức này" (dấu hiệu, giá trị, điểm cộng, ngưỡng từ máy chủ), "Làm gì để lên mức tốt hơn" (tính bằng RiskScore); "Cách tính" cho Điểm cần đạt/GPA; dự báo dùng **trọng số Moodle**; GPA dự kiến theo cách Portal tính (F không vào mẫu số); đánh giá độ chính xác trên dữ liệu thật | `b6dc19f`, `8ddf605`, `4946bdf`, `cfdeb7e`; `docs/DANH_GIA_DO_CHINH_XAC.md` |
| Cách ghi "ca kiểm thử" | Tách **trường hợp kiểm thử** (đầu vào, mong đợi, thực tế, tên test) và **lượt chạy**; 27 trường hợp tiêu biểu cho 3 điểm nổi bật; độ bao phủ; E2E trên máy ảo có đối chiếu độc lập; ghi cả lượt hỏng | `a3f8cc0`, `17ae431`, `36123a9`; `docs/BAO_CAO_KIEM_THU.md` |
| MSSV và tài khoản | GV thấy MSSV thay họ tên; "Chế độ trình chiếu"/`-ForceAnonymize` đổi thành "SV nn". Tài khoản thử (`DEMO_MODE`) cho 2.930/2.930 người dùng hợp lệ, SV đăng nhập bằng MSSV, GV bằng tên đăng nhập LMS; đăng nhập API kiểm 2.930/2.930. Bỏ định danh thật khỏi các tệp trong Git | `fee98c8`, `f3e90d0`, `71094c9`, `4d4a9a5`; `tools\Verify-DemoAccounts.ps1` |
| Đủ học phần theo học kỳ | API `/terms` ghép bảng điểm Portal với lớp LMS theo học kỳ; tab GPA dự kiến mở ra là học kỳ hiện tại, mỗi dòng có nhãn nguồn. 19/19 học kỳ của 2 bảng điểm thật khớp số học phần và tín chỉ. Khoa khác: đã nạp **trên bản sao** (v2), chưa bật trên cụm chính | `ce40a7e`, `facf10e`, `86e8d6c`; `StudentTermRealIT`, `StudentTermV2RealIT` |

## 2. Trước và sau

| Số liệu | Trước (13/11, `dd12bf5`) | Sau (17/11) | Bằng chứng |
|---|---|---|---|
| Tab sinh viên | 5 | 4 | `gon_mode_test.dart` |
| Tab giảng viên | 3 (chi tiết khóa thêm 5 tab) | 3 (Cần hỗ trợ, Dự báo qua môn, Phân tích), thêm Lớp cố vấn nếu là cố vấn | `gon_mode_test.dart`, `teacher_analytics_gon_test.dart` |
| Trang chủ sinh viên | khoảng 10 khối | 3 thẻ trước khi cuộn | `e3c4953` |
| Lớp `*Screen` còn lối vào (đếm tĩnh theo tham chiếu, cận trên) | 30 | 26: 3 điểm nổi bật trên tab chính, phần còn lại chỉ vào được qua Cá nhân › tiện ích | quét mã `frontend/lib` 17/11 |
| Số lần bấm, 6 việc chính | 1 / 4 / 6 / 1 (SV), 3 / 3 (GV) | 0 / 2 / 3 / 1, 0 / 2; đo trên máy ảo đúng bằng thiết kế (21 ĐẠT, 0 KHÔNG ĐẠT, 3 KHÔNG ÁP DỤNG) | `gon_mode_test.dart` "Số lần bấm"; `tools\Run-SixTasks.ps1` (15/11) |
| Lượt chạy backend | "327 ca" (thực chất là lượt chạy) | 393: 392 đạt, 0 không đạt, 1 bỏ qua | `mvn test` 17/11 (commit e6d973d) |
| Lượt chạy ứng dụng | 348 | 436/436 bản gọn, 436/436 bản đầy đủ; `flutter analyze` sạch | `flutter test` 17/11 ở commit 9ad3edf (sáng cùng ngày 430/430 ×2; −4 +3 test băng "thử nghiệm", +5 test tab Phân tích, +2 sửa test cũ không tính) |
| Trường hợp kiểm thử có đầu vào/mong đợi/thực tế | chưa có | 27 (cảnh báo 11, điểm cần đạt và GPA 9, dự báo 7) | `BAO_CAO_KIEM_THU.md` |
| E2E trên máy ảo | chưa có | 7 tình huống; 14/11: 3 lượt × 7/7 (APK 42d651ed); 17/11: lượt `bc-17-11` hỏng 0/7 vì mật khẩu thử trong phiên sai (401 ở bước đăng nhập, không phải lỗi ứng dụng), chưa chạy lại | `tools\Run-E2E.ps1` |
| Độ bao phủ dòng phần nổi bật | `LocalTranscriptService` 47,3%; màn bản gọn chưa có ở mốc (lúc mới tạo tối 13/11: GV 59,5%, SV 76,8%) | RiskScore 100%, RiskImprovement 100%, LearningHealthService 96,2%, GradeForecastService 97,3%, TeacherSupportService 99,1%, LocalTranscriptService 98,1%; màn GV 96,3%, màn SV 80,8% | JaCoCo, lcov (14/11) |
| Thời gian mở màn | 13/11: 0,6–2,9 s (chụp liên tục, sai số 0,5 s) | 14/11 (E2E, cận trên, độ phân giải ~2,3 s): đăng nhập SV → Tổng quan 5,7–6,5 s; chi tiết cảnh báo 2,4–2,6 s; Điểm cần đạt 4,7–6,2 s; GPA dự kiến 7,4–7,5 s; GV: Cần hỗ trợ 5,0–11,9 s, chi tiết SV 2,3 s, Nhắc riêng 4,6 s. 17/11 chưa đo lại được | 2 phương pháp khác nhau, không so trực tiếp |

## 3. Độ chính xác (`docs/DANH_GIA_DO_CHINH_XAC.md`)

- Cách làm: đặt mình ở mốc 1/3 và 1/2 thời lượng khóa, chỉ dùng dữ liệu có trước mốc đó, so với kết quả cuối khóa.
- **Tập CHÍNH:** 8 khóa có thi cuối kỳ trên LMS, 280 lượt SV, tỉ lệ không đạt chung 18,9%. Mốc 1/3: mức Đỏ **65,2%** không đạt
  (gấp 3,4 lần), mức Xanh 14,2%; cảnh báo sớm trung vị 10,7 tuần; nhóm "Chắc qua" 0/6 không đạt; nhóm "An toàn" 11,3%.
- **Tập MỞ RỘNG:** 91 khóa, 5.331 lượt; mức Đỏ 31% không đạt so với 23% chung.
- **Kiểm chứng:** trọng số Moodle khớp 99,82% (29.972/30.027); tín hiệu dựng lại bằng SQL lệch 0 trên 2.288 lượt; GPA khớp Portal 2/2.
- **Hạn chế:** chỉ bắt được khoảng 4–5 trên 10 em không đạt; tập CHÍNH dưới 300 lượt; bản xuất chỉ giữ trạng thái cuối của bài nộp
  và điểm; GPA chỉ kiểm trên 2 bảng điểm (của thành viên nhóm).

## 4. Đã xong, đang làm, chưa làm (so với nội dung đề tài)

- **Đã xong:** ứng dụng Android (Flutter) + máy chủ (Spring Boot, PostgreSQL) chạy trên bản xuất Moodle thật của Khoa CNTT;
  3 điểm nổi bật (cảnh báo sớm có lý do, điểm cần đạt + GPA dự kiến + học kỳ, hỗ trợ giảng viên + dự báo qua môn); bảo mật
  (JWT 1 giờ, 403 khi xem dữ liệu người khác, khóa tạm sau 5 lần sai); tài khoản thử; báo cáo kiểm thử và độ chính xác.
- **Chỉ mới thử trên MÁY ẢO**, chưa thử trên điện thoại thật: E2E 7 tình huống, 6 việc của người dùng, thời gian mở màn, ảnh.
- **Đang làm / bị chặn:** cơ sở dữ liệu v2 (học phần khoa khác) và bảng `app.user_accounts` trên cụm chính cần mật khẩu quản
  trị PostgreSQL (owner chạy `tools\Set-PgAdminCredential.ps1` một lần). Hiện dùng `lms_mobile_group_real` và tệp tài khoản local.
- **Chưa làm:** thử với người dùng mới (chỗ khựng lại, chữ khó hiểu); đo trên điện thoại thật; Portal trực tuyến (hiện đọc bảng
  điểm sinh viên tự nhập); đưa mã nguồn lên GitHub (repo đang **công khai** và lịch sử cũ còn định danh thật, xem báo cáo 17/11).

## 5. Câu hỏi xin ý kiến cô tối nay

1. Có được dùng tài khoản thử đăng nhập bằng MSSV thật (của thành viên nhóm) khi trình bày trước hội đồng không, hay bắt buộc
   bật Chế độ trình chiếu / dùng mã giả?
2. Có cần nạp thêm dữ liệu (học phần khoa khác lên cụm chính, bảng điểm Portal của nhiều sinh viên hơn để kiểm GPA) không?
3. Hướng cho báo cáo cuối kỳ: tập trung vào độ chính xác (mở rộng mẫu trên 300 lượt) hay thử với người dùng thật?
