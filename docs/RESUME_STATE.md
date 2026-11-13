# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-13 20:10 (+07) · Branch tinh-gon-sau-bao-ve (cục bộ, KHÔNG push) · Writer: Claude Code
Nguồn việc: TINH GỌN VÀ ĐÀO SÂU + BỔ SUNG HỢP NHẤT (owner, sau buổi báo cáo 13/11). Bản quyết định cuối: BỔ SUNG HỢP NHẤT.
Luật: dữ liệu cá nhân chỉ ở D:\DLU-LMS\RealData; không đọc/gõ mật khẩu; không sửa demo/dev; không sửa vùng lms; không gửi nhắc thật.

## Đã xong (commit cục bộ)
- 327743a RESUME_STATE trước khi tạo nhánh. .pptx đã chuyển sang D:\DLU-LMS\Slides\.
- cfdeb7e Giai đoạn 1: tools\Run-Backtest.ps1 (chỉ đọc, một lệnh), docs\DANH_GIA_DO_CHINH_XAC.md; báo cáo đầy đủ ở
  D:\DLU-LMS\RealData\danh-gia\danh-gia-do-chinh-xac.md (chạy trên cụm sao chép 55499).
- b6dc19f backend: /support, RiskImprovement (kịch bản lên mức), thresholds, JaCoCo.
- fee98c8 bản gọn APP_MODE=gon (mặc định): SV 4 tab, GV Cần hỗ trợ / Dự báo / Lớp cố vấn; MSSV mặc định, chế độ trình chiếu,
  force-anonymize (Start-Demo -ForceAnonymize).
- a3f8cc0 test case trọng tâm, tools\Demo-Accounts.ps1 (DEMO_MODE), tools\Measure-Gon.ps1, -NoCacheWarm.
- Commit tài liệu: BAO_CAO_CAI_TIEN_HOI_DONG, DIEM_MOI_SO_VOI_MOODLE, KICH_BAN_DEMO_90_GIAY, BAO_CAO_KIEM_THU,
  HUONG_DAN_DEMO_AN_TOAN, SLIDE_SO_LIEU.
- Test: mvn 353/0/0/1; flutter analyze sạch; flutter test 374/374. APK bản gọn
  D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk SHA-256 e665e1bb…c99c26 (trước: prev-2c808aa3\).

## Đang chặn (cần owner)
- **Cụm PostgreSQL chính 127.0.0.1:55432 đã sập lúc 16:40** (checkpointer bị Windows kết thúc, 0x40010004). Postmaster đã chết,
  còn một tiến trình con mồ côi `postgres.exe --forkchild="checkpointer"` giữ cổng 55432, nên backend không kết nối được.
  Agent bị chặn quyền khi định dừng tiến trình này. Owner: dừng tiến trình mồ côi đó (hoặc khởi động lại máy), rồi
  `.\tools\Use-LocalPostgres.ps1 -Action Start`. PostgreSQL tự phục hồi từ WAL.
- Chưa cài APK mới lên máy, chưa chụp ảnh D:\DLU-LMS\RealData\screens\gon\, chưa đo thời gian mở màn: cần cụm chính
  và người thử tự đăng nhập 2212472 / ngaptt.
- Chờ owner duyệt:
  (1) dự báo dùng trọng số aggregationcoef2 (lệch ≤ 5 điểm %: 64,3% → 92,8%);
  (2) mô phỏng GPA đang cộng học phần F vào mẫu số;
  (3) dòng "Độ tin cậy" (đang tắt, tập CHÍNH 280 < 300 lượt);
  (4) sửa test cũ RealDatabaseQueriesIT.quizzesHaveNoCloseTime…

NEXT_ACTION: owner khởi động lại cụm 55432 → Start-Demo -PhysicalDevice (hoặc máy ảo) → cài APK e665e1bb → tự đăng nhập →
agent đi các màn, chụp vào screens\gon\, đo thời gian mở màn, cập nhật SLIDE_SO_LIEU mục 5 và DEMO_DAY_REAL.
NEXT_ACTION_IS_MUTATING: no (chỉ cài APK lên thiết bị thử).

## DO_NOT_REPEAT
- Không chạy lại Giai đoạn 1 trừ khi owner muốn số trên cụm chính (`.\tools\Run-Backtest.ps1`, owner gõ mật khẩu).
- Không import lại, không chép dữ liệu vào repo. CẤM push.
- Nhắc riêng / Nhắc cả nhóm chỉ bấm Hủy. Demo-Accounts -Init chỉ khi cô hướng dẫn đồng ý; xong buổi -Revoke.
- Cụm 55499 (D:\DLU-LMS\RealData\pgtest) là bản sao dùng một lần, trust; chỉ dùng cho kiểm thử/đo.
