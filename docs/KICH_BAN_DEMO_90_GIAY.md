# Kịch bản demo (bản gọn)

Chuẩn bị (14/11, đã chạy thật trên máy ảo): `$env:DEMO_MODE = 'on'; .\tools\Start-Demo.ps1 -Database real` (máy ảo; điện thoại thật thì thêm
`-PhysicalDevice`), ứng dụng đã mở, người demo tự gõ MSSV/tên đăng nhập và mật khẩu thử. Không bấm Gửi ở bất kỳ hộp nhắc nào.
Cùng luồng này được `tools\Run-E2E.ps1` chạy tự động (7 tình huống); bản 5 phút có ảnh: `docs/BAO_CAO_TIEN_DO_LAN_2.md` mục 6.
Số liệu cụ thể trên dữ liệu thật nằm trong `D:\DLU-LMS\RealData\kich-ban-demo-gon.txt`, ngoài repo.

## Sinh viên: khoảng 100 giây

| Giây | Thao tác | Câu nói |
|---|---|---|
| 0–15 | Mở **Tổng quan** | "Mở ứng dụng là biết ngay ba điều: đang có nguy cơ gì, vì sao, hôm nay làm gì. LMS không cho sinh viên thấy những điều này." |
| 15–40 | Chạm vào thẻ cảnh báo cao nhất | "Bảng 'Vì sao ở mức này' ghi từng dấu hiệu, giá trị thật và điểm cộng. Đây là quy tắc tính điểm công khai, không phải hộp đen. Bên dưới là việc cụ thể: nộp 1 bài quá hạn thì điểm theo dõi giảm từ bao nhiêu xuống bao nhiêu, lên mức nào." |
| 40–60 | Quay lại, mở tab **Điểm cần đạt** | "LMS chỉ hiện điểm từng bài. Ở đây ứng dụng tính ngược: cần trung bình bao nhiêu ở các bài còn lại để qua môn hoặc đạt 70, 80, 90. Mở 'Cách tính' để xem từng bước." |
| 60–85 | Tab **GPA dự kiến**, chọn điểm cho học phần đang học | "Portal chỉ có GPA đã chốt. Ứng dụng ghép điểm đang học trên LMS với bảng điểm Portal, ra GPA dự kiến và mức thay đổi. Học cải thiện chỉ thay điểm cũ khi điểm mới cao hơn." |
| 85–90 | Bấm **Xóa giả định** | "Xóa giả định là quay về GPA hiện tại." |
| 90–100 | Kéo lên đầu tab **GPA dự kiến**: học kỳ hiện tại; chạm một học phần có lớp trên LMS | "Mở tab là thấy đủ học phần của học kỳ này, ghép từ Portal và LMS, mỗi dòng có nhãn nguồn. Chạm một học phần là sang Điểm cần đạt của nó." |

## Giảng viên: khoảng 80 giây

| Giây | Thao tác | Câu nói |
|---|---|---|
| 0–15 | Mở **Cần hỗ trợ** | "Gộp mọi học phần đang dạy: sinh viên nào cần hỗ trợ, theo MSSV, nặng nhất trước, kèm nguyên nhân chính. Có thể lọc Đỏ, Vàng hoặc tìm theo MSSV." |
| 15–40 | Chạm một sinh viên mức Đỏ | "Vì sao ở mức này, bài nào đang ảnh hưởng và quá hạn bao nhiêu ngày, đề xuất hỗ trợ theo quy tắc." |
| 40–50 | Chạm **Nhắc riêng** (đầu màn), đọc nội dung soạn sẵn, bấm **Hủy** | "Lời nhắc soạn sẵn đúng lý do. Khi demo chúng em không gửi." |
| 50–60 | Tab **Dự báo qua môn**, chạm một nhóm (trên dữ liệu thật hiện có An toàn và Chưa có điểm) | "Lớp được chia theo khả năng qua môn, dựa trên điểm đã chấm và trọng số. Em nào chưa có bài nào được chấm thì ghi 'Chưa có điểm', ứng dụng không đoán." |
| 60–80 | Tab **Phân tích**, chạm dòng mức Đỏ | "Cả lớp trên một màn: bao nhiêu em ở mỗi mức, tiến độ và điểm trung bình, bao nhiêu bài quá hạn, hoạt động nào ít em làm, bài kiểm tra nào nhiều em bỏ. Chạm một dòng là ra đúng các em đó. LMS chỉ có nhật ký và điểm từng bài." |

Khi trình chiếu cho nhiều người: bật **Tài khoản › Chế độ trình chiếu** để thay MSSV bằng "SV nn",
hoặc khởi động bằng `-ForceAnonymize`.
