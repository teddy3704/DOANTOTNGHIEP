# Báo cáo tiến độ lần 2 (Thứ Ba 17/11/2026)

Đề tài: **Xây dựng ứng dụng di động và hỗ trợ học tập trên nền tảng LMS** (Trường Đại học Đà Lạt, Khoa Công nghệ Thông tin).
Nhóm: Tiến (nhóm trưởng), Vương, Luật. Tài liệu chỉ chứa số tổng và ví dụ ẩn danh; dữ liệu thật và ảnh nằm ngoài Git
(`D:\DLU-LMS\RealData`). Số liệu đo ngày 14/11/2026 trên nhánh `tinh-gon-sau-bao-ve`, trừ chỗ ghi khác.

## 1. Giới thiệu đề tài

Sinh viên và giảng viên dùng LMS (Moodle) để nộp bài, làm bài kiểm tra và xem điểm, còn Portal đào tạo giữ bảng điểm và GPA.
Hai hệ thống tách rời: sinh viên không biết mình đang có nguy cơ ở học phần nào, cần bao nhiêu điểm ở các bài còn lại, GPA sẽ ra
sao; giảng viên không thấy ngay ai cần giúp và vì sao. Đề tài làm một ứng dụng Android (Flutter) và máy chủ (Spring Boot,
PostgreSQL) đọc dữ liệu LMS và bảng điểm Portal, rồi trả lời các câu hỏi đó. Ứng dụng **không thay** LMS: nộp bài, làm bài kiểm
tra, chấm điểm vẫn trên LMS; ứng dụng chỉ mở đúng bài trên LMS.

## 2. Mục tiêu đề tài

1. Cảnh báo sớm có lý do: mức Xanh, Vàng, Đỏ theo quy tắc tính điểm công khai, kèm "Vì sao ở mức này" và "Làm gì để lên mức tốt hơn".
2. Điểm cần đạt và GPA dự kiến: tính ngược điểm cần ở các bài còn lại (trọng số Moodle), GPA dự kiến theo cách Portal tính.
3. Hỗ trợ giảng viên: danh sách sinh viên cần hỗ trợ ở mọi học phần đang dạy, dự báo qua môn theo nhóm, lời nhắc soạn sẵn.
4. Gọn, dễ hiểu trên điện thoại; bảo vệ dữ liệu cá nhân (giảng viên chỉ thấy MSSV hoặc "SV nn", chỉ lớp mình dạy).

## 3. Nội dung thực hiện

- **Dữ liệu thật:** bản xuất Moodle 11/2026 của Khoa CNTT (173 học phần trên LMS), nạp vào `lms_mobile_group_real`
  (`tools\Import-RealData.ps1`); bảng điểm Portal do sinh viên tự nhập (tệp ngoài repo).
- **Máy chủ:** REST `/api/v1`, JWT 1 giờ, kiểm tra danh tính theo đường dẫn (403 khi xem dữ liệu người khác), khóa tạm sau 5 lần
  đăng nhập sai, log không có mật khẩu hay mã đăng nhập.
- **Ứng dụng bản gọn:** sinh viên 4 tab (Tổng quan, Điểm cần đạt, GPA dự kiến, Cá nhân); giảng viên Cần hỗ trợ, Dự báo qua môn, Phân tích (17/11),
  Lớp cố vấn (chỉ cố vấn). Mỗi màn chính có một câu hỏi và một dòng ⓘ "Khác LMS".
- **Kiểm thử:** kiểm thử đơn vị/tích hợp backend, widget test Flutter, kiểm thử trên cụm sao chép dữ liệu thật, và từ 14/11
  kiểm thử đầu-cuối (E2E) trên máy ảo Android qua giao diện thật (`tools\Run-E2E.ps1`).

## 4. Kết quả dự kiến

- Ứng dụng chạy trên điện thoại Android với dữ liệu thật của khoa, cho cả sinh viên và giảng viên.
- Báo cáo kiểm thử theo trường hợp kiểm thử và lượt chạy, đánh giá độ chính xác của cảnh báo và dự báo trên dữ liệu thật.
- Kịch bản demo 5 phút, hướng dẫn demo an toàn (không lộ MSSV, không gửi nhắc thật).

## 5. Tiến độ và thay đổi so với lần 1

### 5.1 Góp ý của hội đồng ngày 13/11 và cách xử lý (nguồn: `docs/BAO_CAO_CAI_TIEN_HOI_DONG.md`)

| Góp ý | Đã làm | Bằng chứng |
|---|---|---|
| Quá nhiều chức năng, dàn trải | Bản gọn mặc định (`APP_MODE`): SV 4 tab, GV 2–3 tab; chức năng phụ vào Cá nhân | `test/gon_mode_test.dart` (4 tab, không lối vào chức năng ẩn) |
| Phải đào sâu điểm nổi trội | "Vì sao ở mức này" có số, "Làm gì để lên mức tốt hơn" tính bằng RiskScore, "Cách tính" của điểm cần đạt, dự báo qua môn có định nghĩa nhóm | `docs/BAO_CAO_KIEM_THU.md` mục 1–3 |
| Kiểm thử chỉ đưa số lượng | Báo cáo theo trường hợp kiểm thử + lượt chạy; độ bao phủ; đánh giá độ chính xác trên dữ liệu thật; nay thêm E2E trên máy ảo | `docs/BAO_CAO_KIEM_THU.md`, `docs/DANH_GIA_DO_CHINH_XAC.md` |
| (Giảng viên) mỗi học kỳ phải đủ học phần | Màn Học kỳ ghép bảng điểm Portal và lớp LMS | `StudentTermRealIT`: 19/19 học kỳ của 2 bảng điểm thật khớp |

### 5.2 Thay đổi từ 13/11 đến nay

- **13–14/11:** dự báo dùng trọng số Moodle (khớp 99,82% với Moodle); GPA dự kiến theo cách Portal; màn Học kỳ; rà thuật ngữ
  (một tên cho mỗi thứ, không viết tắt); tài khoản thử cho hội đồng (`DEMO_MODE`, chưa bật trên cụm chính, xem 5.4).
- **14/11, chạy thật trên máy ảo, đăng nhập qua giao diện**, phát hiện và sửa:
  1. Dự báo qua môn xếp sinh viên **chưa có bài nào được chấm** vào "An toàn" (một lớp: 124/124 em "An toàn", trái với màn
     Cần hỗ trợ). Nay là nhóm "Chưa có điểm". Chạy lại đánh giá: nhóm An toàn ở tập CHÍNH mốc 1/3 từ 16,3% xuống 11,3% không đạt.
  2. Mục tiêu xếp loại GPA ghi "cần 13,32" (vượt thang 4) khi không còn khả thi: nay chỉ ghi khi khả thi, kèm "/ 4".
  3. Nút "Chế độ demo" vẫn hiện trên dữ liệu thật khi lời gọi kiểm tra máy chủ chậm (máy chủ vẫn chặn, 403): nay mặc định ẩn.
  4. Tổng quan có 5 thẻ trước khi cuộn: ba việc ưu tiên gộp một thẻ, còn 3 thẻ.
  5. Danh sách Cần hỗ trợ ghi tên ngắn trên LMS (khó hiểu): nay ghi tên học phần đầy đủ như màn chi tiết.
  6. Chip "Trung bình" trông như nút bấm: nay là dòng "Xếp loại dự kiến: …".
  7. (Khi viết test giảng viên) `setState` trả về Future ở 4 chỗ: ghi chú không tải lại sau khi đóng màn ghi chú, nút "Thử lại"
     báo lỗi ở bản debug. Đã sửa, có test.
  8. (Khi đăng nhập một tài khoản ngoài 4 tài khoản demo) Tổng quan ghi "1 khóa Xanh": nay "1 học phần Xanh"; phép quét thuật
     ngữ nay quét cả các tệp model (tìm thêm 2 chuỗi).
- **14/11 chiều, độ tin cậy của kiểm thử:** runner E2E đối chiếu từng tình huống với nguồn độc lập (DB, dữ liệu API thô tính
  lại), kiểm exit code của psql/ADB, không còn coi kết quả rỗng là "không đổi", lưu ảnh riêng từng lượt và loại ảnh trắng/đóng
  băng. Tài khoản thử cho **toàn bộ** người dùng hợp lệ (2.930), mỗi lần đăng nhập máy chủ kiểm lại trong DB.
- **Dữ liệu cá nhân:** không còn MSSV, tên đăng nhập hay id người dùng thật trong các tệp thuộc Git (quét 599 tệp: 0); tài liệu
  dùng bí danh SV-A, SV-B, SV-C, GV-A. Các commit cũ vẫn còn, không viết lại lịch sử.

### 5.3 Số liệu (nguồn và phạm vi)

| Số liệu | Giá trị | Nguồn, phạm vi |
|---|---|---|
| Kiểm thử backend | 393 lượt chạy: 392 đạt, 0 không đạt, 1 bỏ qua | `mvn test` chạy lại 17/11 (14/11: `Test-Backend.ps1 -Package`, cùng số) |
| Kiểm thử ứng dụng | 436/436 bản gọn, 436/436 bản đầy đủ; `flutter analyze` không có vấn đề | `flutter test`, `--dart-define=APP_MODE=day_du`, chạy lại 17/11 ở commit 9ad3edf (14/11: 430/430 ×2 ở 286c78c) |
| Kiểm thử công cụ DB của runner | 10/10 | `tools\e2e\Test-DbCheck.ps1` (psql giả, không đụng DB) |
| E2E trên máy ảo, 7 tình huống | 3 lượt nghiệm thu nt1–3 trên APK cuối: mỗi lượt 7/7 PASS, 0 chạm/gõ lại | `tools\Run-E2E.ps1` (e2e-3), `D:\DLU-LMS\RealData\e2e\nt1..3-14-11\result.json`; lịch sử đầy đủ (cả lượt hỏng) ở `BAO_CAO_KIEM_THU.md` mục 9 |
| Độ bao phủ dòng | `teacher_gon.dart` 96,3% (trước 59,5%); `student_gon.dart` 80,8% (trước 76,8%) | lcov của lần chạy 430/430 |
| Độ chính xác cảnh báo (tập CHÍNH, mốc 1/3) | mức Đỏ không đạt 65,2% so với tỉ lệ chung 18,9% | `DANH_GIA_DO_CHINH_XAC.md`, 8 khóa, 280 lượt SV, lần chạy 13/11 trên bản sao |
| Dự báo qua môn (tập CHÍNH) | Chắc qua 0 em không đạt (0/6 ở mốc 1/3, 0/8 ở mốc 1/2) | `DANH_GIA_DO_CHINH_XAC.md`, chạy lại 14/11; mẫu nhỏ, không phải bảo đảm cho mọi sinh viên |
| Số lần bấm trước → sau | điểm cần đạt 4 → 2; GPA nếu được B rồi xóa 6 → 3; GV: ai cần giúp 3 → 0 | widget test `gon_mode_test.dart` nhóm "Số lần bấm"; "trước" là bản đầy đủ |
| 6 việc của người dùng, đo trên máy ảo (15/11) | 21 ĐẠT, 0 KHÔNG ĐẠT, 3 KHÔNG ÁP DỤNG (GPA cho SV không có bảng điểm Portal); bấm đo được = thiết kế: 0 / 2 / 3 / 1 (SV), 0 / 2 (GV); 5 SV, 2 GV | `tools\Run-SixTasks.ps1`, `D:\DLU-LMS\RealData\sau-viec\`; agent tự bấm, không phải thử với người mới (`BAO_CAO_CAI_TIEN_HOI_DONG.md`) |
| Thời gian mở màn (máy ảo) | xem 6.2 | `Run-E2E.ps1`, cận trên, độ phân giải khoảng 2,3 giây |
| Người dùng hợp lệ | 2.930 (2.906 SV có MSSV 7 chữ số duy nhất và đang ghi danh; 24 GV đang dạy) trên 2.996 người dùng | truy vấn tổng hợp trên `lms_mobile_group_real`, 14/11 |
| Đã cấu hình tài khoản thử | 2.930/2.930 (tệp local, `DEMO_MODE`); hash khớp 2.930/2.930 | `.\tools\Demo-Accounts.ps1 -Check` |
| Đã kiểm chứng đăng nhập | API: 2.930/2.930 (2.906 SV, 24 GV); giao diện máy ảo: 4 tài khoản (1 SV + 1 GV của kịch bản, 1 SV + 1 GV khác) | `.\tools\Verify-DemoAccounts.ps1`; `Run-E2E.ps1` (nt1–3, nt-khac) |
| Khoa khác (v2) | trên bản sao: 2.989 học phần, 45.577 dòng ghi danh; 19/19 học kỳ vẫn khớp | `StudentTermV2RealIT` trên bản sao 14/11; **chưa có trên cụm chính** |

### 5.4 Chưa xong (nêu thẳng)

- **BLOCKED: thiếu credential quản trị PostgreSQL** cho thao tác tạo `lms_mobile_group_real_v2` và bảng `app.user_accounts` trên
  cụm chính. Ứng dụng vẫn dùng `lms_mobile_group_real`; tài khoản thử dùng tệp local thay cho bảng. Bước tối thiểu: owner chạy
  `.\tools\Set-PgAdminCredential.ps1` (gõ mật khẩu postgres một lần vào ô ẩn); sau đó `.\tools\Complete-AdminSteps.ps1 -NonInteractive`.
- 66 người dùng không có tài khoản thử: 52 SV không có MSSV 7 chữ số hợp lệ, 14 người không có vai trò SV hay GV
  (14 SV đồng thời là GV được cấp tài khoản GV). Không ai bị xóa hay khóa.
- Chưa thử trên điện thoại thật (owner quyết định 15/11: thử trên máy ảo là đủ). 6 việc đã chạy trên máy ảo do agent bấm
  (21 ĐẠT); chưa có người mới tự thử, nên chưa biết chỗ người dùng khựng lại.
- Điểm cần đạt có bài đã chấm: đã kiểm trên máy ảo 15/11 (một học phần 1/13 bài đã chấm 100%: cần 45,8% ở 12 bài, tính lại
  45,85%); lượt nghiệm thu 7 tình huống 14/11 vẫn chỉ gặp trường hợp chưa chấm.

## 6. Demo sản phẩm (5 phút, máy ảo Android)

### 6.1 Kịch bản

Chuẩn bị: `.\tools\Start-Demo.ps1 -Database real` (PostgreSQL, máy chủ, máy ảo, cài APK). Người demo tự gõ mật khẩu thử.
Không bấm Gửi, Nhắc N SV hay Xuất CSV. Chi tiết từng câu nói: `docs/KICH_BAN_DEMO_90_GIAY.md`.

| Phút | Vai trò | Thao tác | Ảnh (ngoài Git, `D:\DLU-LMS\RealData\screens\gon\nt1-14-11\`) |
|---|---|---|---|
| 0:00–0:30 | Sinh viên | Đăng nhập bằng MSSV; Tổng quan: cảnh báo cao nhất, nguyên nhân, việc ưu tiên | `01-sv-tong-quan.png` |
| 0:30–1:15 | Sinh viên | Chạm cảnh báo: "Vì sao ở mức này", "Làm gì để lên mức tốt hơn" | `02-sv-vi-sao.png` |
| 1:15–1:45 | Sinh viên | Tab Điểm cần đạt: cần trung bình bao nhiêu ở các bài còn lại | `03-sv-diem-can-dat.png` |
| 1:45–2:45 | Sinh viên | Tab GPA dự kiến: học kỳ hiện tại, chọn B cho học phần Desktop, xem GPA đổi, Xóa giả định | `04-sv-hoc-ky.png`, `05-sv-gpa-chon-B.png` |
| 2:45–3:00 | Sinh viên | Cá nhân, Đăng xuất | `06-sv-ca-nhan.png` |
| 3:00–3:30 | Giảng viên | Đăng nhập; bật Chế độ trình chiếu; Cần hỗ trợ ("SV nn", nguyên nhân) | `07-gv-can-ho-tro.png` |
| 3:30–4:15 | Giảng viên | Chi tiết một em mức Đỏ; Nhắc riêng → đọc lời soạn sẵn → **Hủy** | `08-gv-chi-tiet.png`, `09-gv-nhac-rieng.png` |
| 4:15–5:00 | Giảng viên | Dự báo qua môn: các nhóm, "Chưa có điểm" | `10-gv-du-bao.png` |

Ảnh chụp từ APK cuối (`42d651ed…`, commit 286c78c), lượt E2E `nt1-14-11` (mỗi lượt nt1–3 có thư mục ảnh riêng). Ảnh giảng
viên chụp khi đã bật Chế độ trình chiếu, runner kiểm không còn số 7 chữ số trên màn. Ảnh sinh viên là dữ liệu của chính thành viên
nhóm (không tên, không MSSV trên màn). Runner loại ảnh trùng ảnh trước và ảnh gần như một màu (màn không vẽ); đó không phải bằng
chứng màn vẽ đúng, nên ảnh đã được xem lại bằng mắt.

### 6.2 Thời gian mở màn trên máy ảo

Phương pháp: `Run-E2E.ps1` đo từ lúc chạm đến lúc `uiautomator dump` đầu tiên thấy nội dung chính của màn. Mỗi lần dump mất
2,2–2,4 giây, nên số dưới đây là **cận trên** với độ phân giải khoảng 2,3 giây (màn sẵn sàng ngay ở lần dump đầu vẫn ghi ~2,3 s).
Không phải thời gian API. "Lần đầu" là lượt nt1 (lượt đầu sau khi bật máy chủ); "lần sau" là nt2 và nt3. Cùng máy ảo, cùng APK
`42d651ed`, cùng máy chủ local, `DEMO_MODE` bật. Không so với các lần đo cũ (khác APK và runner). Điện thoại thật chưa đo.

| Màn | Lần đầu nt1 (ms) | nt2 (ms) | nt3 (ms) |
|---|---:|---:|---:|
| Đăng nhập sinh viên → Tổng quan | 5.740 | 6.506 | 5.935 |
| Chi tiết cảnh báo | 2.460 | 2.552 | 2.440 |
| Tab Điểm cần đạt | 6.205 | 4.830 | 4.736 |
| Tab GPA dự kiến | 7.501 | 7.353 | 7.382 |
| Tab Cá nhân | 4.598 | 4.585 | 4.621 |
| Đăng nhập giảng viên → Cần hỗ trợ | 11.934 | 5.086 | 4.982 |
| Chi tiết sinh viên (giảng viên) | 2.349 | 2.355 | 2.355 |
| Mở Nhắc riêng | 4.636 | 4.631 | 4.626 |
| Tab Dự báo qua môn | 8.937 | 4.965 | 5.087 |

## 7. Việc tiếp theo

Đây là kế hoạch, chưa phải việc đã làm.

- **Tiến (nhóm trưởng):** chạy `Set-PgAdminCredential.ps1` (một lần) để agent hoàn tất v2 và `app.user_accounts`
  (`Complete-AdminSteps.ps1`); quyết định bật v2 khi `Test-RealV2` đạt 19/19; ghép slide từ `SLIDE_SO_LIEU.md`; chạy lại E2E
  trước buổi báo cáo.
- **Vương (phía sinh viên):** rà lại câu chữ màn sinh viên theo ảnh `RealData\sau-viec\` (6 việc đã chạy trên máy ảo 15/11;
  thử trên điện thoại không còn bắt buộc theo quyết định của owner).
- **Luật (phía giảng viên):** rà định nghĩa nhóm dự báo (nhất là "Chưa có điểm") và lời nhắc soạn sẵn theo ảnh việc 5–6.
