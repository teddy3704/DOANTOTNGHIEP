# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-14 11:30 (+07) · Branch tinh-gon-sau-bao-ve (cục bộ, KHÔNG push) · Writer: Claude Code
Nguồn việc: prompt "hoàn thiện DLU LMS cho báo cáo tiến độ Thứ Ba 17/11" (owner cấp quyền emulator, tự đăng nhập, mật khẩu thử).
Luật: dữ liệu cá nhân chỉ ở D:\DLU-LMS\RealData; không đọc/gõ mật khẩu postgres; không sửa demo/dev; không sửa vùng lms; không gửi nhắc thật.

## DONE (14/11 sáng, có bằng chứng)
- fbcaa80: admin scripts đọc PGPASSFILE/pgpass.conf/PGPASSWORD, -NonInteractive báo PG_ADMIN_CREDENTIAL_MISSING (đã thử: 0 s, không treo);
  DEMO_PASSWORD_POLICY=local-test; JdbcUserAccountStore chịu thiếu bảng.
- AUTH_REAL (.local\backend.json, BCrypt): 2212472, 2212496, 2212412 (SV), ngaptt (GV) = mật khẩu thử của owner; đã xác minh
  cả 4 có trong lms_mobile_group_real, không xóa/khóa, đúng vai trò.
- e3c4953 + 17ae431: sửa sau khi xem emulator: passBand "Chưa có điểm" khi chưa có bài chấm (trước: 124/124 "An toàn" ở một lớp
  chưa chấm), GPA mục tiêu không quá thang 4, nút "Chế độ demo" ẩn trên real, Tổng quan 3 thẻ, tên học phần đầy đủ,
  "Xếp loại dự kiến: …"; tools\Run-E2E.ps1 (7 tình huống, ADB + uiautomator).
- E2E trên emulator-5554, DB lms_mobile_group_real: lượt 0 FAIL 3/7 (lỗi runner: nhãn nhiều dòng) — giữ trong RealData\e2e\run0-14-11-loi-runner;
  lượt 1 (luot1-14-11) 7/7 PASS nhưng ảnh hỏng (màn emulator đóng băng, 10 ảnh giống nhau → screens\gon\loi-anh-dong-bang-luot1);
  lượt 2 (luot2-14-11) 7/7 PASS, 10 ảnh khác nhau. Hai lượt này chạy APK 41c29561 (chưa có nhãn "Xếp loại dự kiến").
- Data_11-2026 trùng: chưa dọn (đang chờ, mục C của prompt).

## BLOCKED
- v2 và app.user_accounts trên cụm chính 55432: KHÔNG có credential quản trị postgres (không PGPASSFILE, pgpass.conf, PGPASSWORD).
  Owner chạy trong cửa sổ PowerShell thường: `.\tools\Import-RealDataV2.ps1` rồi `.\tools\Test-RealV2.ps1`;
  `.\tools\Apply-UserAccounts.ps1` (khi muốn dùng app.user_accounts). Demo dùng AUTH_REAL, không cần các bước này.

## NEXT_ACTION
1. Gate cuối: Test-Backend (mvn), flutter analyze, flutter test (gon + day_du) + coverage giảng viên.
2. Tắt emulator → build APK cuối → AccuracyBacktestIT trên bản sao 55499 (passBand đổi) → cập nhật số trong DANH_GIA/SLIDE.
3. Bật emulator (GPU mặc định) → 3 lượt E2E cuối trên APK cuối (lượt đầu -Screens) → xem ảnh.
4. Dọn tu-repo-20261114 theo điều kiện; tài liệu (BAO_CAO_TIEN_DO_LAN_2, KIEM_THU, SLIDE, KICH_BAN, HUONG_DAN, HANDOFF);
   BAO_CAO_HOAN_THIEN_THU3; Demo-Accounts -Check; tắt emulator/daemon/bản sao; giữ cụm chính.
NEXT_ACTION_IS_MUTATING: build/test only.

## DO_NOT_REPEAT
- Không dùng `-gpu swiftshader_indirect`: Flutter không vẽ (đã thử). Nếu ảnh chụp giống nhau: tắt emulator, bật lại GPU mặc định.
- Biến môi trường KHÔNG giữ giữa các lần gọi shell: đặt DLU_TEST_PASSWORD trong cùng lệnh với Run-E2E.
- Khởi động PostgreSQL chỉ trong cửa sổ riêng; không TaskStop shell giữ postgres.
- Không chạy `dart format .` toàn bộ.
