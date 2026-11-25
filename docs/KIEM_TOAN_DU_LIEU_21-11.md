# Kiểm toán dữ liệu 21/11 (đợt c) và danh mục cần xin cô

Không có MSSV, tên đăng nhập hay dòng dữ liệu cá nhân. Số liệu đo trên `lms_mobile_group_real_v3` (cụm thử 55499) và bản xuất
`Data_11-2026` (đọc dòng tiêu đề/cấu trúc, không in dòng). Phân loại: **A** có và dùng đúng · **B** có nhưng chưa nhập/nối/hiện đúng
· **C** có nhưng chưa đủ/chưa cập nhật · **D** chưa được cung cấp · **E** cần xác nhận quy tắc.

## 1. Nguồn đã nhận

Bản xuất Moodle 11/2026 (theo `query.txt` cô gửi): `dlu_course` (toàn trường), `dlu_course_cntt`, `dlu_course_categories_cntt`,
`dlu_course_modules_cntt`, `dlu_course_sections`, `dlu_modules`, `dlu_enrol`, `dlu_user_enrolments`, `dlu_role`,
`dlu_role_assignments`, `dlu_context`, `dlu_user` (**chỉ 5 cột**: id, auth, deleted, username, email), `dlu_assign`,
`dlu_assign_submission`, `dlu_assign_grades`, `dlu_grade_items`, `dlu_grade_grades`, `dlu_quiz_cntt`, `dlu_quiz_attempts_cntt`,
`dlu_quiz_grades_cntt`. Ngoài ra: bảng điểm + rèn luyện Portal của 2 sinh viên tự cung cấp (ngoài repo); Portal API mô phỏng.

## 2. Bảng kiểm toán

| Chức năng | Dữ liệu cần | Nguồn đã có | Khóa nối | Bao phủ | Thiếu ở bước nào | Loại | Cần xin |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Phân công GV | vai trò teacher/editingteacher ở ngữ cảnh lớp | role_assignments + context + role | userid, contextid → course | 4 GV đối chiếu CSV = DB = API = UI theo **tập ID** (109/70/46/60) | — | A | — |
| Danh sách lớp | ghi danh đang bật + vai trò student | user_enrolments + enrol + role_assignments | userid, enrolid → courseid | 23.181 SV trong lớp của 24 GV CNTT | — | A | — |
| MSSV trên danh sách lớp | mã SV theo người | `lms.user.idnumber` (đặt từ tên đăng nhập 7 số) và tên đăng nhập | userid | 22.163 / 23.181 (đợt b sửa ánh xạ: +9 người có `MSSV@dlu.edu.vn`) | view `derived.class_roster` (đã sửa) | B → A | — |
| MSSV của 1.018 tài khoản còn lại | bảng userid → MSSV chính thức | **không có** (dlu_user không có idnumber) | userid | 0 | nguồn | D | mục 4.1 |
| Khóa tuyển của SV | khóa theo người | **không có**: dlu_user 5 cột; `lms.user` institution/department/city = 0/2.996; Moodle cohort không xuất; view hồ sơ gán `NULL` cố định | userid hoặc MSSV | 0 | nguồn | D | mục 4.2 |
| Ngành / lớp sinh hoạt của SV | ngành, mã lớp theo người | như trên | userid hoặc MSSV | 0 | nguồn | D | mục 4.2 |
| Ngành/chương trình của LỚP (danh mục) | tên danh mục cha | `dlu_course.category` (toàn trường) + `dlu_course_categories_cntt` (chỉ nút năm học/học kỳ) | category id | tên các nút cha 2, 4, 5, 6 **không có** | nguồn (danh mục đầy đủ) | C | mục 4.3 |
| Học kỳ của lớp | danh mục "Học kỳ N" / năm học | categories_cntt | category | 173 lớp CNTT theo danh mục; lớp khác theo tên lớp hoặc ước theo ngày (ghi "ước") | — | A (CNTT) / E (ước) | 4.3 giúp bỏ ước |
| Bài tập, nộp bài, điểm bài | assign, submission, grades | có cho lớp CNTT | course, assignment | 173 lớp CNTT | 501 lớp ngoài CNTT không có (chỉ ghi danh) | A / C | 4.4 (nếu cần) |
| Quiz | quiz, attempts, grades | `_cntt` | course, quiz | 173 lớp CNTT | như trên | A / C | 4.4 |
| Sổ điểm, điểm thành phần | grade_items, grade_grades | có | courseid, itemid, userid | lớp CNTT | — | A | — |
| Tiến độ hoàn thành hoạt động | course_modules_completion | **không có** trong bản xuất 11/2026; DB có 77.737 dòng **thay thế suy từ nộp bài/lượt làm** (`30_substitutes.sql`) | cmid, userid | tiến độ = bài đã nộp, không phải xem/hoàn thành tài liệu | nguồn | C (thay thế) / D (thật) | mục 4.5 |
| Điểm danh LMS theo buổi | attendance, attendance_sessions, attendance_log, statuses | **không có**; chỉ có điểm mục điểm danh trong sổ điểm | sessionid, studentid | 0 buổi (bảng `lms.attendance*` rỗng) | nguồn | D | mục 4.6 |
| Điểm danh trên app | bảng `app.attendance_*` | do GV ghi trên app | sessionid, userid | theo sử dụng | — | A | — |
| Nhật ký hoạt động (ngày truy cập) | logstore_standard_log | **không có**; DB có 65.105 dòng thay thế **chỉ gồm sự kiện nộp bài** | userid, courseid | app ghi "ngày chưa nộp bài", không ghi "ngày không vào lớp" | nguồn | C (thay thế) / D (thật) | mục 4.5 |
| Bảng điểm, CTĐT, rèn luyện, quyết định | Portal | 2 SV tự cung cấp + API mô phỏng | MSSV | 2 người | nguồn chính thức | D (thật) / mô phỏng ghi rõ | 4.7 |
| Thời khóa biểu chính thức | lịch học theo lớp | **không có** | mã lớp HP | 0 | nguồn | D | 4.8 |
| Tên SV | họ tên | **không có** (dlu_user không có họ tên; app dùng MSSV) | userid | 0 | nguồn — có chủ đích | D | không xin (không cần cho chức năng) |

## 3. 1.018 tài khoản chưa có MSSV (đo theo vai trò và phạm vi)

> **Đính chính 23/11.** Bảng 21/11 ghi nhóm giảng dạy = 182, nên 182 + 784 + 47 = 1.013 ≠ 1.018. Truy vấn 21/11 không được lưu;
> không định nghĩa nào kiểm được trên dữ liệu hiện tại cho ra 182 (vai trò `editingteacher` → 183; mọi vai trò giảng dạy → 187;
> "dạy lớp khác lớp mình học" → 187). Số dưới đây lấy từ truy vấn **đã lưu và chạy lại được**:
> `database/audit/2026-11-23_missing_student_code.sql` (chỉ số đếm), kết quả `D:\DLU-LMS\Logs\audit-mssv-23-11.txt`.

Ba đơn vị đếm khác nhau: **lượt ghi danh** (dòng danh sách lớp) 58.971, trong đó 3.741 lượt chưa có MSSV · **tài khoản**
(userid duy nhất) 23.181, trong đó 1.018 chưa có MSSV · **sinh viên duy nhất**: không xác định được cho nhóm chưa có MSSV
(một người có thể có nhiều tài khoản; không ghép theo tên). MSSV là thuộc tính của tài khoản: 0 tài khoản lúc có lúc không.

| Nhóm (phân hoạch đầy đủ, mỗi tài khoản đúng một nhóm theo thứ tự) | Số tài khoản |
| --- | ---: |
| A. Có vai trò giảng dạy ở ít nhất một lớp (tài khoản cán bộ/GV được ghi danh vai trò student ở lớp khác) | 187 |
| B. Không dạy lớp nào, chỉ ở lớp chỉ có ghi danh (ngoài CNTT) | 784 |
| C. Không dạy lớp nào, có ở ít nhất một lớp đủ dữ liệu | 47 |
| Còn lại | 0 |
| **Tổng** | **1.018** |
| Theo lớp (đếm chồng): ở lớp chỉ ghi danh 991 tài khoản / 184 lớp; ở lớp đủ dữ liệu 61 tài khoản / 22 lớp | — |
| Dạng tên đăng nhập: chỉ chữ 377 · 2 chữ + 7 số 291 · chữ + số khác 256 · dạng email 94 | — |
| (Mô tả, đếm chồng, theo tên lớp 21/11) ở lớp ôn thi / chứng chỉ / tập huấn | ≈ 383 |

Hệ quả: không nói "1.018 sinh viên thiếu MSSV". Đúng là "1.018 tài khoản trong danh sách lớp chưa có MSSV, trong đó 187 là
tài khoản có vai trò giảng dạy"; số sinh viên thật sự thiếu MSSV ≤ 831 (B + C) và chỉ xác định được khi có bảng userid → MSSV.

Tên đăng nhập của nhóm này không phải mã số (dạng chữ, chữ + số, email); 291 có dạng "2 chữ + 7 số" nhưng **không** được coi là MSSV khi
chưa có quy tắc chính thức. Không ghép theo tên. App hiện "Không có MSSV · ID LMS n" để vẫn phân biệt được khi điểm danh.

## 4. Danh mục xin cô (ưu tiên, tối thiểu)

1. **(Cao) Định danh sinh viên** — cho các userid đang ghi danh vai trò student: `dlu_user.id`, `idnumber` (MSSV) — hoặc xác nhận
   quy tắc cho tên đăng nhập dạng "2 chữ + 7 số". Khóa: `id`.
2. **(Cao) Khóa tuyển, ngành, lớp sinh hoạt theo SV** — một trong hai:
   a. Moodle: `dlu_cohort(id, idnumber, name)` + `dlu_cohort_members(cohortid, userid)` nếu trường dùng cohort; hoặc
      `dlu_user_info_field` + `dlu_user_info_data(userid, fieldid, data)` nếu khóa/ngành lưu ở trường hồ sơ; hoặc cột
      `department`, `institution` của `dlu_user`.
   b. Phòng đào tạo/Portal: bảng `MSSV, ma_lop_sinh_hoat, khoa_tuyen, ma_nganh, ten_nganh`. Khóa: MSSV.
   App đã có cơ chế nhóm theo từng SV (API `groupBy=cohort|major`); khi có dữ liệu chỉ cần nạp vào `derived.student_academic_profile`.
3. **(Trung bình) Danh mục khóa học đầy đủ** — `dlu_course_categories(id, name, parent, path)` toàn bộ (hiện chỉ có nút năm học/học kỳ
   của CNTT; thiếu tên nút 2, 4, 5, 6 và danh mục các khoa khác) — để nhóm lớp theo chương trình/ngành và bỏ học kỳ "ước".
4. **(Trung bình) Hoạt động của lớp ngoài CNTT mà GV CNTT dạy** — `assign/submission/grades`, `quiz/attempts`, `grade_items/grades`
   lọc theo các course id đó (danh sách id có thể xuất từ `realimport.scope_courses`, 501 lớp).
5. **(Trung bình) Tiến độ và truy cập** — `dlu_course_modules_completion(coursemoduleid, userid, completionstate, timemodified)`;
   tùy chọn `dlu_logstore_standard_log` rút gọn (userid, courseid, timecreated) cho "ngày không vào lớp".
6. **(Trung bình) Điểm danh Moodle theo buổi** (nếu dùng mod_attendance): `attendance`, `attendance_sessions`, `attendance_log`,
   `attendance_statuses` của các lớp trong phạm vi.
7. **(Thấp) Portal chính thức** — bảng điểm/CTĐT/rèn luyện/quyết định qua API thật (khóa MSSV), thay dữ liệu mô phỏng.
8. **(Thấp) Thời khóa biểu chính thức** — mã lớp học phần, thứ, tiết/giờ, phòng, tuần học. Hiện app chỉ có lịch **hạn nộp** và kế hoạch
   tự lập, đã đổi tên để không gọi là lịch học.

Không cần: toàn bộ database, mật khẩu, họ tên, email.
