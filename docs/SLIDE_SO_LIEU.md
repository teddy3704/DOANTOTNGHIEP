# Số liệu cho slide (chỉ số tổng)

Dùng để sửa slide. Không có tên, MSSV hay số liệu theo từng khóa. Mỗi số có nguồn.

## 1. Ba điểm nổi bật

1. **Cảnh báo sớm kèm lý do**: Xanh, Vàng, Đỏ theo quy tắc tính điểm công khai (không dùng trí tuệ nhân tạo). Có bảng
   "Vì sao ở mức này" và "Làm gì để lên mức tốt hơn". Giảng viên thấy ai cần hỗ trợ (theo MSSV), vì sao, và nhắc riêng.
2. **Điểm cần đạt và GPA dự kiến**: ghép điểm đang học trên LMS với bảng điểm Portal, có mục "Cách tính".
3. **Dự báo qua môn cho giảng viên**: 5 nhóm có định nghĩa, chạm nhóm xem danh sách, nhắc cả nhóm.

## 2. Giữ và ẩn (bản gọn, mặc định)

Bảng đối chiếu đầy đủ (Việc / LMS hoặc Portal đã làm / Ứng dụng làm thêm) và lý do ẩn: `docs/DIEM_MOI_SO_VOI_MOODLE.md`.

| Vai trò | Trước | Sau |
|---|---|---|
| Sinh viên | 5 tab; Trang chủ khoảng 10 khối; chi tiết khóa 5 tab | 4 tab: Tổng quan, Điểm cần đạt, GPA dự kiến, Cá nhân (tiện ích phụ nằm ở đây) |
| Giảng viên | 3 tab; chi tiết khóa 5 tab (Tổng quan, Sinh viên, Bài tập, Bài kiểm tra, Phân tích) | Cần hỗ trợ, Dự báo qua môn, Lớp cố vấn (chỉ cố vấn) |

Bản đầy đủ vẫn build được: `--dart-define=APP_MODE=day_du`.

## 3. Độ chính xác trên dữ liệu thật (`docs/DANH_GIA_DO_CHINH_XAC.md`)

Phương pháp: đặt mình ở mốc 1/3 và 1/2 thời lượng khóa, chỉ dùng dữ liệu có trước mốc đó, rồi so với kết quả cuối khóa.

- **Tập CHÍNH**: 8 khóa có thi cuối kỳ trên LMS, 280 lượt sinh viên, tỉ lệ không đạt chung 18,9%. Tại mốc 1/3:
  - em ở mức **Đỏ không đạt 65,2%**, gấp 3,4 lần tỉ lệ chung; mức Xanh chỉ 14,2%;
  - cảnh báo đến sớm, trung vị **10,7 tuần** trước khi khóa kết thúc;
  - nhóm dự báo **Chắc qua đúng 100%** (0/6 ở mốc 1/3, 0/8 ở mốc 1/2; dự báo dùng trọng số Moodle từ 13/11);
  - nhóm dự báo **An toàn** chỉ 11,3% không đạt ở mốc 1/3 (trước sửa 14/11: 16,3%); em chưa có bài nào được chấm nay ở nhóm
    "Chưa có điểm" (22,7% không đạt), không còn bị xếp An toàn. Chạy lại 14/11 trên bản sao.
- **Tập MỞ RỘNG**: 91 khóa, 5.331 lượt sinh viên. Mức Đỏ không đạt 31% so với tỉ lệ chung 23%.
  Nhóm "Không còn khả thi" tại mốc 1/3 có 82% không đạt.
- **Hạn chế** (nói thẳng):
  - chỉ bắt được khoảng 4–5 trên 10 em không đạt;
  - tập CHÍNH dưới 300 lượt;
  - bản xuất chỉ giữ trạng thái cuối của bài nộp và điểm.
- **Kiểm chứng:**
  - SQL dựng lại tín hiệu khớp view của ứng dụng: lệch 0 trên 2.288 lượt;
  - trọng số Moodle khớp **99,82%** (29.972/30.027), đã kiểm lại. Dự báo nay dùng trọng số này: điểm hiện có lệch không quá 5 điểm % so với Moodle
    ở 92,8% số lượt (trước 64,3%);
  - GPA tính lại khớp Portal 2/2 bảng điểm.

## 4. Kiểm thử (`docs/BAO_CAO_KIEM_THU.md`)

- Lượt chạy, lấy từ log thật (14/11):
  - backend 393 (392 đạt, 1 bỏ qua), chạy lại 17/11;
  - ứng dụng 436 (436 đạt), cả bản gọn và bản đầy đủ, 17/11 (14/11: 430; thêm tab Phân tích cho giảng viên và bỏ băng "thử nghiệm" ở màn đăng nhập);
  - E2E trên máy ảo qua giao diện thật, 7 tình huống có đối chiếu độc lập (DB, dữ liệu thô tính lại): 3 lượt nghiệm thu 7/7;
  - tài khoản thử: 2.930 người dùng hợp lệ đều đăng nhập được qua API (2.906 SV, 24 GV); giao diện đã thử 4 tài khoản;
  - `flutter analyze` không có vấn đề.
- Trường hợp kiểm thử tiêu biểu: cảnh báo sớm 11, điểm cần đạt và GPA 9, dự báo qua môn 7. Mỗi trường hợp có đầu vào, mong đợi, thực tế và tên test.
- Độ bao phủ dòng:
  - RiskScore 100%, RiskImprovement 100%, LearningHealthService 96,2%, GradeForecastService 97,3%, TeacherSupportService 99,1%;
  - LocalTranscriptService 98,1% (trước 47,3%);
  - màn sinh viên bản gọn 80,8% (trước 76,8%), màn giảng viên 96,3% (trước 59,5%; thêm 7 test hành vi, lộ ra một lỗi đã sửa).
- Hiệu năng của bản gọn (cụm sao chép, một người dùng):
  - đã có bộ nhớ đệm: các API chính trả lời với trung vị dưới 5 ms;
  - lần đầu, chưa có bộ nhớ đệm: Cần hỗ trợ 1,6 giây; GPA dự kiến khoảng 0,5 giây (API này không có bộ nhớ đệm).

## 4b. Học kỳ và học phần (góp ý của giảng viên)

- Học kỳ của mỗi lớp LMS lấy từ danh mục khóa học: xác định được 173/173 khóa (có HK3).
- Ghép bảng điểm Portal với lớp LMS: 21/22 lớp của hai thành viên, 0 trường hợp mơ hồ.
- Đối chiếu trên bảng điểm thật: 19/19 học kỳ khớp số học phần và số tín chỉ.
- Khoa khác (14/11, trên bản sao, cơ sở dữ liệu mới `lms_mobile_group_real_v2`): nạp tối thiểu 2.989 khóa có sinh viên hiện có
  ghi danh, 45.577 dòng ghi danh (chỉ thông tin khóa và ghi danh, không điểm). Học kỳ: theo tên khóa 26, theo ngày bắt đầu
  2.963 (quy tắc khớp 169/173 khóa CNTT). Hai bảng điểm vẫn khớp 19/19 học kỳ; học phần Portal có lớp trên LMS: 11 → 28/57
  và 10 → 28/56. Ứng dụng vẫn dùng cơ sở dữ liệu cũ.

## 4c. Số lần bấm (trước → sau)

- Học phần nào nguy cơ và vì sao: 1 → 0.
- Điểm cần đạt: 4 → 2.
- GPA nếu được B, rồi xóa giả định: 6 → 3.
- Đủ học phần của học kỳ: 1 (chỉ Portal) → 1 (cả hai nguồn).
- Giảng viên: ai cần giúp và vì sao: 3 → 0.
- Giảng viên: soạn nhắc riêng: 3 → 2.
- Đo lại trên máy ảo 15/11 (agent bấm qua giao diện thật, 5 SV + 2 GV): số bấm bằng đúng thiết kế ở mọi việc; câu trả lời trên
  màn khớp dữ liệu tính lại độc lập: 21 ĐẠT, 0 KHÔNG ĐẠT, 3 KHÔNG ÁP DỤNG (GPA cho SV không có bảng điểm Portal). Thời gian cận
  trên: biết học phần nguy cơ 5,4–6,3 s kể cả đăng nhập; điểm cần đạt 9,4–12,4 s; học kỳ 6,8–7,4 s; GV biết ai cần giúp 5,4–5,6 s
  kể cả đăng nhập; soạn nhắc riêng 7,1–7,2 s. Ví dụ: "cần trung bình 45,8% ở 12 bài còn lại" (tính lại 45,85%); GPA 2,30 → 2,36
  khi được B (tính lại 2,363).

## 5. Ảnh chụp và thời gian mở màn (14/11, MÁY ẢO, đăng nhập qua giao diện; chưa thử trên điện thoại thật)

Ảnh mới: `D:\DLU-LMS\RealData\screens\gon\nt1-14-11\01..10-*.png` (nt2, nt3 có bộ riêng), APK `42d651ed…`, runner e2e-3:
01 Tổng quan, 02 Vì sao, 03 Điểm cần đạt, 04 Học kỳ, 05 GPA khi chọn B, 06 Cá nhân (sinh viên);
07 Cần hỗ trợ, 08 chi tiết sinh viên, 09 Nhắc riêng (đã Hủy), 10 Dự báo qua môn (giảng viên, Chế độ trình chiếu bật, không có số
7 chữ số). Ảnh cũ ở các thư mục con. Thời gian mở màn mới (cận trên, độ phân giải ~2,3 s): `BAO_CAO_TIEN_DO_LAN_2.md` mục 6.2.
Mục dưới là lần chụp 13/11 (giữ để đối chiếu).

### 5-cũ. Ảnh chụp 13/11 (đã thử trên MÁY ẢO, chưa thử trên điện thoại thật)

Thư mục `D:\DLU-LMS\RealData\screens\gon\`. Máy ảo 1080×2400, khoảng 411×914 dp, APK `eaf36ce3…`.

- **Sinh viên:** 01 Tổng quan, 02–03 chi tiết cảnh báo ("Vì sao", "Làm gì"), 05 Học kỳ hiện tại, 06–07 Điểm cần đạt và
  Cách tính, 08 GPA dự kiến khi chọn B, 09 Cá nhân, 10–12 giới thiệu, 13 Thông báo.
  Ảnh sinh viên có MSSV của chính sinh viên ở màn đăng nhập/tiêu đề: kiểm trước khi đưa lên slide.
- **Giảng viên** (đã bật Chế độ trình chiếu, hiện "SV nn"; chỉ lưu khi màn không còn số 7 chữ số):
  14 Cần hỗ trợ, 15 chi tiết sinh viên, 18 Nhắc riêng soạn sẵn (đã bấm Hủy), 19 Dự báo qua môn.

Thời gian mở màn trên máy ảo (chụp liên tục đến khi màn đứng yên, sai số khoảng 0,5 s; máy chủ đã làm nóng bộ nhớ đệm):

| Màn | Thời gian |
|---|---|
| Tổng quan (bấm tab) | 1,1 s |
| Chi tiết cảnh báo | 1,2 s (lần đầu và lần sau) |
| Chạm học phần sang Điểm cần đạt | 1,2 s |
| Tab GPA dự kiến | 1,7 s |
| Tab Cá nhân / Giới thiệu / Thông báo | 1,4 s / 0,8 s / 0,8 s |
| Giảng viên: chi tiết sinh viên | 0,6 s lần đầu, 0,8 s lần sau |
| Giảng viên: mở Nhắc riêng | 2,9 s |

## 6. APK

`D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk`, bản gọn, SHA-256
`abc4608e20f7a7b66219e637f38b3bfa31d4a16d287bbbf2d0d15b5ae853dfb3` (17/11, commit 9ad3edf: tab Phân tích cho giảng viên; trước đó 8a77b60f ở 82ff6ff: bỏ băng "Chế độ thử nghiệm cho hội đồng"). Bản 14/11 `42d651ed…` (commit 286c78c) ở `prev-42d651ed\`; build lại 17/11 từ e6d973d cho đúng hash 42d651ed (build tái lập được).
Các bản trước ở `prev-dfbfe8a3\`, `prev-63afdceb\`, `prev-41c29561\`, `prev-3c67e409\`, `prev-c0614452\`, `prev-eaf36ce3\`.
Ảnh ở mục 5 chụp bằng bản eaf36ce3; bản mới khác ở chữ (thuật ngữ) và nhãn đăng nhập khi bật DEMO_MODE.
