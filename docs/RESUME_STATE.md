# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-14 sáng (+07) · Branch tinh-gon-sau-bao-ve (cục bộ, KHÔNG push) · Writer: Claude Code (đêm, tự làm)
Nguồn việc: "LÀM TIẾP BAN ĐÊM 14/11". Báo cáo đêm: docs/BAO_CAO_DEM_14-11.md.
Luật: dữ liệu cá nhân chỉ ở D:\DLU-LMS\RealData; không đọc/gõ mật khẩu postgres; không sửa demo/dev; không sửa vùng lms; không gửi nhắc thật.

## Đã xong
- 13/11: trọng số Moodle, GPA theo Portal, HỌC KỲ, GỌN (xem git log 8ddf605..8a340c1).
- 14/11 (đêm):
  - f3e90d0 tài khoản thử DEMO_MODE: app.user_accounts (migration database/migrations/2026-11-14_user_accounts.sql),
    UserAccountProvider, GET /api/v1/auth/mode, nhãn "Chế độ thử nghiệm cho hội đồng", Demo-Accounts.ps1 -Init/-Check/-Revoke,
    Apply-UserAccounts.ps1. Trên bản sao: 2.930 tài khoản hợp lệ, thu hồi về 0.
  - 86e8d6c khoa khác vào lms_mobile_group_real_v2 (CHỈ bản sao 55499): 2.989 khóa, 45.577 dòng ghi danh; màn Học kỳ có nhãn
    "Có lớp trên LMS, chưa có điểm trong dữ liệu". 19/19 học kỳ vẫn khớp.
  - fc8b1ed rà thuật ngữ bản gọn (+ thuat_ngu_test); 4b52f51 sửa test công tắc cho lần chạy day_du.
- Test 14/11: mvn 384 (383 đạt, 1 bỏ qua); flutter 416/416 bản gọn và bản đầy đủ; analyze sạch; IT bản sao 16 (13 đạt, 3 bỏ qua).
- APK D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk SHA-256 c0614452…a8787b (trước: prev-eaf36ce3\).
- Sáng 14/11 (owner quyết định):
  - Data_11-2026\ và .rar đã chuyển (không xóa) khỏi repo: D:\DLU-LMS\RealData\Data_11-2026\tu-repo-20261114\ (21 tệp, 20 trùng
    SHA-256 với bản đang dùng; dlu_quiz_cntt.csv khác ở cột password/subnet: bản này CÒN giá trị, bản đang dùng đã làm trống)
    và D:\DLU-LMS\RealData\Data_11-2026\Data_11-2026.rar. git status sạch; các script vốn trỏ RealData.
  - e3885b0: -Database real_v2 cho Start-Demo / Start-LocalBackend / Set-LocalBackendDatabase (mặc định vẫn real);
    nhãn "Học kỳ suy từ ngày bắt đầu" trên màn Học kỳ. APK mới SHA-256 3c67e409…7015f5c (trước: prev-c0614452\).
- Cụm chính đã có view 45/46 (173/173 học kỳ, 2.452/2.552 trọng số): Apply-RealViews KHÔNG cần nữa.

## Đang chặn (cần owner)
1. Điện thoại: `.\tools\Start-Demo.ps1 -PhysicalDevice -Apk D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk`, tự đăng nhập,
   agent chụp và đo thời gian mở màn.
2. Vương và Luật thử 6 việc.
3. Tài khoản thử trên cụm chính (khi cô hướng dẫn đồng ý): Apply-UserAccounts.ps1 (mật khẩu postgres) → Test-Backend -Package →
   DEMO_MODE=on + DLU_TEST_PASSWORD → Demo-Accounts.ps1 -Init → khởi động lại. Xong buổi: -Revoke.
4. v2 trên cụm chính: `.\tools\Import-RealDataV2.ps1` (mật khẩu postgres). Bật: `.\tools\Start-Demo.ps1 -Database real_v2` (chưa bật).

Kiểm v2 sau khi owner chạy Import-RealDataV2 trên 55432: agent chạy `.\tools\Test-RealV2.ps1` (StudentTermV2RealIT, chỉ đọc,
role lms_group_app từ backend.json; mong đợi 19/19 học kỳ khớp) rồi báo số liệu để owner quyết định bật.
Trước khi có v2, Test-RealV2 hỏng ở bước "có view khoa khác" (đúng, đã thử 14/11 sáng).

NEXT_ACTION: chờ owner làm 1–4 (thứ tự trong docs/BAO_CAO_DEM_14-11.md mục 5); sau 1 thì cập nhật SLIDE_SO_LIEU mục 5.
NEXT_ACTION_IS_MUTATING: no.

## Sự cố PostgreSQL (13/11, đã xử lý) và quy tắc khởi động
- 14/11 02:02: máy khởi động lại, cụm 55432 "not properly shut down" → khởi động trong cửa sổ riêng "DLU Demo - PostgreSQL",
  phục hồi WAL trong 1 giây, SELECT 1 = 1.
- QUY TẮC: chỉ khởi động PostgreSQL bằng Start-Demo.ps1 hoặc trong một cửa sổ PowerShell riêng; KHÔNG đóng cửa sổ đó khi đang dùng;
  agent KHÔNG chạy pg_ctl start trong shell của công cụ và KHÔNG TaskStop shell đang giữ postgres.

## DO_NOT_REPEAT
- Không chạy lại Import-RealDataV2 trên bản sao (đã có v2; muốn dựng lại thì -Recreate). Không chạy -Init trên cụm chính khi chưa duyệt.
- Không import lại, không chép dữ liệu vào repo. CẤM push.
- Nhắc riêng / Nhắc cả nhóm chỉ bấm Hủy.
- Cụm 55499 (D:\DLU-LMS\RealData\pgtest) là bản sao dùng một lần, trust; có view 45/46, bảng app.user_accounts (0 dòng) và CSDL
  lms_mobile_group_real_v2. Role lms_group_app trên bản sao là NOLOGIN (IT dùng postgres + SET ROLE).
- Không chạy `dart format .` toàn bộ: nhiều tệp cũ chưa định dạng, sẽ làm diff phình to.
