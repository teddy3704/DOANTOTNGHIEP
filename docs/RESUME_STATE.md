# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-21 ~18:40 (+07) · Branch tinh-gon-sau-bao-ve · Writer: Claude Code
Nguồn việc: yêu cầu owner 21/11 (b) "kiểm tra, sửa lỗi, nâng cấp giao diện". **CHƯA COMMIT** (yêu cầu đợt này: không tự commit).
Tài liệu hiện hành: docs/BAO_CAO_NANG_CAP_21-11_B.md (lỗi → nguyên nhân → sửa → kiểm chứng, kết quả kiểm thử).

## DONE 21/11 (c) — chưa commit
- Kiểm kê chức năng: docs/KIEM_KE_CHUC_NANG_21-11.md; kiểm toán dữ liệu + danh mục xin cô: docs/KIEM_TOAN_DU_LIEU_21-11.md;
  báo cáo: docs/BAO_CAO_DOT_C_21-11.md.
- Khôi phục: Tìm kiếm SV/GV, Tiếp tục học, Kế hoạch hôm nay, Tổng quan lớp, bộ nhóm Khóa/Ngành (có lý do khi thiếu dữ liệu).
  Hoàn thiện: danh sách SV → hồ sơ; Dự báo theo lớp chung; lịch → học phần; đếm khi đang tải; câu chữ đúng nguồn.
  Bổ sung: màn Công cụ học tập + lối tắt Tổng quan; chi tiết lớp → Cần hỗ trợ/Dự báo của lớp. Cá nhân = tài khoản, cài đặt, trợ giúp.
- Gate: analyze sạch; flutter test 483/483 × 2; E2E APK 3D19D60B: c-final-e1 11/11 (+4 GV), e2 7/7, e3 7/7. Dữ liệu điểm danh thử: 0.
- APK D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3c-3D19D60B.apk (SHA-256 3D19D60B75A521EE853D4CFC2042EE2D47D9E74FF1BDA03C44F6B16617D7470D).

## DONE 21/11 (b) — chưa commit, có bằng chứng
- Phần dở của lượt trước (7 tệp: login, onboarding, portal_sources, course detail, task center, api_exception, screen_intro):
  giữ, sửa lỗi biên dịch (ThemeModeMenu), sửa nhãn "mô phỏng" bị đổi thành "tham khảo". Bản sao diff gốc:
  D:\DLU-LMS\Artifacts\wip\wip-21-11-before.diff.
- 21 lỗi/việc ở BAO_CAO_NANG_CAP_21-11_B mục 1 (việc không hạn, GPA theo khóa ổn định, tải lại GPA, setState trả Future ×5,
  MSSV roster, hai nguồn điểm danh, màn Điểm danh SV, Học vụ, Cá nhân theo nhóm, Học phần tìm/lọc, theme, runner E2E exit code).
- DB v3 (55499): migration `database/migrations/2026-11-21_roster_student_code.sql` ĐÃ ÁP DỤNG (rollback kèm theo);
  `80_teaching_scope.sql` cập nhật cùng quy tắc.
- Gate: flutter analyze sạch; flutter test 477/477 × 2 chế độ; mvn test 408/0/1; TeachingScopeV3IT 6/6.
- E2E trên APK 3876A903: b-final-e1 11/11 (+4 GV), e2 7/7, e3 7/7. Dữ liệu điểm danh thử đã dọn.
- APK D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3b-3876A903.apk (SHA-256 3876A9036EF2048DC93FB7E11E58F7BC65F902C460F5A4C3DCB1BB61C7E0813D),
  đã cài emulator-5554, SHA trên máy = bản build.

## Trạng thái máy
PostgreSQL 55499 chạy (cửa sổ riêng). Backend 8081 chạy -AttendanceTestData (DEMO_MODE on). Emulator-5554 chạy.
Dữ liệu điểm danh thử: đã dọn (0). Lệnh: `tools\Remove-AttendanceTestData.ps1 -Apply`.

## NEXT_ACTION
Owner xem docs/BAO_CAO_NANG_CAP_21-11_B.md, quyết định commit. Tùy chọn: v3 + migration lên 55432 (cần mật khẩu postgres);
kiểm tra thiết bị thật 390/430 dp.

## BLOCKED
- 55432: không có credential postgres. Push/commit: không làm (không có quyền đợt này).

## DO_NOT_REPEAT
- Không dùng `-gpu swiftshader_indirect`. Không chạy `dart format .` (tools\Test-Flutter.ps1 có format: không dùng). `mvn test` không `clean` khi backend chạy.
- Start-Demo chỉ cài APK mặc định khi app chưa có: cài bản mới bằng `adb install -r -t` rồi so SHA trên máy.
- Đóng cửa sổ "DLU Demo - PostgreSQL" là tắt cụm 55499 (0xC000013A). Sau thiếu RAM, postmaster có thể treo (lỗi 487): pg_ctl stop -m fast rồi start.
- Flutter: không viết `setState(() => _future = …)`. Tests ghim bản đầy đủ (flutter_test_config): test bản gọn phải debugSetCompact(true).
- E2E: không `pm clear` ngay trước lượt (lần đăng nhập đầu sau xóa dữ liệu chập chờn); dừng Gradle daemon (`gradlew --stop`) trước E2E.
- E2E: uiautomator gộp tiêu đề + dòng phụ (không neo `$`); ô tìm học phần = phần trên của nút EditText; Nav chỉ lấy "Thẻ n trong m".
- PowerShell: biến không phân biệt hoa/thường. Bash heredoc có backtick/`\\D` hỏng: ghi script ra tệp.
- Trên 55499, lms_group_app là NOLOGIN: dùng lms_group_app_test. Không ALTER ROLE.
