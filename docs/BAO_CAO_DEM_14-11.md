# Báo cáo đêm 14/11/2026 (tự làm, 02:00–03:00)

Nhánh `tinh-gon-sau-bao-ve`, chỉ commit cục bộ, không push. Không dữ liệu cá nhân trong tệp này.

## Tóm tắt (in ra màn hình, 20 dòng)

```
1. Đã làm: f3e90d0 tài khoản thử DEMO_MODE; 86e8d6c khoa khác vào v2 (bản sao); fc8b1ed rà thuật ngữ; 4b52f51 sửa test công tắc; + commit tài liệu.
2. Test: backend 384 lượt (383 đạt, 0 không đạt, 1 bỏ qua); app 416/416 bản gọn và 416/416 bản đầy đủ; analyze sạch.
   IT trên bản sao 55499: 16 lượt, 13 đạt, 0 không đạt, 3 bỏ qua (GpaPortalCheckIT, AccuracyBacktestIT cần biến riêng).
3. APK mới SHA-256 c061445221d8091ca1a8a37e60f2860ddd1cec97bf4162dafbf96b2ba2a8787b; bản cũ ở prev-eaf36ce3\.
4. Mục 4 bài kiểm tra: dữ liệu 12/11 là dlu_quiz_cntt.csv (150 bài, 116 có hạn đóng) ở D:\DLU-LMS\RealData\Data_11-2026\...,
   đã nạp vào lms.quiz của cụm chính. Quá hạn = hạn đóng đã qua + chưa có lượt làm xong + chưa có điểm (như bài tập);
   không đặt hạn đóng thì không bao giờ quá hạn (40_views.sql; RealDatabaseQueriesIT, commit 8ddf605).
5. Khoa khác: bản xuất 8.884 khóa, 507.391 dòng ghi danh. v2 (bản sao): 2.989 khóa, 45.577 dòng ghi danh, 2.971 sinh viên.
   2212472 và 2212496 trên v2: 19/19 học kỳ vẫn khớp; học phần Portal có lớp LMS 11->28/57 và 10->28/56.
6. Chưa làm: v2 và bảng app.user_accounts trên cụm CHÍNH (cần mật khẩu postgres); -Init (chưa duyệt); điện thoại; thử người.
   Apply-RealViews KHÔNG cần: cụm chính đã có view (173/173 khóa có học kỳ, 2.452/2.552 mục có trọng số).
7. Sáng nay (thứ tự):
   a) .\tools\Start-Demo.ps1 -PhysicalDevice -Apk D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk  (đăng nhập, chụp, đo)
   b) Vương và Luật thử 6 việc (bảng trong BAO_CAO_CAI_TIEN_HOI_DONG.md)
   c) Khi cô đồng ý: .\tools\Apply-UserAccounts.ps1; .\tools\Test-Backend.ps1 -Package; $env:DEMO_MODE='on';
      $env:DLU_TEST_PASSWORD = Read-Host 'Mat khau thu'; .\tools\Demo-Accounts.ps1 -Init; khởi động lại Start-Demo
   d) Quyết định v2: .\tools\Import-RealDataV2.ps1  (cụm chính, gõ mật khẩu postgres); chuyển app thì cần sửa launcher
```

## 1. Hai mục bị cắt ở báo cáo trước

### Mục 4: bài kiểm tra quá hạn

- **Dữ liệu ngày 12/11:** cô hướng dẫn gửi thêm `dlu_quiz_cntt.csv` tối 12/11: 150 dòng, 42 cột Moodle 4.x, khớp 150/150 bài kiểm tra
  có trong sổ điểm. Tệp nằm ở `D:\DLU-LMS\RealData\Data_11-2026\Data_11-2026\dlu_quiz_cntt.csv` (ngoài repo).
  `database\real\20_load_lms.sql` nạp tên, thời gian mở, **thời gian đóng**, giới hạn, số lần làm, điểm; không nạp mật khẩu hay mạng con.
  Đã có trên cụm chính: kiểm lúc 02:47, 150 bài kiểm tra, 116 có hạn đóng.
- **Logic đã sửa** (`database\real\40_views.sql`, view `derived.unified_tasks`): bài kiểm tra **quá hạn khi** hạn đóng > 0, hạn đã qua,
  sinh viên chưa có lượt làm "finished" và chưa có điểm, giống bài tập. Không đặt hạn đóng (0) thì **không bao giờ** quá hạn.
  Bài kiểm tra có hạn nay vào Việc cần làm, Lịch và cảnh báo (chỉ học kỳ hiện tại).
- **Test:** `RealDatabaseQueriesIT.quizzesWithoutCloseTimeAreNeverOverdueAndClosedOnesFollowTheAssignmentRule` (commit 8ddf605):
  không bài quá hạn nào có hạn = 0 hoặc hạn ở tương lai, không bài quá hạn nào đã có lượt làm xong. Chạy lại 14/11 trên bản sao: 6/6 đạt.
- Ảnh hưởng (đo 13/11): ở học kỳ hiện tại, 108 lượt sinh viên trong khóa có cảnh báo chỉ vì bài kiểm tra quá hạn.
- Đêm nay sửa thêm chú thích cũ trong `40_views.sql` (còn ghi "bài kiểm tra không có hạn đóng"). Không đổi logic.

### Khóa của khoa khác

- Trong bản xuất: **8.884 khóa**, **507.391 dòng ghi danh** (mỗi thành viên nhóm có 34 khóa như vậy).
- Nạp tối thiểu đêm nay (bản sao, mục 3 dưới): **2.989 khóa**, **45.577 dòng ghi danh**.

## 2. Đã làm

| Việc | Commit | Kết quả |
|---|---|---|
| 1.2 Tài khoản thử | f3e90d0 | Bảng `app.user_accounts` (migration chạy được nhiều lần, chặn ngoài real/real_v2); provider chỉ dùng khi DEMO_MODE bật; `GET /api/v1/auth/mode`; màn đăng nhập ghi "Chế độ thử nghiệm cho hội đồng"; `Demo-Accounts.ps1 -Init/-Check/-Revoke` qua JAR; `Apply-UserAccounts.ps1` cho owner. Trên bản sao: 2.930 tài khoản hợp lệ (2.906 SV, 24 GV), -Init 137 giây, -Revoke về 0. |
| 1.3 Khoa khác | 86e8d6c | `70_other_faculty.sql` + `Import-RealDataV2.ps1`; dữ liệu ở `realimport.other_courses/other_enrolments` của v2, không đụng `lms.*` vì bản xuất thiếu danh mục khoa khác. Màn Học kỳ: "Có lớp trên LMS, chưa có điểm trong dữ liệu", không mở Điểm cần đạt. |
| 1.4 Rà gọn | fc8b1ed | ~25 chuỗi: "khóa/môn" → "học phần"/"lớp trên LMS"; "ĐTB/TB/TL" → GPA; "Moodle" → "LMS" ở dòng Khác LMS; thêm câu hỏi + Khác LMS cho tab Lớp cố vấn. Test quét chuỗi 12 tệp. |
| 1.5 Test + APK | 4b52f51 | Sửa test công tắc (hỏng sẵn ở lần chạy bản đầy đủ). APK mới, bản cũ ở `prev-eaf36ce3\`. |
| 1.6 Tài liệu | (commit tài liệu) | RESUME_STATE, BAO_CAO_CAI_TIEN_HOI_DONG, SLIDE_SO_LIEU, BAO_CAO_KIEM_THU, HUONG_DAN_DEMO_AN_TOAN, tệp này. |

## 3. lms_mobile_group_real_v2 (trên cụm sao chép 55499, không phải cụm chính)

- Tạo bằng `.\tools\Import-RealDataV2.ps1 -Port 55499 -NoPasswordPrompt` lúc 02:21, 11 giây: chép `lms_mobile_group_real` của bản sao
  (pg_dump, chỉ đọc) rồi chạy `70_other_faculty.sql`. Báo cáo số tổng: `D:\DLU-LMS\RealData\import-v2-report-20261114-022149.txt`.
- Số liệu: 2.989 khóa khoa khác; 45.577 dòng ghi danh (45.510 đang bật); 2.971 sinh viên. Học kỳ: theo tên khóa 26, theo ngày bắt đầu 2.963.
- Đối chiếu học kỳ (`StudentTermV2RealIT`):

| | Thành viên 1 | Thành viên 2 |
|---|---:|---:|
| Học kỳ khớp số học phần và tín chỉ | 9/9 | 10/10 |
| Học phần trong bảng điểm Portal | 57 | 56 |
| Có lớp trên LMS: CNTT + khoa khác | 11 + 17 = 28 | 10 + 18 = 28 |
| Lớp khoa khác ghi danh / chỉ có trên LMS | 34 / 17 | 34 / 16 |
| Trong số "chỉ có trên LMS", trùng mã hoặc tên ở học kỳ khác | 0 | 0 |

## 4. Chưa làm và lý do

- v2 và bảng `app.user_accounts` trên **cụm chính 55432**: cần mật khẩu postgres (agent không gõ, không đọc).
- `Demo-Accounts.ps1 -Init`: owner chưa đặt mật khẩu, cô hướng dẫn chưa duyệt.
- Đăng nhập trên điện thoại, chụp màn hình, đo thời gian mở màn: cần người đăng nhập. Không bật máy ảo đêm nay.
- Thử với Vương và Luật: cần người.
- `GpaPortalCheckIT`, `AccuracyBacktestIT` bỏ qua ở lần chạy đêm nay (cần biến môi trường riêng); lần 13/11 đã đạt.
- Ghi chú: thư mục `Data_11-2026\` và `Data_11-2026.rar` đang có trong thư mục repo (git bỏ qua, không commit). Không xóa; owner quyết định.

## 5. Sáng nay owner làm (theo thứ tự)

1. **Apply-RealViews: không cần.** Đã kiểm 02:05 trên cụm chính: `derived.course_terms` 173/173 khóa có học kỳ,
   `derived.grade_item_weights` 2.452/2.552 mục có trọng số > 0.
2. **Điện thoại:** cắm USB, rồi
   `.\tools\Start-Demo.ps1 -PhysicalDevice -Apk D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk`;
   tự đăng nhập 2212472 và ngaptt; agent chụp vào `D:\DLU-LMS\RealData\screens\gon\` và đo thời gian mở màn (máy ảo đã làm 13/11).
3. **Vương và Luật** thử 6 việc, mỗi người tối đa 5 phút, tự đăng nhập, không hướng dẫn trước.
4. **Tài khoản thử** (chỉ khi cô hướng dẫn đồng ý):
   ```powershell
   .\tools\Apply-UserAccounts.ps1
   .\tools\Test-Backend.ps1 -Package
   $env:DEMO_MODE = 'on'
   $env:DLU_TEST_PASSWORD = Read-Host 'Mật khẩu thử'
   .\tools\Demo-Accounts.ps1 -Init
   .\tools\Demo-Accounts.ps1 -Check
   .\tools\Stop-Demo.ps1; .\tools\Start-Demo.ps1 -PhysicalDevice
   ```
   Xong buổi: `.\tools\Demo-Accounts.ps1 -Revoke; Remove-Item Env:DEMO_MODE, Env:DLU_TEST_PASSWORD`.
5. **Quyết định v2:** muốn có trên cụm chính thì `.\tools\Import-RealDataV2.ps1` (gõ mật khẩu postgres; chỉ đọc bản real).
   Chuyển ứng dụng sang v2 cần sửa thêm `tools\Start-LocalBackend.ps1` (hiện chỉ nhận dev/demo/real) và `DB_URL`: chưa làm, chờ quyết định.

## 6. Trạng thái máy khi dừng

- Cụm chính 55432: **đang chạy** (cửa sổ "DLU Demo - PostgreSQL", khởi động 02:02, phục hồi WAL xong, SELECT 1 = 1). Không có thay đổi nào trên cụm chính.
- Cụm sao chép 55499: **đã dừng** (02:42). Có thêm CSDL `lms_mobile_group_real_v2` và bảng `app.user_accounts` (0 dòng) trên bản sao.
- Daemon Gradle và Kotlin: đã tắt.
