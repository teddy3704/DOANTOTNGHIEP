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
  - nhóm dự báo **Chắc qua đúng 100%** (0/6 ở mốc 1/3, 0/8 ở mốc 1/2; dự báo dùng trọng số Moodle từ 13/11).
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

- Lượt chạy, lấy từ log thật:
  - backend 367 (366 đạt, 1 bỏ qua);
  - ứng dụng 392 (392 đạt);
  - `flutter analyze` không có vấn đề.
- Trường hợp kiểm thử tiêu biểu: cảnh báo sớm 11, điểm cần đạt và GPA 9, dự báo qua môn 7. Mỗi trường hợp có đầu vào, mong đợi, thực tế và tên test.
- Độ bao phủ dòng:
  - RiskScore 100%, RiskImprovement 100%, LearningHealthService 96,2%, GradeForecastService 97,3%, TeacherSupportService 99,1%;
  - LocalTranscriptService 98,1% (trước 47,3%);
  - màn Tổng quan của sinh viên 76,8%, màn giảng viên 59,5%.
- Hiệu năng của bản gọn (cụm sao chép, một người dùng):
  - đã có bộ nhớ đệm: các API chính trả lời với trung vị dưới 5 ms;
  - lần đầu, chưa có bộ nhớ đệm: Cần hỗ trợ 1,6 giây; GPA dự kiến khoảng 0,5 giây (API này không có bộ nhớ đệm).

## 4b. Học kỳ và học phần (góp ý của giảng viên)

- Học kỳ của mỗi lớp LMS lấy từ danh mục khóa học: xác định được 173/173 khóa (có HK3).
- Ghép bảng điểm Portal với lớp LMS: 21/22 lớp của hai thành viên, 0 trường hợp mơ hồ.
- Đối chiếu trên bảng điểm thật: 19/19 học kỳ khớp số học phần và số tín chỉ.
- Còn thiếu: bản xuất có 8.884 khóa của khoa khác (507.391 dòng ghi danh). Chưa nạp, chờ owner.

## 4c. Số lần bấm (trước → sau)

- Học phần nào nguy cơ và vì sao: 1 → 0.
- Điểm cần đạt: 4 → 2.
- GPA nếu được B, rồi xóa giả định: 6 → 3.
- Đủ học phần của học kỳ: 1 (chỉ Portal) → 1 (cả hai nguồn).
- Giảng viên: ai cần giúp và vì sao: 3 → 0.
- Giảng viên: soạn nhắc riêng: 3 → 2.

## 5. Ảnh chụp mới

`D:\DLU-LMS\RealData\screens\gon\`. **Chưa chụp**: cụm PostgreSQL chính cần khởi động lại, và cần người thử tự đăng nhập.
Xem `docs/RESUME_STATE.md`.

## 6. APK

`D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk`, bản gọn, SHA-256
`e665e1bbfdd6a16238a3f7a241575c2d869f39dbeb5b3b0cb83197ce3bc99c26`. Bản trước (2c808aa3…) ở `prev-2c808aa3\`.
