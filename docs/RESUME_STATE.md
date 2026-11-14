# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-14 12:45 (+07) · Branch tinh-gon-sau-bao-ve (cục bộ, KHÔNG push) · Writer: Claude Code
Nguồn việc: prompt "hoàn thiện DLU LMS cho báo cáo tiến độ Thứ Ba 17/11". Báo cáo: docs/BAO_CAO_HOAN_THIEN_THU3.md,
docs/BAO_CAO_TIEN_DO_LAN_2.md. Luật: dữ liệu cá nhân chỉ ở D:\DLU-LMS\RealData; không đọc/gõ mật khẩu postgres; không sửa
demo/dev; không sửa vùng lms; không gửi nhắc thật.

## DONE (có bằng chứng)
- Đăng nhập qua giao diện máy ảo bằng AUTH_REAL (2212472, 2212496, 2212412, ngaptt; mật khẩu thử của owner, BCrypt).
- Sửa sau khi chạy máy ảo: e3c4953, 17ae431, abc0aed (xem BAO_CAO_TIEN_DO_LAN_2 mục 5.2). Runner: tools\Run-E2E.ps1.
- Gate: mvn 387 (386/0/1 bỏ qua); flutter 426/426 gon + 426/426 day_du; analyze sạch; teacher_gon 96,3%.
- E2E cuối bc1–3 (APK dfbfe8a3): 7/7 ×3, 0 chạm lại. Ảnh: RealData\screens\gon\01..10.
- Đánh giá độ chính xác chạy lại (passBand "Chưa có điểm"): RealData\backtest-14-11; DANH_GIA_DO_CHINH_XAC cập nhật.
- Đã xóa RealData\Data_11-2026\tu-repo-20261114 sau khi kiểm SHA-256 và cột password/subnet.

## BLOCKED
- v2 + app.user_accounts trên 55432: không có credential quản trị (không PGPASSFILE / pgpass.conf / PGPASSWORD). Owner, cửa sổ
  PowerShell thường: `.\tools\Import-RealDataV2.ps1` → `.\tools\Test-RealV2.ps1` (mong đợi 19/19) → nếu đạt và owner đồng ý:
  `.\tools\Start-Demo.ps1 -Database real_v2`. `.\tools\Apply-UserAccounts.ps1` khi cần app.user_accounts (DEMO_MODE).
- Điện thoại thật; Vương/Luật thử 6 việc: cần người.

## NEXT_ACTION
Chờ owner: (1) quyết định chạy v2 trên cụm chính; (2) điện thoại thật (`Start-Demo.ps1 -PhysicalDevice`); (3) người thử.
Sau (1): chạy `.\tools\Test-RealV2.ps1`, báo số liệu. Sau (2): `Run-E2E.ps1 -Serial <serial> -Screens` + cập nhật SLIDE mục 5.
NEXT_ACTION_IS_MUTATING: no.

## Trạng thái máy
PostgreSQL 55432 chạy (cửa sổ "DLU Demo - PostgreSQL"); backend, máy ảo, daemon build, cụm sao chép 55499: tắt.

## DO_NOT_REPEAT
- Không dùng `-gpu swiftshader_indirect` (Flutter không vẽ). Ảnh chụp giống nhau → Stop-Demo -KeepPostgres rồi Start-Demo.
- Biến môi trường không giữ giữa các lần gọi shell: đặt DLU_TEST_PASSWORD trong cùng lệnh với Run-E2E.
- Mỗi lượt Run-E2E ~3 phút: chạy từng lượt một lệnh (giới hạn 600 s của công cụ).
- Khởi động PostgreSQL chỉ trong cửa sổ riêng; không TaskStop shell giữ postgres. Không chạy `dart format .` toàn bộ.
- `mvn clean test` xóa JAR: Demo-Accounts/Set-DemoPasswords cần `mvn package -DskipTests` trước.
