# Điểm mới so với Moodle (LMS) và Portal đào tạo

Nguyên tắc của bản gọn: việc LMS hoặc Portal đã làm tốt thì ứng dụng **không làm lại**, chỉ có nút "Mở trên LMS".
Mỗi màn được giữ phải là một điểm khác biệt. Bằng chứng ở cột cuối là tệp mã nguồn và test trong repo.

Về dự đoán của Moodle: Moodle 4.x **có** mô hình dự đoán (Analytics, ví dụ "Students at risk of dropping out").
Mô hình này phải được quản trị viên bật, cấu hình và có đủ nhật ký truy cập để huấn luyện. Nó cho ra danh sách dự đoán,
không kèm bảng điểm cộng theo từng dấu hiệu, không có nhắc soạn sẵn theo lý do. Bản xuất dữ liệu của trường không có nhật ký
truy cập, nên ở đây ứng dụng dùng **quy tắc tính điểm** công khai từ dữ liệu nộp bài; ứng dụng không dùng trí tuệ nhân tạo hay học máy.

## Bảng đối chiếu

| Việc | LMS hoặc Portal đã làm | Ứng dụng làm thêm (màn trong bản gọn) | Bằng chứng |
|---|---|---|---|
| Biết mình có nguy cơ không | LMS: không cho sinh viên thấy mức cảnh báo | **Tổng quan**: mức Xanh, Vàng, Đỏ; nguyên nhân cụ thể ("3 bài quá hạn") | `frontend/lib/screens/gon/student_gon.dart` (StudentOverviewTab); `RiskScore.java`; test CB-01…CB-04, CB-11 |
| Vì sao ở mức này | LMS: không có | Bảng "Vì sao ở mức này": dấu hiệu, giá trị, điểm cộng, tổng, ngưỡng từ máy chủ | `frontend/lib/widgets/why_level.dart`; `LearningHealthService.java`; test CB-05 |
| Làm gì để lên mức tốt hơn | LMS: danh sách việc theo hạn, không xếp theo tác động | "Nộp 1 trong 3 bài quá hạn thì điểm giảm từ 90 xuống 15, lên mức Xanh", có nút "Mở trên LMS" | `RiskImprovement.java`; test CB-06 |
| Cần đạt bao nhiêu ở các bài còn lại | LMS: chỉ hiện điểm từng bài | **Điểm cần đạt**: điểm hiện có theo trọng số, phần còn lại, điểm cần cho từng mức, "Cách tính" | `GradeForecastService.java`; `grade_forecast_screen.dart` (ForecastMethodCard); test GPA-01…GPA-03, GPA-08 |
| GPA nếu kỳ này đạt điểm X | Portal: chỉ GPA đã chốt. LMS: không có GPA | **GPA dự kiến**: ghép điểm Portal với điểm đang học, mức thay đổi, điểm cần cho từng xếp loại, "Xóa giả định" | `LocalTranscriptService.java`, `AcademicEngine.java`, `gpa_simulation_tab.dart`; test GPA-04…GPA-07, GPA-09 |
| Giảng viên biết ai cần hỗ trợ ở mọi khóa | Moodle: chỉ có khi bật mô hình dự đoán, không kèm lý do | **Cần hỗ trợ**: MSSV, mức, nguyên nhân, bài quá hạn, lọc, tìm MSSV | `TeacherSupportService.java`, `teacher_gon.dart` (SupportTab); test CB-07…CB-10 |
| Hỗ trợ thế nào | Moodle: gửi tin nhắn tự soạn | Đề xuất hỗ trợ theo quy tắc, "Nhắc riêng" soạn sẵn đúng lý do, ghi chú | `TeacherSupportService.suggestions`, `remind_one.dart`, `teacher_notes_screen.dart` |
| Lớp có khả năng qua môn không | Moodle: không dự báo qua môn | **Dự báo qua môn**: 5 nhóm có định nghĩa, chạm nhóm xem danh sách, nhắc cả nhóm | `GradeForecastService.passBand`, `class_forecast_section.dart`; test DB-01…DB-07 |
| Cố vấn học tập xem lớp | Portal: điểm; LMS: hoạt động; hai nơi tách rời | **Lớp cố vấn** (chỉ tài khoản cố vấn): điểm Portal kết hợp hoạt động LMS | `AdvisorPortalService.java`, `advisor_class_screen.dart` |
| Nhận nhắc của giảng viên | LMS: thông báo chung | Chuông có số đếm nhắc riêng của giảng viên | `notification_bell.dart` |

## Chức năng bị ẩn ở bản gọn và lý do

Code, API và test vẫn giữ. Bản đầy đủ: `--dart-define=APP_MODE=day_du`. Ở sinh viên, các tiện ích phụ vẫn mở được từ **Cá nhân › Tiện ích khác**.

| Chức năng | Lý do ẩn |
|---|---|
| Danh sách khóa học, chi tiết khóa (nội dung, việc, điểm từng bài, chuyên cần) | LMS đã có |
| Danh sách Việc cần làm riêng, Lịch, xuất lịch | LMS đã có (Timeline, Lịch). Ở Tổng quan chỉ còn 3 việc ưu tiên |
| Bảng điểm Portal, Rèn luyện, Chương trình, Quyết định | Portal đã có. Bảng điểm còn ở mức chi tiết trong GPA dự kiến, Rèn luyện ở Cá nhân |
| Tab Phân tích học tập, Kế hoạch tuần, Mục tiêu, Học tập trung, Thành tích, Báo cáo tuần, Gợi ý học, So sánh với bạn | Không thuộc ba điểm nổi bật (vẫn có trong Cá nhân › Tiện ích khác) |
| Thẻ ghi nhớ, ôn tập SM-2 | Không thuộc ba điểm nổi bật (vẫn có trong Cá nhân) |
| Trang chủ giảng viên cũ, biểu đồ so sánh tiến độ, số bài cần chấm | LMS đã có (chấm bài, báo cáo hoàn thành) |
| Chi tiết khóa của giảng viên: sinh viên, bài tập, bài kiểm tra, tab Phân tích | LMS đã có; phần riêng (cần hỗ trợ, dự báo) đã thành tab |
| Phân tích bài kiểm tra | Moodle đã có báo cáo bài kiểm tra |
| Bản đồ nhiệt, xu hướng theo tuần, biểu đồ phụ | Không thuộc ba điểm nổi bật |
| Tìm kiếm toàn ứng dụng | Kết quả dẫn tới màn kiểu LMS đã ẩn. Tìm theo MSSV nằm trong Cần hỗ trợ |
