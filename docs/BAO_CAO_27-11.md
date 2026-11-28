# Báo cáo 27/11 — bổ sung dữ liệu xuất LMS ngày 12/11/2026 (CSDL v4)

Branch `tinh-gon-sau-bao-ve`, HEAD `1902bf4` (4 commit đợt 23–25/11 đã có ở máy và trên nhánh GitHub `tinh-gon-25-11`; thay đổi 27/11 **chưa commit**).
Tài liệu này không chứa số liệu tổng hợp từ dữ liệu của Trường: các số đó ở `D:\DLU-LMS\RealData\bao-cao-27-11\` (ngoài repo):
`KIEM_KE_DU_LIEU_27-11.md`, `SO_LIEU_BAO_CAO_27-11.md`, các CSV cho biểu đồ.

## 1. Đã làm

| Hạng mục | Thay đổi |
|---|---|
| Kiểm kê (A) | `tools/import_27_11/inventory.py` (chỉ đọc, chỉ số đếm/kiểu dữ liệu); đối chiếu v3: `database/audit/2026-11-27_v4_crosscheck.sql` |
| CSDL v4 (B) | `lms_mobile_group_real_v4` tạo bằng `pg_dump`/`pg_restore` từ v3 (v3 không đổi); quyền CONNECT như v3. Schema `moodle_ext` (`database/migrations/2026-11-27_moodle_ext.sql`, `_exclusion_and_activity.sql`, `_rollback.sql`): chỉ cột được phép (không email, idnumber, ip, nội dung thông báo, questiontext…). Nạp: `tools/import_27_11/import_v4.py` (biến môi trường, xóa rồi nạp trong một giao dịch, tệp trung gian xóa sau khi nạp, báo cáo chỉ số đếm). `tools/Start-LocalBackend.ps1 -Database real_v4`; v3 chạy như cũ |
| Mốc thời gian | Dự án dùng giờ thực (`Clock.system`, `CURRENT_TIMESTAMP`). Chỉ số từ nhật ký dùng **thời điểm xuất dữ liệu** (`moodle_ext.reference_time`), vì nhật ký dừng ở ngày xuất: tính theo giờ thực sẽ coi mọi SV là "không vào". Giao diện ghi "Tính đến ngày xuất dữ liệu 12/11/2026" |
| C1 lặp chữ "Vì sao ở mức này" | Backend `RiskImprovement` thêm trường `action`; `improvementFact` dùng `action`, vẫn cắt được câu cũ (" thì điểm") và câu 23/11 (" thì sẽ chuyển lên mức"). Test: `improvement_fact_test.dart`, `RiskImprovementTest` |
| C2 loại tài khoản thử | `moodle_ext.excluded_users` (2 cohort + deleted/suspended) dùng chung; trên v4 `derived.class_roster` bỏ các tài khoản này (một chỗ, mọi màn lớp/Cần hỗ trợ/so sánh/điểm danh dùng). Ghi danh dùng cho mức rủi ro và backtest không có tài khoản bị loại → backtest không đổi |
| C3 hoạt động LMS | View `moodle_ext.student_course_activity`, `student_course_weekly`; `LmsActivityRepository/Service/Controller` (3 endpoint, PathIdentity + kiểm lớp/danh sách lớp); app: `StudentLmsActivityLine` (chi tiết học phần), `TeacherLmsActivityCard` (hồ sơ SV, biểu đồ tuần, chip nhóm), `ClassLmsActivityLine` (chi tiết lớp). Chỉ số tham khảo, không vào RiskScore; không có dữ liệu → "Chưa có dữ liệu truy cập"; máy chủ v3 → không hiện |
| C5 nhóm | Danh sách lớp nhóm theo `lmsgroup` (một nhóm / "Nhiều nhóm" / "Chưa vào nhóm"); app thêm lựa chọn "Nhóm" khi học phần có nhóm; không dùng groupings |
| C7 dự báo điểm | Điều kiện bảo vệ: học phần không phải Natural/aggregateonlygraded = 1/không drop-keep → NO_DATA + lý do (chỉ khi có `moodle_ext`). Test `ForecastAggregationGuardTest`, `forecast_no_data_reason_test.dart` |
| Kiểm thử | `LmsActivityV4IT` (quyền, mốc, loại trừ, nhóm); `lms_activity_test.dart`; E2E `tools/e2e/Scenarios-27-11.ps1` (S5 C1, S6 C3 SV, G10 C3+C5 GV); `Run-Faults.ps1` nhận tên CSDL qua `DLU_E2E_DBNAME` |
| Quyền riêng tư | `tools/privacy/scan_names.py` (nạp họ tên/email vào bộ nhớ, chỉ in đường dẫn + số lần, tùy chọn số dòng); `tools/e2e/Shots-Report.ps1` (ảnh 390 dp, GV ở chế độ trình chiếu, lưu văn bản hiển thị để quét) |

## 2. Không làm và lý do

| Hạng mục | Lý do |
|---|---|
| C6 họ tên | Không xác minh được thứ tự ghép họ tên trên tài khoản của chủ dự án (cả hai thứ tự đều không khớp, kể cả bỏ dấu) → theo quy tắc "không đoán", không hiển thị họ tên, không thêm cờ. Chủ dự án tự kiểm rồi quyết định |
| C4 điểm danh LMS | Nhật ký không có trạng thái có mặt/vắng; đặt cạnh điểm danh trên ứng dụng dễ hiểu nhầm → chỉ số liệu |
| C10 câu hỏi | Không đạt ngưỡng khớp quiz_attempts của cổng (số đo trong KIEM_KE), không có question_attempt_steps → chỉ số liệu |
| Groupings, sessions | Không thuộc CNTT / là phiên đăng nhập → chỉ thống kê |
| Quy tắc suy MSSV | Đã kiểm (tất định, không trùng) nhưng chỉ đề xuất — chờ duyệt |
| Chạy lại backtest | Tập ghi danh của backtest không có tài khoản bị loại (0 dòng) → số không đổi; bản chạy cần cụm 55432 + mật khẩu chủ dự án |

## 3. Kết quả kiểm thử

flutter analyze sạch; flutter test 544/544 (bản gọn) và 544/544 (bản đầy đủ) — trước 530. mvn test 442/0/1 (trước 432/0/1); TeachingScopeV3IT 9/9
(v3); LmsActivityV4IT 6/6 (v4). E2E `v4-27-11` trên APK 1.2.1+13: 19/20, G10 hỏng do runner (biến `$api` đè `$Api`; chờ thẻ tải) — đã sửa, chạy lại
PASS. Lỗi giả lập D1–D5 PASS (D1 chạy lại vì bước dọn của runner ghi cứng CSDL v3). Ảnh báo cáo: 17 ảnh, 0 họ tên/email, 0 MSSV khác chủ tài khoản.

ANR lúc chụp ảnh thuộc cửa sổ hệ thống "Select input method" (không phải app; app 0,9% CPU) — có thể do chuỗi phím của runner; đã khởi động lại emulator.

## 4. Bản cài

APK `D:\DLU-LMS\Artifacts\real\dlu-lms-group-v4a-29DDB73E.apk`, 1.2.1+13 (debug, `LOCAL_DEVELOPMENT`, API 127.0.0.1:8081, khóa ký như v3n),
SHA-256 `29DDB73E7D29926AC9D1B737B4978C190323F243C4E513F177CCD22E0AE8B25A`; đang cài trên emulator-5554 (SHA trên máy khớp). Bản v3n giữ nguyên.

## 5. Quét quyền riêng tư — còn 7 lần khớp trong repo (APK, log: 0)

- 4 lần: câu ghi nguồn "Dữ liệu đào tạo lấy từ API Portal … do thầy Nguyễn Trọng Hiếu cung cấp" (`PortalSourcesService.java` + bản jacoco, `FEATURES_V3.md`,
  `V3_PORTAL_ADDENDUM.md`) — câu chữ do chủ dự án yêu cầu từ đợt V3. **Chủ dự án quyết định**: thêm vào danh sách được phép hay đổi cách ghi.
- 3 lần: tên tài khoản demo trong `database/lms_mobile_learning_backup.sql` và `DEMO_SCRIPT.md` (dữ liệu demo bịa, trùng ngẫu nhiên tên người dùng thật);
  không sửa (quy tắc không đụng demo).
- Tên bịa trong test trùng ngẫu nhiên tên thật đã đổi sang tên rõ ràng là giả (`Bịa Văn Ánh`, `Bia Van Mau`, `Giang Vien Mau`).

## 6. NOT_RUN

Điện thoại thật; khóa ký phát hành; chế độ tối (tài khoản thử chọn "Sáng" trong app); xếp hạng cùng một môn có mã trên giao diện (dữ liệu không có môn
có mã nào đủ 2 lớp có số liệu); ảnh "xử lý xung đột" ở chế độ trình chiếu (chỉ có ảnh E2E có MSSV, không dùng cho báo cáo); C6 ở cả hai trạng thái cờ
(C6 dừng); backtest chạy lại (không cần, xem mục 2); OCR (máy không có công cụ OCR — kiểm bằng văn bản hiển thị của cây giao diện).

## 7. Bảng nên xin thêm (chủ dự án quyết định)

| Bảng | Giúp được gì |
|---|---|
| mdl_attendance, _sessions, _log, _statuses | Tỷ lệ chuyên cần thật (có mặt/vắng/trễ), thay cho "số lần tự điểm danh" |
| mdl_user_lastaccess | Lần vào học phần gần nhất cho cả các học kỳ trước |
| mdl_groupings_groups, mdl_groups đầy đủ | Nhóm theo grouping; nhóm của mọi học phần |
| mdl_question_attempt_steps | Điểm từng câu → phân tích câu hỏi |
| Nhật ký các học kỳ đã kết thúc | Đánh giá khả năng dự báo của chỉ số truy cập (cần kết quả cuối kỳ) |
| Bảng ID LMS → MSSV, MSSV → khóa/ngành/lớp sinh hoạt | Nhóm đúng khóa/ngành; thay cho quy tắc suy MSSV |

## 8. Tệp thay đổi chờ duyệt (27/11)

Sửa: backend `ForecastRepository`, `SchemaFeatures`, `TeachingRepository`, `GradeForecastService`, `RiskImprovement`, `TeachingClassService`; test
`PortalFixtures`, `StudentPortalServiceTest`, `RiskImprovementTest`, `SearchServiceTest`, `TeacherForecastTest`; frontend `grade_forecast.dart`,
`learning_health.dart`, `teaching.dart`, `teacher_classes_gon.dart`, `grade_forecast_screen.dart`, `student_course_detail_screen.dart`,
`teacher_monitoring_screens.dart`, `api_service.dart`, `why_level.dart`, `pubspec.yaml` (1.2.1+13), `teacher_reminder_notifications_test.dart`;
tools `Run-E2E-V3.ps1`, `Start-LocalBackend.ps1`, `e2e/Run-Faults.ps1`.

Mới: backend `LmsActivityController`, `LmsActivityRepository`, `LmsActivityService`, `LmsActivityV4IT`, `ForecastAggregationGuardTest`; database
`migrations/2026-11-27_moodle_ext.sql`, `_moodle_ext_rollback.sql`, `_exclusion_and_activity.sql`, `audit/2026-11-27_v4_crosscheck.sql`,
`audit/2026-11-27_report_figures.sql`; tools `import_27_11/charts_svg.py` (vẽ hình báo cáo từ CSV tổng hợp, kết quả ngoài repo); frontend `models/lms_activity.dart`, `widgets/lms_activity_widgets.dart`, test `lms_activity_test.dart`,
`improvement_fact_test.dart`, `forecast_no_data_reason_test.dart`; tools `import_27_11/` (inventory, import_v4, gates, csv_stats, mssv_rule_check),
`privacy/scan_names.py`, `e2e/Scenarios-27-11.ps1`, `e2e/Shots-Report.ps1`; docs `BAO_CAO_27-11.md`.

Dọn dẹp: dữ liệu thử trên v4 (buổi điểm danh thử, mục kế hoạch/mục tiêu thử) = 0; tệp tài khoản thử v4 đã xóa; backend v4 chạy với DEMO_MODE tắt.
