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
- **Ứng dụng bản gọn:** sinh viên 4 tab (Tổng quan, Điểm cần đạt, GPA dự kiến, Cá nhân); giảng viên Cần hỗ trợ, Dự báo qua môn,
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

### 5.3 Số liệu (nguồn và phạm vi)

| Số liệu | Giá trị | Nguồn, phạm vi |
|---|---|---|
| Kiểm thử backend | 387 lượt chạy: 386 đạt, 0 không đạt, 1 bỏ qua | `.\tools\Test-Backend.ps1` (mvn clean test), 14/11 |
| Kiểm thử ứng dụng | 426/426 bản gọn, 426/426 bản đầy đủ; `flutter analyze` không có vấn đề | `flutter test --machine --coverage`, `flutter test --dart-define=APP_MODE=day_du`, 14/11, commit abc0aed |
| E2E trên máy ảo, 7 tình huống | 3 lượt cuối (bc1–3) trên APK cuối: mỗi lượt 7/7 PASS, 0 lần chạm lại | `tools\Run-E2E.ps1`, `D:\DLU-LMS\RealData\e2e\bc1..3-14-11\result.json`; lịch sử đầy đủ (cả lượt hỏng) ở `BAO_CAO_KIEM_THU.md` mục 9 |
| Độ bao phủ màn giảng viên | `teacher_gon.dart` 96,3% (trước 59,5%) | lcov của lần chạy 426/426 |
| Độ chính xác cảnh báo (tập CHÍNH, mốc 1/3) | mức Đỏ không đạt 65,2% so với tỉ lệ chung 18,9% | `DANH_GIA_DO_CHINH_XAC.md`, lần chạy 13/11 trên bản sao |
| Dự báo qua môn (tập CHÍNH) | Chắc qua 0 em không đạt (0/6 ở mốc 1/3, 0/8 ở mốc 1/2) | `DANH_GIA_DO_CHINH_XAC.md`, chạy lại 14/11 |
| Số lần bấm trước → sau | điểm cần đạt 4 → 2; GPA nếu được B rồi xóa 6 → 3; GV: ai cần giúp 3 → 0 | widget test `gon_mode_test.dart` nhóm "Số lần bấm"; "trước" là bản đầy đủ |
| Thời gian mở màn (máy ảo) | xem 6.2 | `Run-E2E.ps1`, cận trên, sai số khoảng 2,3 giây |
| Tài khoản thử | 4 tài khoản theo kịch bản (3 SV, 1 GV) trong `AUTH_REAL`; `app.user_accounts` chưa có trên cụm chính | `.local\backend.json` (git bỏ qua); 2.930 người dùng hợp lệ (2.906 SV, 24 GV) đo trên bản sao 14/11 |
| Khoa khác (v2) | trên bản sao: 2.989 học phần, 45.577 dòng ghi danh; 19/19 học kỳ vẫn khớp | `StudentTermV2RealIT` trên bản sao 14/11; chưa có trên cụm chính |

### 5.4 Chưa xong (nêu thẳng)

- `lms_mobile_group_real_v2` và bảng `app.user_accounts` trên cụm chính: cần quyền quản trị PostgreSQL (owner chạy
  `.\tools\Import-RealDataV2.ps1`, `.\tools\Test-RealV2.ps1`, `.\tools\Apply-UserAccounts.ps1`). Ứng dụng vẫn dùng `lms_mobile_group_real`.
- Chưa thử trên điện thoại thật; chưa có kết quả Vương và Luật tự thử 6 việc.
- (Đã xong) độ bao phủ màn giảng viên: 96,3%. Khi viết test đã phát hiện và sửa lỗi: quay lại từ màn ghi chú và nút "Thử lại"
  (3 màn) gọi `setState` trả về Future, bản debug báo lỗi và không tải lại.

## 6. Demo sản phẩm (5 phút, máy ảo Android)

### 6.1 Kịch bản

Chuẩn bị: `.\tools\Start-Demo.ps1 -Database real` (PostgreSQL, máy chủ, máy ảo, cài APK). Người demo tự gõ mật khẩu thử.
Không bấm Gửi, Nhắc N SV hay Xuất CSV. Chi tiết từng câu nói: `docs/KICH_BAN_DEMO_90_GIAY.md`.

| Phút | Vai trò | Thao tác | Ảnh (ngoài Git, `D:\DLU-LMS\RealData\screens\gon\`) |
|---|---|---|---|
| 0:00–0:30 | Sinh viên | Đăng nhập bằng MSSV; Tổng quan: cảnh báo cao nhất, nguyên nhân, việc ưu tiên | `01-sv-tong-quan.png` |
| 0:30–1:15 | Sinh viên | Chạm cảnh báo: "Vì sao ở mức này", "Làm gì để lên mức tốt hơn" | `02-sv-vi-sao.png` |
| 1:15–1:45 | Sinh viên | Tab Điểm cần đạt: cần trung bình bao nhiêu ở các bài còn lại | `03-sv-diem-can-dat.png` |
| 1:45–2:45 | Sinh viên | Tab GPA dự kiến: học kỳ hiện tại, chọn B cho học phần Desktop, xem GPA đổi, Xóa giả định | `04-sv-hoc-ky.png`, `05-sv-gpa-chon-B.png` |
| 2:45–3:00 | Sinh viên | Cá nhân, Đăng xuất | `06-sv-ca-nhan.png` |
| 3:00–3:30 | Giảng viên | Đăng nhập; bật Chế độ trình chiếu; Cần hỗ trợ ("SV nn", nguyên nhân) | `07-gv-can-ho-tro.png` |
| 3:30–4:15 | Giảng viên | Chi tiết một em mức Đỏ; Nhắc riêng → đọc lời soạn sẵn → **Hủy** | `08-gv-chi-tiet.png`, `09-gv-nhac-rieng.png` |
| 4:15–5:00 | Giảng viên | Dự báo qua môn: các nhóm, "Chưa có điểm" | `10-gv-du-bao.png` |

Ảnh chụp từ APK cuối (`dfbfe8a3…`), lượt E2E `bc1-14-11`. Ảnh giảng viên chụp khi đã bật Chế độ trình chiếu, runner kiểm không
còn số 7 chữ số trên màn. Ảnh sinh viên là dữ liệu của chính thành viên nhóm (không có tên, không có MSSV trên màn).

### 6.2 Thời gian mở màn trên máy ảo

Phương pháp: `Run-E2E.ps1` đo từ lúc chạm đến lúc `uiautomator dump` đầu tiên thấy nội dung chính của màn. Mỗi lần dump mất
2,2–2,4 giây, nên số dưới đây là **cận trên** với độ phân giải khoảng 2,3 giây (màn sẵn sàng ngay ở lần dump đầu vẫn ghi ~2,3 s).
Không phải thời gian API. "Lần đầu" là lượt đầu tiên sau khi bật máy chủ (`chot1`, APK 63afdceb, cùng mã tải dữ liệu của các màn này); "lần sau" là
trung vị 3 lượt cuối `bc1–3` (APK cuối dfbfe8a3).
Máy ảo Pixel x86_64 trên máy của nhóm, máy chủ local; điện thoại thật chưa đo.

| Màn | Lần đầu (ms) | Lần sau (ms) |
|---|---:|---:|
| Đăng nhập sinh viên → Tổng quan | 5.734 | 5.521 |
| Chi tiết cảnh báo | 2.357 | 2.365 |
| Tab Điểm cần đạt | 5.668 | 4.651 |
| Tab GPA dự kiến | 7.642 | 7.357 |
| Tab Cá nhân | 4.553 | 4.559 |
| Đăng nhập giảng viên → Cần hỗ trợ | 11.891 | 4.978 |
| Chi tiết sinh viên (giảng viên) | 2.362 | 2.372 |
| Mở Nhắc riêng | 4.652 | 4.531 |
| Tab Dự báo qua môn | 8.532 | 4.928 |

## 7. Việc tiếp theo

Đây là kế hoạch, chưa phải việc đã làm.

- **Tiến (nhóm trưởng):** chạy `Import-RealDataV2.ps1` + `Test-RealV2.ps1` trên cụm chính và quyết định bật v2; tạo bảng
  `app.user_accounts` khi cô hướng dẫn đồng ý; ghép slide từ `SLIDE_SO_LIEU.md`; chạy lại E2E trước buổi báo cáo.
- **Vương (phía sinh viên):** tự đăng nhập trên điện thoại thật, thử 6 việc (không quá 5 phút, không hướng dẫn trước), ghi chỗ
  khựng lại; đo thời gian mở màn trên điện thoại; rà lại câu chữ màn sinh viên.
- **Luật (phía giảng viên):** thử luồng Cần hỗ trợ → chi tiết → Nhắc riêng → Hủy → Dự báo qua môn trên điện thoại thật; rà định
  nghĩa nhóm dự báo (nhất là "Chưa có điểm"); đo thời gian mở màn giảng viên trên điện thoại.
