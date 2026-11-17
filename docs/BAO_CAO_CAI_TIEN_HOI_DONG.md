# Báo cáo cải tiến theo góp ý của hội đồng (sau buổi báo cáo 13/11/2026)

Nhánh cục bộ `tinh-gon-sau-bao-ve`, không push. Không dữ liệu cá nhân trong tài liệu này.

## Góp ý và cách xử lý

| Góp ý | Vấn đề tìm thấy | Thay đổi | Trước | Sau |
|---|---|---|---|---|
| 1. Quá nhiều chức năng, dàn trải trên điện thoại | Sinh viên có 5 tab. Trang chủ có khoảng 10 khối (chỉ số, kế hoạch hôm nay, học tập trung, thẻ ghi nhớ, gợi ý, tiếp tục học, danh sách khóa…). Chi tiết khóa có 5 tab. Nhiều màn làm lại việc LMS đã có | Công tắc `APP_MODE` (`lib/core/app_features.dart`), mặc định bản gọn. Không xóa code | SV: 5 tab, chi tiết khóa 5 tab. GV: 3 tab, chi tiết khóa 5 tab | SV: 4 tab (Tổng quan, Điểm cần đạt, GPA dự kiến, Cá nhân). Tiện ích phụ nằm trong Cá nhân. GV: Cần hỗ trợ, Dự báo qua môn, Lớp cố vấn (chỉ cố vấn). Không còn chi tiết khóa kiểu LMS |
| 2. Phải đào sâu điểm nổi trội | Cảnh báo chỉ có danh sách lý do. Điểm cần đạt không giải thích cách tính. Giảng viên phải mở từng khóa mới thấy ai cần hỗ trợ | Bảng "Vì sao ở mức này" có ngưỡng lấy từ máy chủ. "Làm gì để lên mức tốt hơn" tính bằng chính `RiskScore`. Thêm "Cách tính" của điểm cần đạt và GPA dự kiến. Dự báo có định nghĩa từng nhóm và nhắc cả nhóm. Cần hỗ trợ gộp mọi khóa, hiện theo MSSV | Lý do dạng văn bản | Có số: dấu hiệu, giá trị, điểm cộng, tổng, ngưỡng; kịch bản "từ 90 xuống 15, lên Xanh" |
| 3. Kiểm thử chỉ đưa số lượng | "327 ca" không nói gì về chất lượng | Trình bày theo ba điểm nổi bật bằng trường hợp kiểm thử (test case) có đầu vào, mong đợi, thực tế, tên test. Thêm độ bao phủ mã, hiệu năng và **đánh giá độ chính xác trên dữ liệu thật** | 327 "ca" | 353 + 374 lượt chạy, đều đạt. RiskScore và RiskImprovement được chạy 100% số dòng. Chạy lại giữa khóa trên 91 khóa đã kết thúc |

## Vấn đề tìm thấy khi đánh giá trên dữ liệu thật và cách đã xử lý (owner duyệt 13/11)

1. **Dự báo chia đều các bài** → **đã sửa:** dự báo nay dùng trọng số Moodle (`aggregationcoef2`). Tỉ lệ lượt có điểm hiện có
   lệch không quá 5 điểm % so với Moodle tăng từ 64,3% lên 92,8% (`DANH_GIA_DO_CHINH_XAC.md`). Trên cụm nhóm, owner cần chạy
   `tools\Apply-RealViews.ps1` một lần.
2. **Cảnh báo bắt được khoảng 4–5 trên 10 em không đạt.** Không đổi ngưỡng, vì không có ngưỡng nào tốt hơn rõ rệt.
   Dòng "Độ tin cậy" trong ứng dụng giữ tắt.
3. **Mô phỏng GPA cộng học phần F vào mẫu số** → **đã sửa** theo cách Portal tính GPA tích lũy. Ví dụ đã kiểm tay
   (GPA hiện tại, GPA khi chọn B cho học phần học cải thiện, điểm cần cho xếp loại Khá) vẫn khớp, vì không có học phần F.
4. **Điểm tổng khóa trong bản xuất:** `grademax` không cùng thang với `finalgrade`. Bộ đánh giá dùng `rawgrademax`.
5. **Bài kiểm tra có hạn đóng** (bản xuất ngày 12/11, đã có trên cụm nhóm): 116/150 bài kiểm tra có hạn đóng.
   Bài kiểm tra quá hạn nay được tính như bài tập. Ở học kỳ hiện tại, 108 lượt sinh viên trong khóa có cảnh báo chỉ vì bài kiểm tra quá hạn.
   Test cũ đã sửa cho đúng dữ liệu mới.
6. **Độ bao phủ của `LocalTranscriptService`:** tăng từ 47,3% lên 98,1% số dòng.

## Góp ý thêm của giảng viên: mỗi học kỳ có đủ học phần

- **Vấn đề:** ứng dụng chỉ thấy các lớp trên LMS (173 khóa của Khoa Công nghệ Thông tin). Học phần của khoa khác, hoặc học phần
  không mở lớp trên LMS, không hiện ra.
- **Cách làm:** API mới `/terms` ghép ở máy chủ:
  - bảng điểm Portal (đủ học phần đã đăng ký, theo học kỳ);
  - lớp trên LMS (học kỳ lấy từ danh mục khóa học: xác định được 173/173 khóa).

  Ghép theo bảng ghép tay, rồi theo mã học phần, rồi theo tên trùng khớp trong cùng học kỳ; không ghép mơ hồ. Tab GPA dự kiến
  mở ra là thấy học kỳ hiện tại: dòng tổng, mỗi học phần một dòng có trạng thái và nhãn nguồn. Chạm học phần có lớp trên LMS
  thì mở Điểm cần đạt. Chưa có bảng điểm Portal thì ghi rõ "Chỉ gồm học phần có lớp trên LMS…".
- **Kết quả trên bảng điểm thật của hai thành viên:** 19/19 học kỳ khớp số học phần và số tín chỉ. 21/22 lớp LMS ghép được;
  lớp còn lại dùng bảng ghép tay.
- **Khoa khác (14/11, chỉ trên bản sao):** bản xuất có 8.884 khóa của khoa khác, với 507.391 dòng ghi danh. Đã nạp **ở mức tối thiểu**
  vào cơ sở dữ liệu mới `lms_mobile_group_real_v2` trên **cụm sao chép 55499** (cụm chính cần mật khẩu postgres, chưa làm):
  - chỉ những khóa có ít nhất một sinh viên hiện có ghi danh: **2.989 khóa**, **45.577 dòng ghi danh** của 2.971 sinh viên;
  - chỉ thông tin khóa và ghi danh, không điểm, bài nộp, bài kiểm tra, người dùng mới hay giảng viên;
  - bản xuất **không có danh mục** của khoa khác, nên học kỳ lấy từ chữ "HKn YYYY-YYYY" trong tên khóa (26 khóa) hoặc
    suy từ ngày bắt đầu (2.963 khóa). Quy tắc theo ngày khớp 169/173 khóa CNTT có học kỳ từ danh mục;
  - trên v2, hai bảng điểm vẫn khớp 19/19 học kỳ. Số học phần Portal có lớp trên LMS tăng **11 → 28/57** và **10 → 28/56**.
    Mỗi thành viên còn 16–17 lớp khoa khác không ghép được; không lớp nào trong số đó trùng mã hay tên với bảng điểm,
    kể cả ở học kỳ khác;
  - màn Học kỳ ghi "Có lớp trên LMS, chưa có điểm trong dữ liệu" và không mở Điểm cần đạt cho các lớp này.
  Ứng dụng **chưa chuyển** sang v2: owner quyết định.

## Gọn và dễ hiểu (đợt chỉnh cuối)

- **Mỗi màn trả lời một câu hỏi** (dòng dưới tiêu đề), kèm dòng "Khác LMS" có ⓘ. Dòng này ẩn được trong Cá nhân › Cài đặt.
- **Lần đầu mở ứng dụng** có 3 trang "Ứng dụng làm gì mà LMS và Portal chưa có". Xem lại được trong Cá nhân.
- **Bỏ hoặc gộp:**
  - điểm theo dõi không còn ở màn chính, chỉ nằm trong "Vì sao";
  - nút "Xem chi tiết" thay bằng cách chạm vào thẻ, kèm đúng một nút chính ("Mở bài trên LMS" hoặc "Xem điểm cần đạt");
  - số "đã xong" gộp vào tiêu đề mục;
  - ngưỡng điểm theo dõi ở Cần hỗ trợ chuyển vào ⓘ;
  - chọn điểm GPA dùng nút thay cho danh sách thả xuống;
  - "khóa" và "môn" thống nhất thành "học phần" (`THUAT_NGU_GIAO_DIEN.md`).
- **Con số có đơn vị:** "2,30 / 4", "75,0% (7,5 / 10)".
- **Màu:** Xanh, Vàng, Đỏ chỉ dùng cho mức cảnh báo.

### Số lần bấm (đo bằng widget test, `test/gon_mode_test.dart`, nhóm "Số lần bấm")

| Việc của người dùng | Trước (bản đầy đủ) | Sau (bản gọn) | Mục tiêu |
|---|---:|---:|---:|
| Biết học phần nào đang nguy cơ và vì sao | 1 (chạm thẻ Tình trạng) | **0** | 0 |
| Biết cần bao nhiêu điểm ở bài còn lại của một học phần | 4 (Khóa học › khóa › Điểm › Mô phỏng điểm) | **2** (GPA dự kiến › học phần) | 2 |
| Xem GPA nếu học phần X được B, rồi xóa giả định | 6 (Học vụ › Mô phỏng GPA › mở danh sách › B › mở danh sách › bỏ chọn) | **3** | 3 |
| Xem đủ học phần của học kỳ hiện tại | 1, nhưng chỉ có học phần trên Portal | **1**, có cả hai nguồn | 1 |
| Giảng viên: biết ai cần giúp và vì sao | 3 (thẻ cần theo dõi › chọn khóa › mở sinh viên) | **0** | 0–1 |
| Giảng viên: soạn nhắc riêng cho một em (không gửi) | 3 (khóa › Phân tích › Nhắc) | **2** | 2 |

### Thử 6 việc trên máy ảo (15/11, agent tự làm qua giao diện thật)

Công cụ `tools\Run-SixTasks.ps1`: đăng nhập bằng giao diện (mật khẩu thử đọc lúc chạy), đếm từng lần bấm và cuộn, đọc câu trả
lời trên màn, chụp ảnh, đối chiếu với nguồn độc lập. APK `42d651ed…`, `lms_mobile_group_real`, `DEMO_MODE` bật, máy ảo
`emulator-5554`. Bằng chứng ngoài Git: `D:\DLU-LMS\RealData\sau-viec\sau-viec-2-15-11\`, `…-3-15-11-co-diem\`,
`…-4-15-11-co-diem-duong\` (`ket-qua.md`, `result.json`, ảnh). **Kết quả: 21 ĐẠT, 0 KHÔNG ĐẠT, 3 KHÔNG ÁP DỤNG**; số bấm đo được
bằng đúng số thiết kế ở mọi việc.

| Việc | Bấm: thiết kế / đo | Thời gian (cận trên) | Câu trả lời đọc trên màn (ví dụ) | Đối chiếu độc lập |
|---|---|---|---|---|
| 1. Học phần nào đang nguy cơ và vì sao | 0 / **0** (5/5 SV) | 5,4–6,3 s từ lúc bấm Đăng nhập | SV-A: "Cảnh báo cao nhất · mức Đỏ — Phát triển ứng dụng Desktop: 3 bài quá hạn · 87 ngày chưa nộp bài — Nộp 1 trong 3 bài quá hạn để lên mức Xanh"; SV-B: "Tất cả học phần đang ở mức Xanh" | học phần Đỏ/Vàng điểm cao nhất trong dữ liệu learning-health thô (SV-A 80/100; hai SV khác 90 và 75/100); SV không có Đỏ/Vàng thì màn nói Xanh |
| 2. Cần bao nhiêu điểm ở các bài còn lại | 2 / **2** (5/5) | 9,4–12,4 s | SV có điểm: "Bạn cần trung bình 45,8% (4,6 / 10) ở 12 bài còn lại để đạt 50,0%"; SV-A: "50,0% ở 16 bài" (chưa bài nào chấm) | tính lại (ngưỡng − Σ trọng số × điểm đã chấm) ÷ Σ trọng số chưa chấm từ mục điểm thô: (50 − 7,69) ÷ 0,923 = 45,85%; một em khác có 1 bài chấm 0 điểm: (50 − 0) ÷ 0,986 = 50,7% |
| 3. GPA nếu được B rồi xóa giả định | 3 / **3** (2/2 SV có bảng điểm) | 16,8–16,9 s đến lúc giả định được áp | SV-A: B cho Phát triển ứng dụng Desktop (4 tín chỉ, học cải thiện): 2,30 → 2,36 / 4 (+0,06), Xóa → 2,30; SV-B: B cho Thực tập nghề nghiệp (8 tín chỉ): 2,31 → 2,35 / 4 (+0,04), Xóa → 2,31 | GPA dự kiến tính lại theo cách Portal: 2,363 và 2,350; xóa thì GPA dự kiến = GPA hiện tại |
| 4. Đủ học phần của học kỳ hiện tại | 1 / **1** (5/5) | 6,8–7,4 s | SV-A: "HK1 2026-2027 (hiện tại) — 3 học phần · 22 tín chỉ · 3 đang học" (2 có lớp LMS + Portal, 1 chỉ Portal); SV-B: 2 học phần · 18 tín chỉ | số học phần và tín chỉ cộng lại từ từng dòng học kỳ thô |
| 5. GV: ai cần giúp và vì sao | 0 / **0** (2/2 GV) | 5,4–5,6 s từ lúc bấm Đăng nhập | GV-A: "52 sinh viên cần hỗ trợ ở 1 học phần · Mức Đỏ 39 · mức Vàng 13", dòng đầu "Đỏ SV 01 · 11 bài quá hạn · Chưa từng nộp bài hoặc làm bài kiểm tra"; GV khác: 111 SV ở 2 học phần, Đỏ 111 | số dòng và số Đỏ/Vàng = dữ liệu support thô; không có MSSV trên màn (Chế độ trình chiếu) |
| 6. GV: soạn nhắc riêng cho một em (không gửi) | 2 / **2** (2/2) | 7,1–7,2 s | "Nhắc riêng SV 01", tiêu đề "Em có 11 bài quá hạn", nội dung soạn sẵn nêu tên học phần, 3 bài đầu và "8 bài khác"; bấm **Hủy** | số dòng `app.notifications` / `app.teacher_notes` trước và sau bằng nhau (0/0) |

Tài khoản: SV-A, SV-B (thành viên nhóm, có bảng điểm Portal), 3 SV ngoài nhóm demo (1 lấy cố định từ tệp tài khoản thử, 2 tìm
qua API vì có học phần học kỳ này đã chấm một phần: quét 29 và 35 tài khoản), GV-A và 1 GV ngoài nhóm demo. Việc 3 **không áp
dụng** cho 3 SV ngoài nhóm vì dữ liệu chỉ có bảng điểm Portal của thành viên nhóm. Thời gian là cận trên (mỗi lần đọc màn mất
khoảng 2,3 giây); việc 1 và 5 tính cả đăng nhập; việc 3 tính đến lúc nút "Xóa giả định" hiện. Cuộn ở việc 3: 5–6 lần, gồm cả
cuộn lên để đọc ba số GPA (kết quả nằm phía trên danh sách chọn điểm); các việc khác 0 lần.

**Giới hạn:** agent bấm theo đường đã thiết kế, nên kết quả chứng minh câu trả lời có trên màn, đúng với dữ liệu và đúng số
bấm; không chứng minh người mới dùng sẽ tìm ra đường đó, không cho biết chỗ họ khựng lại hay chữ nào khó hiểu. Chưa thử trên
điện thoại thật (owner quyết định 15/11: máy ảo là đủ).

Lượt đầu `sau-viec-1-15-11` (13 ĐẠT, 2 KHÔNG ĐẠT) hỏng do runner, không do ứng dụng: với SV không có bảng điểm Portal, dòng
"1 học phần · 0 tín chỉ" chung một nút với câu ghi chú nên mẫu tìm có neo `^` không khớp (ảnh cho thấy câu trả lời có trên màn);
thời gian việc 1 và 5 tính cả lúc ADB gõ mã. Đã sửa runner, giữ lượt hỏng trong lịch sử (`BAO_CAO_KIEM_THU.md` mục 12).

## Đợt 14/11 (tự làm ban đêm, chỉ code, test và bản sao)

- **Tài khoản thử cho hội đồng** (`DEMO_MODE`): bảng `app.user_accounts` (vùng `app`), sinh viên đăng nhập bằng MSSV,
  giảng viên bằng tên đăng nhập LMS, chỉ người dùng còn hoạt động trong dữ liệu. Bật/thu hồi: `docs/HUONG_DAN_DEMO_AN_TOAN.md`.
  Giữ nguyên khóa tạm sau 5 lần sai, JSON Web Token 1 giờ, 403 khi xem dữ liệu người khác. **Chưa chạy -Init** trên cụm chính.
- **Rà "gọn, dễ hiểu":** bỏ "khóa"/"môn" và viết tắt "ĐTB", "TB", "TL" khỏi các màn chính; dòng "Khác LMS" nói "LMS";
  thêm câu hỏi và dòng "Khác LMS" cho tab Lớp cố vấn. Có test quét chuỗi để không tái diễn.
- Kiểm thử: backend 384 lượt (383 đạt, 1 bỏ qua), ứng dụng 416/416 ở cả bản gọn và bản đầy đủ (`BAO_CAO_KIEM_THU.md`).

## Quyền riêng tư (mục C2)

- Mặc định giảng viên thấy MSSV (`lms."user".idnumber`, 7 chữ số). Trên dữ liệu thật: 2.906 trên 2.972 sinh viên có MSSV hợp lệ,
  không trùng; 66 sinh viên còn lại hiện "Thiếu MSSV". Họ tên, email và tên đăng nhập luôn bị máy chủ lọc bỏ.
- "Chế độ trình chiếu" (ứng dụng xin) và `force-anonymize` (máy chủ bắt buộc) trả "SV nn". Bộ nhớ đệm tách theo chế độ.

## Danh sách commit

Xem `git log --oneline update-bao-ve..tinh-gon-sau-bao-ve`.
