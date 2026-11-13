# Báo cáo cải tiến theo góp ý của hội đồng (sau buổi báo cáo 13/11/2026)

Nhánh cục bộ `tinh-gon-sau-bao-ve`, không push. Không dữ liệu cá nhân trong tài liệu này.

## Góp ý và cách xử lý

| Góp ý | Vấn đề tìm thấy | Thay đổi | Trước | Sau |
|---|---|---|---|---|
| 1. Quá nhiều chức năng, dàn trải trên điện thoại | Sinh viên có 5 tab. Trang chủ có khoảng 10 khối (chỉ số, kế hoạch hôm nay, học tập trung, thẻ ghi nhớ, gợi ý, tiếp tục học, danh sách khóa…). Chi tiết khóa có 5 tab. Nhiều màn làm lại việc LMS đã có | Công tắc `APP_MODE` (`lib/core/app_features.dart`), mặc định bản gọn. Không xóa code | SV: 5 tab, chi tiết khóa 5 tab. GV: 3 tab, chi tiết khóa 5 tab | SV: 4 tab (Tổng quan, Điểm cần đạt, GPA dự kiến, Cá nhân). Tiện ích phụ nằm trong Cá nhân. GV: Cần hỗ trợ, Dự báo qua môn, Lớp cố vấn (chỉ cố vấn). Không còn chi tiết khóa kiểu LMS |
| 2. Phải đào sâu điểm nổi trội | Cảnh báo chỉ có danh sách lý do. Điểm cần đạt không giải thích cách tính. Giảng viên phải mở từng khóa mới thấy ai cần hỗ trợ | Bảng "Vì sao ở mức này" có ngưỡng lấy từ máy chủ. "Làm gì để lên mức tốt hơn" tính bằng chính `RiskScore`. Thêm "Cách tính" của điểm cần đạt và GPA dự kiến. Dự báo có định nghĩa từng nhóm và nhắc cả nhóm. Cần hỗ trợ gộp mọi khóa, hiện theo MSSV | Lý do dạng văn bản | Có số: dấu hiệu, giá trị, điểm cộng, tổng, ngưỡng; kịch bản "từ 90 xuống 15, lên Xanh" |
| 3. Kiểm thử chỉ đưa số lượng | "327 ca" không nói gì về chất lượng | Trình bày theo ba điểm nổi bật bằng trường hợp kiểm thử (test case) có đầu vào, mong đợi, thực tế, tên test. Thêm độ bao phủ mã, hiệu năng và **đánh giá độ chính xác trên dữ liệu thật** | 327 "ca" | 353 + 374 lượt chạy, đều đạt. RiskScore và RiskImprovement được chạy 100% số dòng. Chạy lại giữa khóa trên 91 khóa đã kết thúc |

## Vấn đề tìm thấy khi đánh giá trên dữ liệu thật (chưa đổi, chờ owner)

1. **Dự báo chia đều các bài**: ứng dụng chưa đọc trọng số Moodle (`aggregationcoef2`). Nếu dùng trọng số này, tỉ lệ lượt có điểm
   hiện có lệch không quá 5 điểm % so với Moodle tăng từ 64,3% lên 92,8% (`DANH_GIA_DO_CHINH_XAC.md`). Cần owner duyệt.
2. **Cảnh báo bắt được khoảng 4–5 trên 10 em không đạt.** Trên dữ liệu chỉ có nộp bài, khi chưa có bài quá hạn thì không có tín hiệu.
   Không có ngưỡng nào tốt hơn rõ rệt, nên không đề xuất đổi ngưỡng.
3. **Mô phỏng GPA cộng học phần điểm F vào mẫu số**, khác quy tắc tích lũy của Portal (chỉ tính học phần đạt).
   Đây là logic đang chạy, nên ghi lại làm đề xuất, chưa sửa.
4. **Điểm tổng khóa trong bản xuất:** `grademax` của mục tổng khóa không cùng thang với `finalgrade`. Bộ đánh giá dùng `rawgrademax`.
5. **Test cũ `RealDatabaseQueriesIT.quizzesHaveNoCloseTimeAndAreNeverOverdue`** không còn đúng sau khi có file bài kiểm tra thật
   ngày 12/11. Test này chỉ chạy trên cụm sao chép, không thuộc `mvn test`.

## Quyền riêng tư (mục C2)

- Mặc định giảng viên thấy MSSV (`lms."user".idnumber`, 7 chữ số). Trên dữ liệu thật: 2.906 trên 2.972 sinh viên có MSSV hợp lệ,
  không trùng; 66 sinh viên còn lại hiện "Thiếu MSSV". Họ tên, email và tên đăng nhập luôn bị máy chủ lọc bỏ.
- "Chế độ trình chiếu" (ứng dụng xin) và `force-anonymize` (máy chủ bắt buộc) trả "SV nn". Bộ nhớ đệm tách theo chế độ.

## Danh sách commit

Xem `git log --oneline update-bao-ve..tinh-gon-sau-bao-ve`.
