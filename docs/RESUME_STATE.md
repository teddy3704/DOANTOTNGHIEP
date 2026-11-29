# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-29 19:40 (+07) · Branch tinh-gon-sau-bao-ve · Writer: Claude Code.

## Đợt 29/11 — chạy với tài khoản thật (XONG)
- Máy khởi động lại 16:53 (cập nhật Windows). Start-Demo real_v4: SẴN SÀNG; Test-DemoHealth 7/7 ĐẠT.
- Tài khoản thật: Demo-Accounts.ps1 -Init trên real_v4 (cần DEMO_PASSWORD_POLICY=local-test vì mật khẩu nhóm chỉ có số):
  2.930 tài khoản (2.906 SV, 24 GV) trong app.user_accounts. Sửa: DemoAccountsAdmin/Cli + DbCheck nhận real_v4 (+1 test).
- mvn package 431/0/1 (không IT; D:\DLU-LMS\Logs\mvn-29-11.log). Cổng đầy đủ có IT: CHƯA chạy lại (dự kiến 451).
- E2E v4b-29-11i: 18/18 ĐẠT (backend -AttendanceTestData -AllowNames). Sửa kịch bản: tắt chế độ trình chiếu của app sau G1;
  KHÔNG ẩn bàn phím trong hộp thoại/bảng (ESC và Back đều đóng hộp thoại Flutter); ô nhập hộp thoại = ô thấp nhất;
  bảng Tài khoản đóng bằng Back; số tổng G1 chờ 30 s; S3 dọn mục ở tuần sau qua API (chạy Chủ nhật).
- Faults faults-v4b-29-11c: D1–D5 + D3b 6/6 ĐẠT.
- Record-Demo (backend ẩn danh): 9/9 bước, video + bam-gio.csv ở D:\DLU-LMS\RealData\video-bao-ve\. Sửa: chọn dòng lớp ("N SV").
- Cuối đợt: backend chạy ẩn danh (-ForceAnonymize), DEMO_MODE on; dữ liệu điểm danh thử = 0; 2.930 tài khoản còn hiệu lực.
- Báo cáo Word (27/11 21:22) CHƯA áp dụng bảng tác động: RealData\bao-cao-27-11\TAC_DONG_BAO_CAO_2026-11-28.md (dòng 1–17).

## NEXT_ACTION (29/11)
1. Chủ dự án/nhóm: cập nhật báo cáo Word theo TAC_DONG dòng 1–17 (hoặc giao Claude sửa trên bản sao).
2. Tùy chọn: cổng mvn đầy đủ có IT (để có số 451).
3. Sau buổi bảo vệ: Demo-Accounts.ps1 -Revoke, khởi động lại backend, Stop-Demo.
4. Chủ dự án quyết: xóa 2 nhánh cũ trên GitHub có định danh trong lịch sử hay không (không đảo ngược).
5. Đề xuất đang chờ trả lời: thêm "ngày nào có hoạt động" khi bấm biểu đồ tuần ở hồ sơ SV phía GV.

## Đợt 28/11 — tiếp quản (10:40 ngày 28/11/2026; chỉ đạo "hoàn thiện trước bảo vệ" P0–P7)
- git: HEAD 1902bf4, 46 tệp đợt 27/11 chưa commit (21 sửa + 25 mới). Dự phòng: D:\DLU-LMS\Backups\wip-27-11-20261128-1040.patch
  (git diff --binary) + wip-27-11-20261128-1040-untracked.tar (25 tệp chưa theo dõi, giữ đường dẫn).
- Tiến trình lúc tiếp quản: KHÔNG có gì chạy (máy đã khởi động lại): PG 55499, backend 8081, emulator đều tắt.
  10:41 bật lại PG 55499 tách rời (pg_ctl start, ẩn); PG tự phục hồi sau lần dừng không sạch (redo done), sẵn sàng.
  CSDL trên 55499: real, real_v2, real_v3, real_v4, schema_src. Backend chưa bật → sẽ bật với real_v4, DEMO_MODE tắt.
- P0 (11:00): cổng trên mã 27/11 — analyze sạch; flutter 544/544 × 2; mvn 442/0/1 gồm TeachingScopeV3IT 9/9 +
  LmsActivityV4IT 6/6 (D:\DLU-LMS\Logs\gate-28-11-p0-summary.txt, flutter-test-28-11-p0-*.log, mvn-28-11-p0.log).
  Commit cục bộ (không push): 3002025 CSDL, 6d1c8f2 backend, 72c0238 frontend, 6595371 công cụ, 01d8fbe tài liệu —
  dựng từ bản vá dự phòng (git apply --cached, bản .lf.patch) nên không lẫn sửa đổi 28/11. E2E + D1–D5: chạy ở cuối đợt
  trên bản cài cuối (gộp P1), vì mã 28/11 đã sửa trước khi bật emulator.
- P1 (11:05, mã xong, chưa commit): migration 2026-11-28_data_as_of.sql (+ rollback) — thử trên bản sao
  lms_mobile_group_real_v4_p1test (rollback trả đúng định nghĩa view, md5 khớp), rồi ĐÃ ÁP real_v4 lúc 10:57.
  app.data_as_of() = 12/11/2026 20:51:03 = max(log.timecreated); 0 view derived/moodle_ext còn dùng giờ thực.
  Backend: DataAsOf + bean dataClock (Insights, ClassInsights, TeacherSupport, StudyRecommendation); giờ thực giữ cho
  đăng nhập/cache/phiên học/kế hoạch/mục tiêu/thẻ ôn/điểm danh; login trả dataAsOf. Frontend: DataClock (20 chỗ quá hạn/
  còn N ngày), DataAsOfText ("Số liệu tính đến …") ở Tổng quan SV, Tình trạng học tập, Cần hỗ trợ, hoạt động LMS.
  Test: DataClockTest 3/3, DataAsOfV4IT 4/4, data_clock_test 5/5. Số liệu: RealData\bao-cao-27-11\data-as-of-*.txt.
  PHÁT HIỆN: AccuracyBacktestIT chưa có quy tắc due_unclear (25/11) → kiểm chéo lệch trên v3/v4. Đã thêm (tự bật
  theo CSDL). Backtest: real (quy tắc cũ) ra đúng số cũ; v4 (quy tắc hiện hành) ra bộ số khác — ĐÃ CHỌN quy tắc hiện hành
  (bảng tác động P7, số ở RealData). Báo cáo: RealData\danh-gia\lms_mobile_group_real{,_v4}-28-11\.
- P3.1 chế độ tối: app đã có Sáng/Tối/Theo máy → test tương phản health_colors_contrast_test 3/3 (≥4,5:1 cả hai chế độ).
- P3.2 xếp hạng cùng môn: class_ranking_same_subject_test 1/1 (3 lớp cùng mã, thứ hạng + mẫu số).
- P4: quét lịch sử git (tools\privacy\scan_secrets_history.py) → D:\DLU-LMS\Logs\secrets-history-28-11.txt (chỉ vị trí).
- P3.4 màn rỗng: phân tích lớp không còn "Tiến độ trung bình: Chưa có dữ liệu hoạt động đã hoàn thành" (test mới).
- P6: Start-Demo mặc định real_v4 + luôn ẩn danh (-AllowNames), so SHA APK; tools\Test-DemoHealth.ps1; /health có dataAsOf;
  dump v4: D:\DLU-LMS\RealData\backups\lms_mobile_group_real_v4-20261128-1113.dump; docs\HUONG_DAN_DU_PHONG_BAO_VE.md;
  kịch bản + phản biện (có số liệu): RealData\bao-cao-27-11\KICH_BAN_TRINH_DIEN_28-11.md.
- P2: docs\DOI_CHIEU_BAO_CAO_MA_NGUON.md. P7: RealData\bao-cao-27-11\TAC_DONG_BAO_CAO_2026-11-28.md, SO_LIEU_DATA_AS_OF.md.
- Cổng 28/11 (11:16): analyze sạch; flutter 554/554 × 2; mvn 450/0/1 gồm IT v3 9/9, v4 6/6, DataAsOfV4IT 4/4,
  AccuracyBacktestIT 1/1 (D:\DLU-LMS\Logs\gate-28-11-final-summary.txt). Bản sao thử lms_mobile_group_real_v4_p1test để lại
  (không DROP theo AGENTS.md; chủ dự án xóa nếu muốn).
- Commit 28/11: 660029f CSDL, b0c0dd6 backend, 4550e69 frontend, aae38ea + 9a927cc công cụ, 76fe6b1 tài liệu.
- APK 1.2.2+14: D:\DLU-LMS\Artifacts\real\dlu-lms-group-v4b-6750987B.apk (= dlu-lms-group-defense.apk), SHA 6750987B75DB…
  đã cài emulator-5554; Test-DemoHealth 7/7 ĐẠT.
- DỪNG (11:23): E2E/D1–D5/D3b/Record-Demo cần tài khoản thử = DEMO_MODE bật; chỉ đạo 28/11: chỉ bật khi cô Nga đồng ý.
  Lượt e2e v4b-28-11 dừng ở G1 (đăng nhập sai), không tạo dữ liệu thử (buổi thử 0, user_accounts 0 trên v4).
- Báo cáo đợt: docs\BAO_CAO_2026-11-28.md.

## NEXT_ACTION (28/11)
Khi cô Nga đồng ý DEMO_MODE: Demo-Accounts cho v4 (Demo-Accounts.ps1 hiện chỉ nhắm v3 — cần thêm v4 hoặc làm như 27/11),
backend `DEMO_MODE=on` + -AttendanceTestData, chạy D:\DLU-LMS\Logs\e2e-28-11.ps1 (E2E + faults có D3b), rồi
tools\e2e\Record-Demo.ps1 (video + bấm giờ), rồi -Revoke và kiểm dữ liệu thử = 0. Chủ dự án: chọn bộ số backtest
(TAC_DONG dòng 7–10), push/gộp nhánh, repo riêng tư, khóa ký, điện thoại thật.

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

## Đợt 27/11 (CHƯA COMMIT) — dữ liệu xuất LMS 12/11/2026 → CSDL v4. Báo cáo: docs/BAO_CAO_27-11.md
- HEAD 1902bf4 (4 commit 23–25/11 đã đẩy lên nhánh GitHub tinh-gon-25-11; nhánh tinh-gon-sau-bao-ve trên GitHub tách hướng, chưa xử lý).
- lms_mobile_group_real_v4 (55499) = bản sao v3 + moodle_ext (migration 2026-11-27_*). Nạp: tools\import_27_11\import_v4.py
  (DLU_DATA_27_11=D:\DLU-LMS\RealData\Data_27-11, DLU_PSQL, PGHOST/PGPORT/PGUSER). Backend: Start-LocalBackend.ps1 -Database real_v4.
- Làm: C1, C2 (excluded_users + class_roster v4), C3, C5, C7. Dừng: C6 (thứ tự họ tên không xác minh được). Chỉ số liệu: C4, C8, C9, C10.
- Gate: flutter 544/544 × 2; mvn 442/0/1 + TeachingScopeV3IT 9/9 + LmsActivityV4IT 6/6; E2E v4-27-11 19/20 + G10 chạy lại PASS;
  faults D1–D5 PASS; APK v4a 1.2.1+13 SHA 29DDB73E7D29926AC9D1B737B4978C190323F243C4E513F177CCD22E0AE8B25A (đang cài emulator).
- Số liệu (ngoài repo): D:\DLU-LMS\RealData\bao-cao-27-11\ (KIEM_KE_DU_LIEU_27-11.md, SO_LIEU_BAO_CAO_27-11.md, CSV, privacy-scan.txt).
- Dọn: dữ liệu thử v4 = 0; tệp .local\demo-accounts-...real_v4.json đã xóa; backend v4 chạy DEMO_MODE tắt.

## NEXT_ACTION
Owner duyệt docs/BAO_CAO_27-11.md (mục 8: tệp thay đổi), quyết định: commit; tên ghi nguồn API Portal trong danh sách được phép;
thứ tự họ tên (C6); áp dụng quy tắc suy MSSV; xin thêm bảng (mục 7). Còn mở như cũ: điện thoại thật, khóa ký, API HTTPS.

## (cũ) NEXT_ACTION 25/11
Đợt 25/11 XONG phần tự làm được. Báo cáo: docs/BAO_CAO_25-11.md (ma trận mục 7). APK cuối v3n
D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3n-2BCFB6B3.apk (1.2.0+12), SHA 2BCFB6B31DCEA048924F85AA38A4AD9BE5A503E20836885301E7539F45A75A1F, đang cài emulator.
E2E v3n-25-11-final 17/17 PASS; faults D1–D5 PASS; flutter 530/530 × 2; mvn 432/0/1 + IT 9/9. Dữ liệu thử đã dọn.
Còn mở (cần owner): điện thoại thật, khóa ký + API HTTPS cho bản dùng thử, bảng ID LMS→MSSV và MSSV→khóa/ngành, quyết định commit.
NOT_RUN ghi rõ: xếp hạng cùng môn trên UI (không đủ dữ liệu), chế độ tối (app đặt "Sáng"), giữ nhắc cũ khi một nguồn lỗi (0 nhắc).

## Trạng thái máy
PG 55499 chạy tách rời. Backend 8081 mã hiện tại (cửa sổ thu nhỏ "DLU - Backend (real_v3, điểm danh thử)", DEMO_MODE=on).
Emulator-5554 chạy (cửa sổ "DLU - Emulator", RAM mặc định — KHÔNG dùng -memory 3072: màn đen), adb reverse 8081. Máy ~2–3 GB RAM trống khi emulator chạy.

## DO_NOT_REPEAT
- E2E/Run-Faults/Record-Demo/Shots-Report đăng nhập bằng tài khoản thử: chỉ chạy được khi DEMO_MODE bật (đợt 28/11: phải có
  sự đồng ý của cô Nga). Không chạy với DEMO_MODE tắt (đăng nhập sai liên tục → khóa 429).
- AccuracyBacktestIT chạy được trên 55499 (lms_mobile_group_real và real_v4, postgres trust): KHÔNG cần cụm 55432.
- Tệp dump CSDL thật đặt trong D:\DLU-LMS\RealData\backups\ (không phải D:\DLU-LMS\Backups).
- Bản vá từ PowerShell Out-File bị đổi xuống dòng: chuẩn hóa \r\n→\n trước git apply.
- PowerShell không phân biệt hoa thường: biến $a/$api trong kịch bản E2E đè $A/$Api (địa chỉ máy chủ) của runner.
- tools\Demo-Accounts.ps1 và Remove-AttendanceTestData.ps1 chỉ nhắm v3 (theo backend.json/ValidateSet): KHÔNG chạy cho v4.
- Không dart format cả tệp cũ chưa theo định dạng mới (diff phình): chỉ format tệp mới/tệp đã sửa nhỏ, kiểm git diff --stat.
- (cũ, xem dòng 28/11 ở trên) AccuracyBacktestIT trên cụm 55432 cần mật khẩu owner; bản sao trên 55499 thì không.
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
