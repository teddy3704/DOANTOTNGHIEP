# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-23 (+07) · Branch tinh-gon-sau-bao-ve · HEAD eccbaeb (đợt b+c 21/11 ĐÃ commit trong eccbaeb;
các dòng "chưa commit" ở tài liệu 21/11 là cũ) · Writer: Claude Code · Đợt 23/11: **chưa commit** (không tự commit).

## Đang làm (23/11) — yêu cầu "hoàn thiện để dùng thực tế và nghiệm thu"
DONE (có test):
- Môi trường: PG 55499 đã chết do Stop-Demo đóng cửa sổ chứa cụm (không pg_ctl stop) → khởi động lại tách rời (cửa sổ ẩn).
- C1 nhắc nhở: snapshot theo nguồn + id ổn định + hủy theo chênh lệch + chủ tài khoản; báo cập nhật một phần. reminder_test 24/24.
- C2 GPA: PortalView giữ dữ liệu + banner lỗi cập nhật; thông báo khi giả định bị bỏ/đổi tín chỉ.
- C3 mục tiêu: lỗi/thử lại/rỗng; vẫn tạo được mục tiêu chung.
- C4 kế hoạch: lưu tuần tự theo mục, lựa chọn mới nhất thắng, lỗi → trạng thái đã lưu.
- C5 học tập trung: phiên lưu trên máy (rời màn/nền/bị hủy process), tạm dừng, Back hỏi; lưu không trùng (server theo started_at).
- Migration 2026-11-23_personal_plan_and_session_idempotency.sql (+rollback) ĐÃ ÁP DỤNG trên real_v3/55499; Build-RealV3 gọi nó.
- Backend D3: POST/PUT/DELETE study-plan/items (từ task hoặc việc riêng), chống trùng, generate giữ mục cá nhân, liên kết LMS (hạn hiện tại, đã nộp ≠ đã tick).
- Backend C6: save merge=true + expected từng SV → MARK_CONFLICT (không ghi gì) thay vì ghi đè.
- Gate backend: 429/0 lỗi/1 skip + TeachingScopeV3IT 8/8 (log D:\DLU-LMS\Logs\mvn-23-11-c.log).
- C6 frontend: _baseVersion + expected từng SV + hộp thoại xung đột từng SV (attendance_conflict_test 6/6).
- D3 frontend: Việc cần làm › Thêm vào kế hoạch; Kế hoạch tuần › Thêm việc học / Đổi ngày, thời lượng / Xóa / Mở trên LMS;
  lịch: mục kế hoạch mở đúng ngày của Kế hoạch tuần (personal_plan_test 3/3).
- E: GET /classes/comparison + màn So sánh tiến độ các lớp (Lớp tôi dạy › biểu tượng bảng xếp hạng); 3 nhóm theo mức bao phủ
  (ClassComparisonTest, IT 9/9, class_comparison_test 3/3). Sửa 2 lỗi thật: semanticsValue không phải số; ExpansionTile dùng chung
  PageStorage với vị trí cuộn (crash sau khi cuộn rồi mở rộng).
- Gate frontend: analyze sạch; flutter test 515/515 (log D:\DLU-LMS\Logs\flutter-test-23-11-a.log).

## Kết quả cuối đợt (23/11 tối)
- G/H/I xong: lỗi kỹ thuật → thông báo thân thiện; BANG_CHI_SO_23-11, đính chính 1.018 (187+784+47, database/audit/);
  tên DLU LMS, biểu tượng/màn chờ, 1.1.0+2, ký release qua key.properties ngoài Git (chưa tạo khóa).
- Gate: analyze sạch; flutter 515/515 × 2 chế độ; mvn 431/0/1 + IT 9/9 (mvn-23-11-final.log).
- APK D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3d-9537CF20.apk (SHA-256 9537CF209A81D5E6CE4D019F38ADEE4534BB24C0CEA8B4B5D002DC6F16DDC270),
  cài đè trên emulator-5554 (1.0.0 → 1.1.0, giữ dữ liệu), SHA trên máy = bản build.
- Báo cáo: docs/BAO_CAO_23-11.md (ma trận mục 6). Dữ liệu điểm danh thử: 0.

## Đợt 24/11 — nghiệm thu qua app thật (emulator). Báo cáo: docs/BAO_CAO_24-11.md. CHƯA COMMIT.
- APK cuối D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3h-B4B98CBC.apk (1.1.4+6), SHA-256 B4B98CBCBC700D198497B807B3AC8207A92E31D04B6293099BAE785D41B4DC08, đã cài emulator-5554.
- E2E final2-24-11 trên APK cuối B4B98CBC: 15/15 PASS (RealData\e2e\final2-24-11). Dữ liệu thử đã dọn.
- Gate: analyze sạch; flutter 516/516 × 2; mvn 431/0/1 + IT 9/9 (D:\DLU-LMS\Logs\mvn-24-11.log).
- Lỗi app thật tìm bằng UI và đã sửa: màn đỏ khi xác nhận lý do (hộp thoại hủy controller sớm) → widgets/text_input_dialog.dart.
- Mật khẩu thử: .local\test-password.txt (ngoài Git). Dữ liệu thử đã dọn (điểm danh 0, mục kế hoạch 0, phiên học thử đã xóa).

## Đợt 25/11 (đang làm, CHƯA COMMIT) — chốt nghiệp vụ, E2E chặt, lỗi có kiểm soát
- B DONE (mã + DB): bài có hạn LMS trước ngày mở lớp (lớp sao chép nội dung cũ; CSV gốc giống hệt) → trạng thái 'due_unclear'
  thay vì 'overdue'. Migration database/migrations/2026-11-24_due_before_course_start.sql (+rollback) ĐÃ ÁP DỤNG real_v3/55499;
  40_views.sql đã sửa. Ảnh hưởng: 374 việc/316 SV/9 lớp; cặp SV–lớp mức Đỏ 1.330 → 1.159 (log D:\DLU-LMS\Logs\due-unclear-*.txt).
  Nhãn "Học kỳ hiện tại" → "Lớp đang học" + câu "lớp mở từ 15/07/2026, chưa kết thúc". Test: frontend/test/due_unclear_test.dart,
  backend TaskDistributionTest. Audit: database/audit/2026-11-24_old_deadlines.sql, 2026-11-24_due_unclear_impact.sql.
- C (runner): AdbUi Get-UiNodes xóa ui.xml cũ, kiểm mã thoát + "dumped", đếm lỗi dump (result.json uiDump).
  tools/e2e/Scenarios-25-11.ps1: G5 mở đúng buổi trên UI; A* đủ trang + so TẬP lớp; G8 đổi học kỳ/môn; G9 GV nhiều lớp;
  S3 đúng id/ngày/phút/ghi chú, bấm đúp, chống trùng, lịch → đúng mục, đổi ngày giữ id, mở lại app; S4 Học vụ theo nội dung.
- D (chưa chạy): tools/e2e/FaultProxy.ps1 + Run-Faults.ps1 (D1 mục tiêu, D2 GPA, D3 nhắc một nguồn lỗi, D4 đánh dấu khi lỗi, D5 đổi tài khoản).
- Phiên bản 1.1.5+7 (pubspec). APK v3i đang build (log D:\DLU-LMS\Logsuild-v3i-25-11.log).
- Sự cố môi trường 24/11: máy khởi động lại 13:56 và 17:50 (PG dừng không sạch 15:41) → mọi dịch vụ mất; đã bật lại.

## NEXT_ACTION
Đợt 25/11 XONG phần tự làm được. Báo cáo: docs/BAO_CAO_25-11.md (ma trận mục 7). APK cuối v3n
D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3n-2BCFB6B3.apk (1.2.0+12), SHA 2BCFB6B31DCEA048924F85AA38A4AD9BE5A503E20836885301E7539F45A75A1F, đang cài emulator.
E2E v3n-25-11-final 17/17 PASS; faults D1–D5 PASS; flutter 530/530 × 2; mvn 432/0/1 + IT 9/9. Dữ liệu thử đã dọn.
Còn mở (cần owner): điện thoại thật, khóa ký + API HTTPS cho bản dùng thử, bảng ID LMS→MSSV và MSSV→khóa/ngành, quyết định commit.
NOT_RUN ghi rõ: xếp hạng cùng môn trên UI (không đủ dữ liệu), chế độ tối (app đặt "Sáng"), giữ nhắc cũ khi một nguồn lỗi (0 nhắc).

## Trạng thái máy
PG 55499 chạy tách rời. Backend 8081 mã hiện tại (cửa sổ thu nhỏ "DLU - Backend (real_v3, điểm danh thử)", DEMO_MODE=on).
Emulator-5554 chạy (cửa sổ "DLU - Emulator", RAM mặc định — KHÔNG dùng -memory 3072: màn đen), adb reverse 8081. Máy ~2–3 GB RAM trống khi emulator chạy.

## DO_NOT_REPEAT
- Khi emulator chạy, máy ~2,5 GB trống: chạy flutter test/build khi TẮT emulator; E2E nền thì chờ chủ động (phiên rảnh + thiếu RAM → Claude Code dừng tiến trình nền).
- dumpsys alarm: chỉ đếm phần "N pending alarms" (phần history liệt kê nhắc đã hủy).
- Trong hộp thoại Flutter, phím ESC (Hide-Keyboard) đóng hộp thoại.
- Không đóng/kill cửa sổ chứa PG 55499: dừng bằng `pg_ctl stop -D D:\DLU-LMS\RealData\pgtest\data -m fast`.
- `Start-Process ... -Wait` với pg_ctl treo (chờ cả cây tiến trình): không dùng -Wait.
- uiautomator dump có thể treo: AdbUi giới hạn 20 s. Gỡ adb reverse KHÔNG cắt kết nối keep-alive: dùng `adb reconnect`.
- Không chạy flutter test song song với E2E (ANR/khởi động chậm bản debug).
- Bash heredoc chứa `$`/backtick hỏng: ghi script bằng Write rồi chạy; `cat > /dev/null` chặn stdin.
- Không dùng `-gpu swiftshader_indirect`. Không chạy `dart format .`. `mvn test` không `clean` khi backend chạy.
- Start-Demo chỉ cài APK mặc định khi app chưa có: cài bản mới bằng `adb install -r -t` rồi so SHA trên máy.
- Flutter: không viết `setState(() => _future = …)`. Tests ghim bản đầy đủ: test bản gọn phải debugSetCompact(true).
- E2E: không `pm clear` ngay trước lượt; dừng Gradle daemon trước E2E; uiautomator gộp tiêu đề + dòng phụ.
- Trên 55499, lms_group_app là NOLOGIN: dùng lms_group_app_test. Không ALTER ROLE.
- IT v3: `-Dtest=*Test,*Tests,TeachingScopeV3IT` với V3_TEST_DB_URL và V3_EXPECTED_DIR=D:\DLU-LMS\RealData\doi-chieu-20-11.
