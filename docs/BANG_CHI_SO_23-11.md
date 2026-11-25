# Bảng nguồn của từng chỉ số (23/11/2026)

Đo trên `lms_mobile_group_real_v3` (cụm thử 127.0.0.1:55499, hồ sơ `real`). Mọi số liệu đến từ **bản xuất Moodle tháng
11/2026** do GVHD cung cấp (CSV, không phải kết nối trực tiếp tới LMS). Thời điểm dữ liệu: bài nộp mới nhất trong bản xuất
**12/11/2026** (`max(lms.assign_submission.timemodified)`, app hiện ở màn So sánh tiến độ); thay đổi ghi danh mới nhất
khoảng 04/11/2026. Không có MSSV, tên hay dòng dữ liệu trong tài liệu này.

Phân loại kết quả: **Chính thức** (đúng số LMS/Portal ghi) · **Hỗ trợ học tập** (do app tính theo quy tắc nêu dưới, không
phải kết quả học vụ) · **Ghi nhận trên app** (dữ liệu người dùng app tạo).

## 1. Chỉ số sinh viên

| Chỉ số | Nguồn | Công thức | Phạm vi | Thời điểm | Khi thiếu dữ liệu | Giới hạn | Loại |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Tiến độ học phần | `derived.student_course_overview.progress_percentage` (assign_submission, quiz_attempts, grade_items) | hoạt động có chấm điểm đã nộp/làm ÷ hoạt động có chấm điểm × 100 | 173 lớp CNTT đủ dữ liệu | bản xuất | "Chưa có dữ liệu" (không ghi 0%) | không có course_modules_completion: không tính xem tài liệu | Hỗ trợ học tập |
| Việc cần làm, hạn, trạng thái | `derived.unified_tasks` (assign, quiz) | đã nộp = submission `submitted`; quiz xong = attempt `finished`; quá hạn = chưa xong và hạn < bây giờ | lớp đủ dữ liệu | bản xuất; hạn so với giờ máy chủ | việc không hạn → nhóm "Chưa có hạn" | trạng thái sau thời điểm xuất không cập nhật | Chính thức (trạng thái LMS) |
| Điểm từng mục, sổ điểm | `derived.student_grade_overview` (grade_items, grade_grades) | đúng số LMS | lớp đủ dữ liệu | bản xuất | "Chưa chấm" | — | Chính thức |
| Điểm cần đạt | GradeForecastService | điểm đã có × trọng số + phần còn lại; "cần" = % trung bình phải đạt ở mọi mục chưa chấm để tổng ≥ mục tiêu (mặc định đạt = 50%) | lớp có sổ điểm | bản xuất | không tính khi chưa có mục nào/trọng số | trọng số theo `aggregationcoef2` (owner duyệt 13/11), cấu trúc tối đa 2 cấp | Hỗ trợ học tập |
| GPA dự kiến | bảng điểm Portal của SV + giả định do SV chọn | (GPA × TC tích lũy + Σ TC × điểm hệ 4 giả định) ÷ (TC tích lũy + TC mới); học cải thiện: thay điểm cũ nếu cao hơn | SV có tệp bảng điểm (real) / Portal mô phỏng (demo) | thời điểm tệp | "Chưa liên kết Portal" | không phải GPA chính thức | Hỗ trợ học tập |
| Điểm chuyên cần LMS | grade item `mod/attendance` | đúng điểm LMS | lớp có mục điểm danh trong sổ điểm | bản xuất | "Không có điểm chuyên cần" | **không có số buổi** → không trình bày thành tỷ lệ có mặt | Chính thức |
| Tỷ lệ có mặt trên app | `app.attendance_records` | (Có mặt + Đi trễ) ÷ (Có mặt + Đi trễ + Vắng); chỉ buổi đã chốt, chưa hủy, ngày ≤ hôm nay | buổi GV tạo trên app | thời gian thực của app | "Chưa có buổi" | Vắng có phép và Chưa ghi nhận không vào mẫu số; SV chỉ thấy của mình | Ghi nhận trên app |
| Kế hoạch tuần, mục của bạn | `app.study_plan_items` | tự động: StudyPlanner (hạn, ước lượng phút theo loại việc); của bạn: SV chọn ngày/phút | SV | thời gian thực của app | "Chưa có kế hoạch" | "Đã học" (tick) ≠ "Đã nộp/làm trên LMS" (hiện riêng) | Ghi nhận trên app |
| Phút học tập trung | `app.study_sessions` | Σ phút tập trung, trừ thời gian tạm dừng, tối đa thời lượng phiên | SV | thời gian thực | 0 phút là số đo thật (đã tải được) | một phiên / thời điểm bắt đầu (không trùng) | Ghi nhận trên app |

## 2. Chỉ số giảng viên

| Chỉ số | Nguồn | Công thức | Phạm vi | Khi thiếu | Giới hạn | Loại |
| --- | --- | --- | --- | --- | --- | --- |
| Lớp tôi dạy (số lớp, SV) | `derived.teaching_assignments` + `derived.class_roster` | tập id lớp có vai trò teacher/editingteacher; SV = ghi danh đang bật, vai trò student | 24 GV CNTT, mọi lớp của họ (674) | — | lớp ngoài CNTT chỉ có ghi danh | Chính thức |
| Đã nộp / chưa nộp / nộp muộn | `derived.teacher_assignment_monitoring` | nộp muộn = timemodified > hạn | lớp đủ dữ liệu | "Chỉ có ghi danh" | sau thời điểm xuất không cập nhật | Chính thức |
| **So sánh tiến độ các lớp** (mới) | `/classes/comparison` | tiến độ lớp = trung bình tiến độ của SV **có số liệu**; mẫu số hiện rõ: n/N SV, số hoạt động | lớp trong học kỳ/môn đã chọn | nhóm "Chưa có dữ liệu tiến độ" kèm lý do, không có số | chỉ xếp hạng lớp có ≥ 50% SV có số liệu; lớp ít hơn xếp riêng | Hỗ trợ học tập |
| Điểm theo dõi / Cần hỗ trợ | `RiskScore` (cùng quy tắc với `derived.student_risk_indicator`) | cộng điểm: chưa nộp ≥14 ngày +40, 7–13 ngày +25 (chỉ khi đang có bài quá hạn); ≥3 bài quá hạn +30, 1–2 bài +15; tiến độ <30% +25, <60% +10; không nộp/làm gì 7 ngày +10 (khi có bài quá hạn); tối đa 100. Theo dõi ≥ 30, Cần hỗ trợ ≥ 60 | SV có dữ liệu | không xếp mức | **quy tắc cộng điểm, không phải mô hình AI**, chưa được kiểm định dự báo; mỗi dòng có lý do và số gốc | Hỗ trợ học tập |
| Dự báo qua môn của lớp | GradeForecastService cho từng SV | như "Điểm cần đạt" với mục tiêu đạt môn | lớp có sổ điểm | "Chưa đủ dữ liệu điểm" | phép tính số học trên điểm hiện có | Hỗ trợ học tập |
| Điểm danh trên app | `app.attendance_*` | như trên; số của lớp = tổng gộp mọi lượt (không trung bình các tỷ lệ) | buổi do GV tạo | — | dữ liệu thử (is_test) không vào số thật | Ghi nhận trên app |

## 3. Đối chiếu một trường hợp cụ thể (cách làm)

1. Mở **Cần hỗ trợ** → chạm một SV: app hiện từng lý do kèm điểm (ví dụ "3 bài quá hạn (≥3 bài) +30") và số gốc
   (`metrics`: ngày chưa nộp, số bài quá hạn, tiến độ, số lần nộp 7 ngày).
2. Đối chiếu bằng SQL chỉ đọc (không in dòng): `derived.teacher_student_monitoring` cùng `courseid`, `userid` → cột
   `overdue_tasks`, `days_since_last_activity`, `progress`, `events_last_7_days`; cộng điểm theo bảng trên phải ra đúng
   điểm app hiện. Kiểm thử `RiskScore`/`TeacherSupportServiceTest` khóa cùng bảng điểm.
3. **So sánh tiến độ**: số "30/40 SV có số liệu" = `count(progress_percentage IS NOT NULL)` của lớp trong
   `derived.student_course_overview` ∩ `derived.class_roster`; IT `classComparisonCoversEveryClassOnceWithConsistentDenominators`
   kiểm mọi lớp của GV nhiều lớp nhất nằm đúng một nhóm và tử số ≤ mẫu số.
