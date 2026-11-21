# Điểm danh hai nguồn và hành trình sinh viên / giảng viên (bản gọn, 21/11/2026)

## Điểm danh: hai nguồn tách biệt

| | Trên LMS | Trên ứng dụng |
| --- | --- | --- |
| Quyền | chỉ đọc | GV được phân công lớp: tạo, ghi, chốt, hủy; SV: xem của mình |
| Nguồn thật hiện có | bản xuất 11/2026 KHÔNG có buổi/trạng thái; chỉ có điểm mục điểm danh → "Điểm chuyên cần từ LMS: x%" (không phải số buổi) | bảng `app.attendance_*` |
| Cộng hai nguồn | không bao giờ | — |
| Ảnh hưởng điểm / Moodle | — | không đổi điểm chuyên cần, GPA; không ghi lên Moodle |

Cách tính (app): buổi được tính = đã chốt, không hủy, ngày ≤ hôm nay (giờ Việt Nam). Tỷ lệ có mặt = (Có mặt + Đi trễ) /
(Có mặt + Đi trễ + Vắng). Vắng có phép và Chưa ghi nhận không vào mẫu số. Số của lớp = tổng các lượt.

## Giảng viên: điểm danh một buổi

1. **Lớp tôi dạy** → tìm hoặc mở nhóm học kỳ/môn → chạm lớp → **Điểm danh**.
2. **Tạo buổi điểm danh**: ngày (mặc định hôm nay), giờ và tên tùy chọn → Tạo. Danh sách lớp được chụp lúc này; mọi SV ở
   "Chưa ghi nhận". Bấm hai lần hoặc mạng chập chờn vẫn chỉ tạo một buổi.
3. Mỗi dòng: MSSV + Có mặt / Đi trễ / Vắng có phép / Vắng (chạm lại để bỏ chọn). Tìm MSSV, lọc trạng thái. Đếm ở đầu màn,
   thanh dưới luôn có **Lưu nháp** và **Chốt**; "Chưa lưu: n thay đổi" khi có thay đổi.
4. Menu ⋮: **Đặt "Có mặt" cho mọi SV chưa ghi nhận** (cả buổi, có bước xác nhận ghi số người), **Hủy buổi** (cần lý do, không
   tính thống kê), **Lịch sử thay đổi**.
5. **Chốt**: nếu còn SV chưa ghi nhận, app hỏi rõ số người; chọn "Chốt, giữ chưa ghi nhận" thì họ vẫn là chưa ghi nhận (không thành vắng).
6. Sửa sau khi chốt: cần lý do; lưu vào lịch sử (ai, lúc nào, trước → sau).
7. Rời màn khi chưa lưu: hỏi Ở lại / Bỏ thay đổi. Mất mạng: thay đổi giữ nguyên, báo "Chưa lưu"; lưu lại gửi cùng mã yêu cầu.
   Thiết bị khác vừa sửa: báo tải lại để đối chiếu, có thể giữ thay đổi của mình.

Lớp "Chỉ có ghi danh" (ngoài bản xuất đầy đủ) vẫn điểm danh được; không có mục bài tập/phân tích.
Lớp cố vấn (Portal) không mở quyền điểm danh.

## Giảng viên: hành trình chính

Lớp tôi dạy (số tổng bấm được để xem thành phần) → chi tiết lớp (Sinh viên, Điểm danh, Bài tập và bài kiểm tra, Phân tích lớp)
→ **Cần hỗ trợ** mở sẵn đúng lớp vừa xem (mức của riêng lớp) hoặc "Tất cả học phần" (mức tổng hợp xuyên lớp) → Dự báo qua môn →
Phân tích (cùng lớp đang chọn).

## Sinh viên

Tổng quan (cảnh báo + lý do + một hành động; Việc ưu tiên › Xem tất cả) → **Học phần** (theo học kỳ, học kỳ hiện tại có nhãn,
tìm tên/mã không dấu, lọc Còn việc / Có bài quá hạn) → chạm học phần: Tổng quan, Nội dung (theo phần), Việc cần làm (theo trạng thái),
Điểm, Chuyên cần (hai khối: LMS chỉ đọc / buổi đã chốt trên app, mỗi khối tải và thử lại riêng) → **Việc cần làm** (Quá hạn, Hôm nay,
48 giờ tới, 7 ngày tới, Sắp tới, **Chưa có hạn**, Chưa rõ trạng thái, Đã hoàn thành; tìm, lọc môn/trạng thái, nhóm theo hạn hoặc môn)
→ **Điểm cần đạt** → **Học vụ** (Bảng điểm, Chương trình đào tạo, Rèn luyện, Quyết định học vụ, Học kỳ, GPA dự kiến).
Điểm danh mọi lớp: nút trên thanh tiêu đề tab Học phần, hoặc Cá nhân › Tiến bộ của bạn › Điểm danh.
Cá nhân (nút tròn góc trái): Kế hoạch và nhắc nhở · Ôn tập và tập trung · Tiến bộ của bạn · Học vụ · Cài đặt · Đăng xuất.
