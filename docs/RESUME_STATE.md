# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-17 ~12:20 (+07) · Branch tinh-gon-sau-bao-ve (cục bộ, CHƯA push) · Writer: Claude Code
Nguồn việc: prompt owner 17/11 "kiểm an toàn rồi push, chạy lại toàn bộ, chuẩn bị báo cáo tối nay" (+ "xóa chế độ thử nghiệm cho
hội đồng ở giao diện"). Luật cũ giữ nguyên; tài liệu Git dùng bí danh SV-A/SV-B/SV-C/GV-A.

## DONE 17/11 (có bằng chứng)
- Mốc lần trước: dd12bf5 (13/11 12:53). Từ mốc: 39 commit trước 82ff6ff. `docs/THAY_DOI_SO_VOI_LAN_TRUOC.md`, `docs/CHAY_DEMO_TOI_17-11.md`.
- Gate: `mvn test` 393 (392/0/1 bỏ qua) ở e6d973d; flutter analyze sạch; flutter test 436/436 gọn + 436/436 đầy đủ ở 9ad3edf.
- 9ad3edf (owner: "phải mở phần phân tích ra, gọn như sinh viên"): tab Phân tích cho GV trong bản gọn
  (`lib/screens/gon/teacher_analytics_gon.dart`, test 5); APK `abc4608e…` đã cài emulator-5554, CHƯA xem trên máy ảo (cần đăng nhập GV).
- 82ff6ff: bỏ băng "Chế độ thử nghiệm cho hội đồng" ở màn Đăng nhập (owner). APK `8a77b60f…` ở Artifacts\real (bản cũ prev-42d651ed;
  build lại e6d973d ra đúng 42d651ed = tái lập được). Đã cài lên emulator-5554, đã xem ảnh: không còn băng.
- Kiểm an toàn push: repo GitHub teddy3704/DOANTOTNGHIEP đang PUBLIC (API ẩn danh trả 200) → KHÔNG push. Không có `gh`.
  Bí mật: sạch (chỉ ${JWT_SECRET}/${DB_PASSWORD}, giá trị giả trong test). Không CSV/XLSX/RAR/ảnh/RealData trong lịch sử HEAD.
  Không file > 50 MB (lớn nhất 0,76 MB). Cây HEAD: 0 định danh thật (đối chiếu lms.user trong bộ nhớ).
  LỊCH SỬ còn MSSV/tên đăng nhập thật: commit chưa push 17ae431 (tools/Run-E2E.ps1), cb59fca, 7b0fb05, cdeee0e, dd12bf5, 5b894bd
  (docs/RESUME_STATE.md), 5b894bd+d3cd5fc (docs/HUONG_DAN_DEMO_AN_TOAN.md), d3cd5fc (docs/BAO_CAO_DEM_14-11.md), a3f8cc0
  (tools/Demo-Accounts.ps1); và 0cf3bd2 (tools/Set-DemoPasswords.ps1) ĐÃ nằm trên nhánh công khai origin/dlu-lms-group-bao-ve.

## BLOCKED
- DLU_TEST_PASSWORD trong phiên 17/11 dài 1 ký tự → Demo-Accounts -Check: hash khớp 0/2.930; -Init từ chối (cần 8–128 ký tự).
  Lượt E2E `bc-17-11` = 0/7 (401 ở đăng nhập; đã có 1–2 lần sai trên SV-A/GV-A). Owner chọn "đặt lại mật khẩu mọi tài khoản":
  cần owner đặt biến đúng (≥ 8 ký tự) trong cửa sổ khởi động Claude. Sao lưu tệp: .local\demo-accounts-lms_mobile_group_real.json.bak-17-11-truoc-dat-lai.
- Push (owner 17/11: giữ repo public để Luật, Vương tải): ĐÃ đẩy 1 commit ảnh chụp cây 83e0797 (7f9864c, cha 0cf3bd2) lên
  origin/tinh-gon-sau-bao-ve; 39 commit cũ có định danh thật KHÔNG đẩy. main không đổi. Lần sau: đẩy ảnh chụp mới bằng
  `git commit-tree HEAD^{tree} -p origin/tinh-gon-sau-bao-ve` (không đẩy nhánh cục bộ trực tiếp). 0cf3bd2 vẫn công khai: owner quyết định.
- Quản trị PostgreSQL (v2, app.user_accounts): như trước, `tools\Set-PgAdminCredential.ps1`. PGPASSFILE đang trỏ tệp không tồn tại.

## NEXT_ACTION
Khi có DLU_TEST_PASSWORD đúng: `$env:DEMO_MODE='on'; $env:DEMO_PASSWORD_POLICY='local-test'; .\tools\Demo-Accounts.ps1 -Init -Store File`
→ `-Check` = 2.930/2.930 → restart backend nếu đăng nhập vẫn 401 → `.\tools\Run-E2E.ps1 -RunLabel bc2-17-11 -Screens -Student <SV-A> -Teacher <GV-A>`
→ cập nhật thời gian mở màn + ảnh dự phòng → để emulator ở Tổng quan của SV-A. NEXT_ACTION_IS_MUTATING: yes (tệp .local).

## Trạng thái máy
PostgreSQL 55432, backend 8081 (DEMO_MODE on, DB real), emulator-5554 (APK abc4608e) đang chạy. Máy chạy pin; Windows chờ khởi động lại.

## DO_NOT_REPEAT
- Không dùng `-gpu swiftshader_indirect`. Ảnh trùng/trắng → Stop-Demo -KeepPostgres rồi Start-Demo.
- Không chạy `dart format .` toàn bộ (Test-Flutter.ps1 có lệnh này). Backend chạy spring-boot:run trên target/classes: dùng `mvn test` không `clean`.
- Không thử đăng nhập lặp lại khi mật khẩu chưa chắc (5 lần sai = khóa tạm). Kiểm hash bằng `Demo-Accounts -Check` trước.
- Mỗi lượt Run-E2E ~4 phút: chạy nền, -RunLabel mới.
