# Kịch bản demo (bản gọn)

Chuẩn bị: `Start-Demo.ps1 -PhysicalDevice`, ứng dụng đã mở, người demo tự đăng nhập. Không bấm Gửi ở bất kỳ hộp nhắc nào.
Số liệu cụ thể trên dữ liệu thật nằm trong `D:\DLU-LMS\RealData\kich-ban-demo-gon.txt`, ngoài repo.

## Sinh viên: khoảng 100 giây

| Giây | Thao tác | Câu nói |
|---|---|---|
| 0–15 | Mở **Tổng quan** | "Mở ứng dụng là biết ngay ba điều: đang có nguy cơ gì, vì sao, hôm nay làm gì. LMS không cho sinh viên thấy những điều này." |
| 15–40 | Chạm vào thẻ cảnh báo cao nhất | "Bảng 'Vì sao ở mức này' ghi từng dấu hiệu, giá trị thật và điểm cộng. Đây là quy tắc tính điểm công khai, không phải hộp đen. Bên dưới là việc cụ thể: nộp 1 bài quá hạn thì điểm theo dõi giảm từ bao nhiêu xuống bao nhiêu, lên mức nào." |
| 40–60 | Chạm **Xem điểm cần đạt** (cuối màn chi tiết) | "LMS chỉ hiện điểm từng bài. Ở đây ứng dụng tính ngược: cần trung bình bao nhiêu ở các bài còn lại để qua môn hoặc đạt 70, 80, 90. Mở 'Cách tính' để xem từng bước." |
| 60–85 | Tab **GPA dự kiến**, chọn điểm cho học phần đang học | "Portal chỉ có GPA đã chốt. Ứng dụng ghép điểm đang học trên LMS với bảng điểm Portal, ra GPA dự kiến và mức thay đổi. Học cải thiện chỉ thay điểm cũ khi điểm mới cao hơn." |
| 85–90 | Bấm **Xóa giả định** | "Xóa giả định là quay về GPA hiện tại." |
| 90–100 | Kéo lên đầu tab **GPA dự kiến**: học kỳ hiện tại; chạm một học phần có lớp trên LMS | "Mở tab là thấy đủ học phần của học kỳ này, ghép từ Portal và LMS, mỗi dòng có nhãn nguồn. Chạm một học phần là sang Điểm cần đạt của nó." |

## Giảng viên: khoảng 60 giây

| Giây | Thao tác | Câu nói |
|---|---|---|
| 0–15 | Mở **Cần hỗ trợ** | "Gộp mọi học phần đang dạy: sinh viên nào cần hỗ trợ, theo MSSV, nặng nhất trước, kèm nguyên nhân chính. Có thể lọc Đỏ, Vàng hoặc tìm theo MSSV." |
| 15–40 | Chạm một sinh viên mức Đỏ | "Vì sao ở mức này, bài nào đang ảnh hưởng và quá hạn bao nhiêu ngày, đề xuất hỗ trợ theo quy tắc." |
| 40–50 | Chạm **Nhắc riêng** (đầu màn), đọc nội dung soạn sẵn, bấm **Hủy** | "Lời nhắc soạn sẵn đúng lý do. Khi demo chúng em không gửi." |
| 50–60 | Tab **Dự báo qua môn**, chạm nhóm Cần cố gắng | "Lớp được chia theo khả năng qua môn, dựa trên điểm đã chấm và trọng số. Mỗi nhóm có định nghĩa rõ ràng." |

Khi trình chiếu cho nhiều người: bật **Tài khoản › Chế độ trình chiếu** để thay MSSV bằng "SV nn",
hoặc khởi động bằng `-ForceAnonymize`.
