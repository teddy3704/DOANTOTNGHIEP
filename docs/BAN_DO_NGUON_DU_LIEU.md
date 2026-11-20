# Bản đồ nguồn dữ liệu, phạm vi nhập, quy tắc nhóm và phân quyền (21/11/2026)

Tài liệu hiện hành cho đợt nâng cấp sau góp ý 20/11. Chỉ số tổng và bí danh (GV-1..GV-4); không có tên đăng nhập,
MSSV hay dòng dữ liệu. Đối chiếu cá nhân nằm ngoài Git: `D:\DLU-LMS\RealData\doi-chieu-20-11\`.

## 1. Nguồn

Bản xuất Moodle 4.x do GVHD cung cấp, `D:\DLU-LMS\RealData\Data_11-2026\Data_11-2026\` (19 CSV + `query.txt`),
không có dòng tiêu đề, `NULL` không ngoặc. Thứ tự cột theo `install.xml` MOODLE_401_STABLE (manifest trong
`database/real/10_stage.sql`). Toàn trường: 9.058 khóa (`dlu_course.csv`), 43.835 người dùng (`dlu_user.csv`, chỉ
`deleted = 0`; cột: id, auth, deleted, username, email — email bị bỏ trước khi vào PostgreSQL).
`dlu_course_cntt.csv` = 173 khóa của 20 danh mục CNTT. Dữ liệu chụp đến khoảng 04/11/2026 (thay đổi ghi danh mới nhất).

## 2. Nguồn → khóa → bảng/view → API → màn hình

| Nội dung | CSV (cột) | Bảng / view | API | Màn hình |
| --- | --- | --- | --- | --- |
| Người dùng | dlu_user (c0 id, c3 username) | `lms."user"` (2.996, phạm vi CNTT); `realimport.scope_users` (người ngoài phạm vi cũ, chỉ id + username) | đăng nhập | Đăng nhập (MSSV / tên đăng nhập) |
| Vai trò | dlu_role (c0 id, c2 shortname, c5 archetype) | `lms.role` | — | — |
| Ngữ cảnh khóa | dlu_context (c0 id, c1 level = 50, c2 instanceid = courseid) | `lms.context` | — | — |
| Phân công GV | dlu_role_assignments (c1 roleid, c2 contextid, c3 userid) | `realimport.scope_teaching` → `derived.teaching_assignments` (teacherid, courseid, roles[]) | `/teachers/{id}/classes*`, kiểm quyền mọi API lớp/điểm danh | Lớp tôi dạy |
| Lớp học phần | dlu_course (c0 id, c1 category, c3 fullname, c4 shortname, c5 idnumber, c11 start, c12 end) | `realimport.scope_courses` → `derived.teaching_courses` | như trên | Lớp tôi dạy, chi tiết lớp |
| Ghi danh SV | dlu_enrol (c0 id, c1 method, c2 status, c3 courseid) + dlu_user_enrolments (c1 status, c2 enrolid, c3 userid) + vai trò student ở ngữ cảnh lớp | `realimport.student_enrolments` (173 lớp, có sẵn) + `realimport.scope_roster` → `derived.class_roster` | `/classes/{id}/students`, ảnh chụp buổi điểm danh | Sinh viên của lớp, điểm danh |
| Học kỳ | danh mục "Học kỳ N" trong "Năm học" (CNTT); tên lớp "HKn YYYY-YYYY"; ngày bắt đầu | `derived.course_terms`, `derived.teaching_courses.term_source` | summary `terms`, `termSource`, `termEstimated` | chip học kỳ; "(ước theo ngày bắt đầu)" |
| Mã môn | idnumber / shortname khớp `\d{2}[A-Z]{2}\d{4}[A-Z]?` | `course_code` | `groupBy=subject` | Nhóm theo Môn |
| Khóa tuyển, ngành, lớp hành chính | **không có trong bản xuất** | `derived.student_academic_profile` (cột NULL trên real) | roster `groupBy=cohort/major` | nhóm "Chưa xác định" |
| Bài tập, bài kiểm tra, điểm | dlu_assign*, dlu_quiz*_cntt, dlu_grade_* (lọc CNTT) | `lms.*`, các view derived cũ | các API cũ | Bài tập/bài kiểm tra, Phân tích (chỉ lớp đủ dữ liệu) |
| Điểm danh LMS | không có attendance/session/log; có grade item `mod/attendance` | `derived.student_attendance_summary` (điểm %, số buổi NULL) | `/classes/{id}/attendance` (lms), `/students/{id}/attendance` | "Điểm chuyên cần từ LMS" |
| Điểm danh trên app | do ứng dụng tạo | `app.attendance_sessions/records/audit/requests` | `/attendance/*` | Điểm danh (GV), Chuyên cần (SV) |

## 3. Phân loại

| Trạng thái | Nội dung |
| --- | --- |
| Có nguồn và đã nạp | 173 lớp CNTT đầy đủ (bài tập, quiz, điểm); phân công và ghi danh của **mọi** lớp có GV trong phạm vi (v3) |
| Có nguồn nhưng trước 21/11 chưa nạp | phân công GV và ghi danh của 501 lớp ngoài CNTT do GV CNTT dạy → nay nạp ở v3 (`80_teaching_scope.sql`) |
| Có nguồn nhưng bản xuất đã lọc CNTT | course_modules, quiz, quiz_attempts, grade_items của lớp ngoài CNTT (không có → lớp "Chỉ có ghi danh", không dựng số 0) |
| Đã nạp nhưng lọc sai (đã sửa) | "Cần hỗ trợ" lọc theo học phần giữ mức/lý do của học phần khác (sửa ở server và app, test SupportCourseScopeTest) |
| Không tìm thấy trong các nguồn đã kiểm | khóa tuyển, ngành, lớp hành chính, cohort, groups, buổi/trạng thái điểm danh Moodle, user_lastaccess (đã kiểm 19 CSV + query.txt) |

## 4. Quy tắc

- **Phân công GV** = vai trò `teacher` / `editingteacher` (shortname hoặc archetype) ở ngữ cảnh khóa (contextlevel 50).
  Gom theo (người, lớp), giữ danh sách vai trò (một người có cả hai vai trò ở một lớp: một dòng). Giữ người đồng giảng.
  Không suy từ tên môn, người chấm, log, hay manager/coursecreator. Vai trò theo từng lớp, không có nhãn toàn cục.
- **GV trong phạm vi** = có ≥ 1 lớp CNTT; **lớp trong phạm vi** = mọi lớp các GV đó có vai trò giảng dạy (trừ site id 1).
- **SV của lớp** = `user_enrolments.status = 0`, `enrol.status = 0`, có vai trò student ở ngữ cảnh lớp; khử trùng
  (người, lớp), giữ các phương thức ghi danh (8 trường hợp có ≥ 2 phương thức). 4 dòng ghi danh trỏ tới người không
  có trong `dlu_user.csv` (đã xóa) bị bỏ và được đếm trong báo cáo import.
- **Học kỳ**: DANH_MUC (169 lớp CNTT) > TEN_LOP (2) > NGAY_BAT_DAU (499, ước: tháng 7–11 = HK1, 12 = HK2 cùng năm học,
  1–5 = HK2, 6 = HK3 năm trước; khớp 167/171 lớp có học kỳ chứng minh được) > NULL. Không gọi học kỳ mới nhất của bản
  xuất là "học kỳ hiện tại ngoài đời"; "Cần hỗ trợ" vẫn chỉ xét lớp bắt đầu từ 15/07/2026 (quy tắc cũ, ghi rõ).
- **Nhóm theo Môn** = mã học phần trong LMS; lớp không có mã nằm ở "Chưa có mã môn trong LMS", không ghép theo tên.
  Hai lớp trùng tên là hai lớp riêng (roster, điểm, quyền theo courseid).
- **Khóa tuyển / Ngành** theo hồ sơ TỪNG sinh viên; không có giá trị → "Chưa xác định" (vẫn trong tổng); nhiều giá
  trị khác nhau → "Nhiều giá trị" (không chọn tùy ý bằng LIMIT 1). Nhãn trong tên lớp (vd. CTK48B) chỉ là tên lớp.
- **Đếm**: lượt ghi danh = số cặp (SV, lớp); sinh viên = số người khác nhau. Tổng của tập lọc do máy chủ tính trên cả
  tập, không phải trang đang hiện. Tỷ lệ = tổng tử số / tổng mẫu số, không trung bình các tỷ lệ.

## 5. Phân quyền

- JWT principal = (userId, role). Path `/dev/teachers/{id}` và `/dev/students/{id}` phải trùng principal (SecurityConfig).
- Mọi API lớp/điểm danh kiểm `derived.teaching_assignments` cho (principal, courseid của lớp hoặc của buổi) → 403
  `NOT_YOUR_CLASS`. courseId/sessionId/userId trong request chỉ là bộ chọn.
- Sinh viên chỉ đọc điểm danh của chính mình (theo principal), chỉ buổi đã chốt.
- Lớp cố vấn (Portal) là quan hệ khác, không mở quyền điểm danh.
- Cache máy chủ: khóa = path (có principal) + query + chế độ trình chiếu; mọi lệnh ghi xóa cache; điểm danh không cache.
  App: đổi tài khoản tạo shell mới (lựa chọn lớp không mang sang), cache offline xóa khi đăng xuất.
- Ẩn danh: TeacherAnonymizer như mọi API giảng viên; chế độ trình chiếu tắt tìm MSSV ở cả máy chủ.

## 6. Số liệu v3 (báo cáo import `D:\DLU-LMS\RealData\import-v3-report-*.txt`)

24 GV trong phạm vi · 670 lớp (169 đủ dữ liệu, 501 chỉ ghi danh) · 1.410 phân công (người, lớp) · 58.910 ghi danh SV ·
đối chiếu phân công 173 lớp CNTT với view gốc: lệch 0 · roster trong phạm vi: lệch 0 · 4 lớp CNTT không có GV (65 ghi danh).

| Bí danh | Lớp theo CSV gốc | Trong 173 CNTT | DB v3 | API | Lệch |
| --- | ---: | ---: | ---: | ---: | ---: |
| GV-1 | 109 | 22 | 109 | 109 | 0 |
| GV-2 | 70 | 17 | 70 | 70 | 0 |
| GV-3 | 46 | 4 | 46 | 46 | 0 |
| GV-4 | 60 | 24 | 60 | 60 | 0 |

Đây là số lớp **lịch sử trong bản xuất** (mọi năm học có trong dữ liệu), không phải số lớp đang dạy học kỳ này.
