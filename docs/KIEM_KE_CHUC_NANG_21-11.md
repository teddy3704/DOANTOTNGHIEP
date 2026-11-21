# Kiểm kê chức năng 21/11 (đợt c) — trước / sau

Đối chiếu ba mốc: **trước tinh gọn** (`b6dc19f`, chỉ có bản đầy đủ), **bản đầy đủ hiện tại** (`--dart-define=APP_MODE=day_du`, các
màn `student_main_screen` / `teacher_main_screen` vẫn được biên dịch), **bản gọn đang chạy** (mặc định, APK nghiệm thu). "Lối vào"
là đường bấm thật từ giao diện; "Tình trạng" chỉ ghi khi đã đi được và làm được việc (kiểm bằng widget test và/hoặc emulator).

Tình trạng: **ĐỦ** hoạt động đầy đủ · **MẤT LỐI** còn màn nhưng bản gọn không có lối vào (trước đợt c) · **ĐỔI CHỖ** ·
**THIẾU DL** chạy nhưng thiếu dữ liệu nguồn · **CHƯA LÀM ĐƯỢC** có màn nhưng không làm được việc.

## Sinh viên

| Chức năng | Lối vào trước (đầy đủ) | Lối vào trước đợt c (gọn) | Lối vào hiện tại (gọn) | Thao tác | Dữ liệu | Tình trạng → việc đã làm |
| --- | --- | --- | --- | --- | --- | --- |
| Tổng quan / cảnh báo | Trang chủ | Tổng quan | Tổng quan | xem lý do → mở bài LMS / điểm cần đạt | LMS | ĐỦ |
| Việc ưu tiên | Trang chủ | Tổng quan | Tổng quan › Việc ưu tiên › Xem tất cả | mở LMS | LMS | ĐỦ |
| **Tiếp tục học** | Trang chủ | — | Tổng quan › Tiếp tục học (2 mục) | mở hoạt động trên LMS | LMS | MẤT LỐI → **khôi phục** |
| **Kế hoạch hôm nay** | Trang chủ (TodayPlanCard) | — | Tổng quan (cùng thẻ, cùng dữ liệu) | mở Kế hoạch tuần | app | MẤT LỐI → **khôi phục** |
| **Tìm kiếm** | Trang chủ › 🔍 | — (test còn khẳng định "không có") | Tổng quan › 🔍 | tìm khóa/hoạt động/việc | LMS | MẤT LỐI → **khôi phục** |
| Thông báo | tab Thông báo | chuông | chuông (mọi tab) | đọc, đánh dấu | app | ĐỔI CHỖ, ĐỦ |
| Học phần theo học kỳ | tab Khóa học | tab Học phần | tab Học phần (tìm không dấu, lọc, nhóm) | mở chi tiết | LMS | ĐỦ |
| Chi tiết học phần: nội dung, việc, điểm, chuyên cần | Khóa học › … | như cũ | như cũ (5 tab) | mở LMS, nhật ký, thẻ ôn tập | LMS + app | ĐỦ |
| Nhật ký học tập (tự đánh giá) | chi tiết học phần | chi tiết học phần | chi tiết học phần › Học tập cá nhân | viết, lưu, sửa | app | ĐỦ |
| Thẻ ôn tập theo học phần | chi tiết học phần / Phân tích | chi tiết học phần | chi tiết học phần; ôn chung: Công cụ học tập | tạo, ôn, chấm | app | ĐỦ |
| Việc cần làm | tab | tab | tab (có hạn / chưa có hạn / chưa rõ trạng thái) | lọc, tìm, nhóm, mở LMS | LMS | ĐỦ |
| Điểm cần đạt | Khóa học › Dự báo | tab | tab | đổi môn, mục tiêu | LMS | ĐỦ |
| GPA dự kiến | Học vụ (Portal) | tab GPA | tab Học vụ › GPA dự kiến | chọn điểm, xóa giả định | Portal | ĐỦ / THIẾU DL trên dữ liệu thật (Portal tắt) |
| Bảng điểm, CTĐT, rèn luyện, quyết định | Học vụ (5 tab) | chỉ Bảng điểm (biểu tượng) + Rèn luyện (Cá nhân) | tab Học vụ (4 nút) | xem | Portal | MẤT LỐI (CTĐT, quyết định) → **khôi phục** (đợt b) |
| Điểm danh của tôi (mọi lớp) | — | — | Công cụ học tập › Điểm danh; Học phần › nút Điểm danh | xem hai nguồn | LMS + app | **bổ sung** (đợt b) |
| **Lịch hạn nộp và kế hoạch** | Trang chủ › "Lịch học" | Cá nhân › Tiện ích khác | Công cụ học tập; lối tắt Tổng quan | xem tuần/tháng, xuất .ics, **chạm sự kiện → đúng học phần** | LMS + app | ĐỔI CHỖ; **đổi tên** (không phải thời khóa biểu); **bổ sung** liên kết sự kiện → học phần |
| Kế hoạch tuần | Trang chủ | Tiện ích khác | Công cụ học tập; lối tắt Tổng quan; thẻ Kế hoạch hôm nay | tạo, đánh dấu | app | ĐỔI CHỖ, ĐỦ |
| Mục tiêu học tập | Phân tích | Tiện ích khác | Công cụ học tập | tạo, hủy | app | ĐỔI CHỖ, ĐỦ |
| Nhắc nhở | Trang chủ ⚙ | Cá nhân | Công cụ học tập; Cá nhân › Cài đặt | đặt giờ, bật/tắt | thiết bị | ĐỦ |
| Học tập trung | Trang chủ (FocusEntryCard) | Tiện ích khác | Công cụ học tập; lối tắt Tổng quan | hẹn giờ, lưu phiên | app | ĐỔI CHỖ, ĐỦ |
| Phân tích học tập (+ báo cáo tuần) | tab Phân tích | Tiện ích khác | Công cụ học tập | xem | LMS | ĐỔI CHỖ, ĐỦ |
| Thành tích | Phân tích | Tiện ích khác | Công cụ học tập | xem | app | ĐỔI CHỖ, ĐỦ |
| Nguồn dữ liệu | Học vụ | — | Cá nhân › Trợ giúp | xem | — | ĐỦ |
| Giao diện sáng/tối, hướng dẫn, đăng xuất | menu tài khoản | Cá nhân | Cá nhân | — | — | ĐỦ |

Trước đợt c, công cụ học tập dồn trong Cá nhân (đợt b đã thay "Tiện ích khác" bằng nhóm). Đợt c: màn **Công cụ học tập** dùng
chung (tầng 2), lối tắt 4 công cụ hay dùng trên Tổng quan (tầng 1); Cá nhân chỉ còn tài khoản, cài đặt, trợ giúp (tầng 3).

## Giảng viên

| Chức năng | Lối vào trước (đầy đủ) | Trước đợt c (gọn) | Hiện tại (gọn) | Thao tác | Dữ liệu | Tình trạng → việc đã làm |
| --- | --- | --- | --- | --- | --- | --- |
| Lớp tôi dạy (phân công thật, nhóm học kỳ/môn) | Khóa học (173 lớp CNTT) | tab đầu | tab đầu | tìm, lọc, nhóm, phân trang | LMS (v3) | ĐỦ |
| **Tìm kiếm** | Trang chủ › 🔍 | — | Lớp tôi dạy › 🔍 | tìm SV/khóa | LMS | MẤT LỐI → **khôi phục** |
| Tổng quan lớp (tiến độ, điểm) | Khóa học › Tổng quan | (vuốt từ tab khác) | Chi tiết lớp › Tổng quan lớp | xem | LMS | **khôi phục lối thẳng** |
| Danh sách SV + **hồ sơ học tập** | Khóa học › Sinh viên › SV | danh sách không chạm được | Chi tiết lớp › Sinh viên › chạm SV (lớp đầy đủ) | xem lý do, việc, nhắc riêng | LMS | CHƯA LÀM ĐƯỢC → **hoàn thiện** |
| Nhóm SV theo khóa tuyển / ngành | — | ẩn (đợt b) | hiện bộ chọn; tiêu chí không có dữ liệu ghi lý do | — | **không có trong nguồn** | THIẾU DL — xem KIEM_TOAN_DU_LIEU |
| Bài tập / bài kiểm tra (đã nộp, chưa nộp, chấm, lượt làm) | Khóa học › Bài tập / Bài kiểm tra | Chi tiết lớp › Bài tập… | như cũ | xem, mở LMS | LMS | ĐỦ (lớp đầy đủ) |
| Phân tích lớp, quiz | Khóa học › Phân tích | Chi tiết lớp › Phân tích; tab Phân tích | như cũ | xem | LMS | ĐỦ |
| **Cần hỗ trợ của lớp này** | — | tab (phải chọn lại lớp nếu vào thẳng) | Chi tiết lớp › Sinh viên cần hỗ trợ (mở tab với đúng lớp) | lý do, ghi chú, nhắc riêng | LMS + app | **bổ sung lối theo ngữ cảnh** |
| **Dự báo qua môn của lớp này** | Phân tích | tab (luôn mở học phần đầu, chọn lại) | Chi tiết lớp › Dự báo; tab Dự báo theo lớp đang chọn chung | nhắc nhóm, ghi chú | LMS | **hoàn thiện ngữ cảnh lớp** |
| Ghi chú hỗ trợ / lịch sử | Phân tích › SV | Cần hỗ trợ › SV, Dự báo › SV | như cũ | thêm, xem | app | ĐỦ |
| Nhắc riêng / nhắc nhóm | Khóa học › SV, Phân tích | Cần hỗ trợ, Dự báo | như cũ + hồ sơ SV từ danh sách lớp | gửi | app | ĐỦ |
| Điểm danh (LMS chỉ đọc + app) | — | Chi tiết lớp › Điểm danh | như cũ; tiêu đề buổi có tên lớp | tạo, ghi, lưu, chốt, sửa, hủy, lịch sử | app | ĐỦ |
| Lớp cố vấn | Trang chủ | tab (khi là cố vấn) | như cũ | xem, che tên, lọc | Portal | ĐỦ / THIẾU DL trên dữ liệu thật |
| Bảng tiến độ học phần (biểu đồ so sánh các lớp) | Trang chủ | — | Tổng quan lớp từng lớp (không có biểu đồ so sánh) | xem | LMS | ĐỔI CHỖ một phần |
| Thông báo | tab | chuông | chuông | — | app | ĐỔI CHỖ, ĐỦ |

## Đã xóa

Không có chức năng nào bị xóa mã. Nút "Chế độ demo" ở màn đăng nhập (chọn vai trò không mật khẩu, chỉ cho bản dev) bỏ khỏi giao diện
theo yêu cầu bỏ nội dung demo; màn `RoleSelectionScreen` vẫn còn (dùng cho test).
