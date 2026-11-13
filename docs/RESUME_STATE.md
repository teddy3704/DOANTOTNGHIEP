# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-13 23:00 (+07) · Branch tinh-gon-sau-bao-ve (cục bộ, KHÔNG push) · Writer: Claude Code
Nguồn việc: TINH GỌN + BỔ SUNG HỢP NHẤT + tin duyệt của owner (mục 1–7) + HỌC KỲ VÀ HỌC PHẦN + GỌN VÀ DỄ HIỂU.
Luật: dữ liệu cá nhân chỉ ở D:\DLU-LMS\RealData; không đọc/gõ mật khẩu; không sửa demo/dev; không sửa vùng lms; không gửi nhắc thật.

## Đã xong
- Owner duyệt (1) trọng số Moodle cho dự báo [8ddf605], (2) GPA dự kiến theo cách Portal [4946bdf], (3) "Độ tin cậy" giữ tắt,
  (4) test bài kiểm tra sửa theo dữ liệu 12/11 [8ddf605], (5) LocalTranscriptService 98,1% dòng [294c7bd],
  (6) cụm chính 55432 đã khởi động lại và phục hồi WAL lúc 21:10 (tiến trình checkpointer mồ côi đã dừng).
- HỌC KỲ: view derived.course_terms (173/173 khóa), API /terms, phần Học kỳ trong tab GPA dự kiến [ce40a7e, facf10e];
  đối chiếu 19/19 học kỳ trên hai bảng điểm thật.
- GỌN: câu hỏi + "Khác LMS" + giới thiệu 3 trang + bớt bước bấm [8c5da47]; tài liệu [297f8d1, dc2a4ff, sau đó].
- Test: mvn 367/0/0/1; flutter analyze sạch; flutter test 392/392. IT trên cụm sao chép 55499: RealDatabaseQueriesIT 6/6,
  TeacherSupportRealIT 4/4, StudentTermRealIT 1/1, GpaPortalCheckIT 2/2, AccuracyBacktestIT 1/1.
- APK bản gọn D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk SHA-256 eaf36ce3…0f94aba (trước: prev-e665e1bb\).

## Đang chặn (cần owner)
1. `.\tools\Apply-RealViews.ps1` trên cụm 55432 (gõ mật khẩu postgres): tạo view 45 (trọng số) + 46 (học kỳ).
   Chưa chạy thì backend trên cụm chính vẫn chia đều trọng số và mọi lớp LMS rơi vào "Chưa xác định học kỳ".
2. Cắm điện thoại → `.\tools\Start-Demo.ps1 -PhysicalDevice -Apk D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk`
   → người thử tự đăng nhập 2212472 và ngaptt → agent chụp D:\DLU-LMS\RealData\screens\gon\ và đo thời gian mở màn.
3. Thử với Vương và Luật (6 việc, ≤ 5 phút/người, tự đăng nhập).
4. Tài khoản thử: TAIKHOAN_DULIEU_PROMPT.md owner nói "dán bên dưới" nhưng chưa có nội dung; hiện có
   tools\Demo-Accounts.ps1 theo mục A3.
5. Quyết định nạp thêm thông tin khóa + ghi danh của 8.884 khóa khoa khác (vào cơ sở dữ liệu MỚI).

NEXT_ACTION: chờ owner làm 1 và 2; rồi chụp màn hình, đo thời gian mở màn, cập nhật SLIDE_SO_LIEU mục 5 và DEMO_DAY_REAL.
NEXT_ACTION_IS_MUTATING: no.

## Sự cố PostgreSQL 13/11 (đã xử lý 22:25)
- 16:40 cụm 55432 sập (0x40010004 = cửa sổ console bị đóng); 21:10 agent khởi động lại TRONG shell của công cụ;
  21:26 agent dừng shell đó (TaskStop) → console mất → tiến trình con lỗi 0xC0000142 → cụm treo ở
  "reinitializing / could not reserve shared memory, error 487". Không phải thiếu RAM (6,3/15,7 GiB trống).
- 22:25: pg_ctl stop -m fast, khởi động lại trong cửa sổ riêng "DLU Demo - PostgreSQL" (như Start-Demo), phục hồi WAL xong,
  SELECT 1 = 1, không lỗi mới. Không sửa cấu hình, không xóa gì trong data.
- QUY TẮC: chỉ khởi động PostgreSQL bằng Start-Demo.ps1 hoặc trong một cửa sổ PowerShell riêng; KHÔNG đóng cửa sổ
  "DLU Demo - PostgreSQL" khi đang dùng; agent KHÔNG chạy pg_ctl start trong shell của công cụ và KHÔNG TaskStop
  shell đang giữ postgres.

## DO_NOT_REPEAT
- Không chạy lại Giai đoạn 1 trừ khi owner muốn số trên cụm chính (`.\tools\Run-Backtest.ps1`, owner gõ mật khẩu).
- Không import lại, không chép dữ liệu vào repo. CẤM push.
- Nhắc riêng / Nhắc cả nhóm chỉ bấm Hủy. Demo-Accounts -Init chỉ khi cô hướng dẫn đồng ý; xong buổi -Revoke.
- Cụm 55499 (D:\DLU-LMS\RealData\pgtest) là bản sao dùng một lần, trust; đã có view 45 và 46. Không dừng shell đang giữ
  postgres bằng TaskStop (Windows kết thúc tiến trình con → cụm treo ở "reinitializing").
