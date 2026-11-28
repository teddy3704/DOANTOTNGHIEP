# Đối chiếu khẳng định của báo cáo với mã nguồn và dữ liệu (P2, ngày 28/11/2026)

Kiểm trên nhánh `tinh-gon-sau-bao-ve`: mã của đợt 27/11 (commit `01d8fbe`) cùng các thay đổi 28/11 chưa commit, và CSDL
`lms_mobile_group_real_v4` (cụm 55499). Mỗi dòng ghi một trong ba kết quả: ĐÚNG, SAI (kèm giá trị thật) hoặc NOT_RUN.

Tệp này không chứa số liệu của Trường. Các số tổng hợp từ dữ liệu thật nằm ở `D:\DLU-LMS\RealData\bao-cao-27-11\`.
Mọi dòng SAI được chuyển sang bảng tác động `TAC_DONG_BAO_CAO_2026-11-28.md` (mục P7).

## 1. Giao diện lập trình

| Khẳng định | Kết quả | Minh chứng |
|---|---|---|
| 35 controller | ĐÚNG | Đếm lớp có `@RestController`, không tính `GlobalExceptionHandler` (đó là `@RestControllerAdvice`). Lệnh: `python tools/List-Endpoints.py` |
| 103 điểm cuối | ĐÚNG | Cùng lệnh trên: 103 phương thức `@Get/Post/Put/Delete/PatchMapping`. Trước đợt 27/11 là 34 controller, 100 điểm cuối |
| LmsActivityController đã được tính | ĐÚNG | Có 3 điểm cuối, nằm ở các dòng 25–27 của phụ lục A bên dưới |
| Phụ lục B liệt kê đủ | NOT_RUN | Tệp Word do nhóm quản lý, tôi không mở. Phụ lục A dưới đây sinh tự động từ mã để nhóm so từng dòng |

## 2. Quy mô mã (dòng không rỗng; tệp .dart, .java, .sql, .ps1, .py)

Công cụ: `tools/Measure-CodeSize.ps1`, chỉ đếm tệp Git theo dõi hoặc tệp mới không bị `.gitignore` loại.

| Thư mục | Báo cáo (27/11) | Đo lại trên mã 27/11 | Kết quả 27/11 | Sau thay đổi 28/11 |
|---|---|---|---|---|
| frontend/lib | 130 tệp · 37.181 dòng | 130 · 37.181 | ĐÚNG | 132 · 37.259 |
| frontend/test | 68 · 16.420 | 68 · 16.420 | ĐÚNG | 71 · 16.707 |
| backend/src/main | 144 · 13.041 | 144 · 13.041 | ĐÚNG | 145 · 13.137 |
| backend/src/test | 84 · 9.245 | 84 · 9.245 | ĐÚNG | 86 · 9.386 |
| database | 32 · 7.692 | 31 · 2.433 | SAI về định nghĩa | 35 · 3.189 |
| tools | 62 · 5.547 | 68 · 6.019 (đo 28/11) | SAI, số đã cũ | 72 · 6.266 |

- **database:** con số 32 tệp / 7.692 dòng có tính cả `database/lms_mobile_learning_backup.sql` (5.259 dòng). Tệp này bị `.gitignore` loại (`**/*backup*.sql`), nên không nằm trong repo. Tính theo đúng repo thì là 31 / 2.433.
- **tools:** con số 62 / 5.547 được đếm trước khi thêm các công cụ cuối đợt 27/11 và 28/11.
- Số "Sau thay đổi 28/11" sẽ được đo lại lần cuối trước khi commit và ghi vào bảng tác động.

## 3. Bảo mật

| Khẳng định | Kết quả | Vị trí |
|---|---|---|
| JWT HS256 | ĐÚNG | `backend/src/main/java/com/dlu/lmsmobile/security/JwtTokenProvider.java:32` (`Algorithm.HMAC256`) |
| Hạn 1 giờ | ĐÚNG | `backend/src/main/resources/application.properties:16` (`app.jwt.expirationMs=3600000`); giới hạn 1 ms–24 giờ ở `JwtTokenProvider.java:29` |
| BCrypt cost 12 | ĐÚNG | `security/auth/LocalCredentialProvider.java:19` (`COST = 12`); `UserAccountProvider` dùng chung hằng này |
| Sai 5 lần trong 15 phút thì trả 429 | ĐÚNG | `security/auth/AuthProperties.java:15-16`; `controller/LoginController.java:80` (`TOO_MANY_REQUESTS`, mã `LOGIN_LOCKED`); test `LoginApiTest` |
| Đường dẫn chứa mã người khác thì trả 403 | ĐÚNG | `security/PathIdentityAuthorizationManager.java:32`; test `SecurityVulnerabilityTest`, `TeacherSupportSecurityTest` |
| NOT_YOUR_CLASS 403 | ĐÚNG | `service/TeachingClassService.java:193,201`; `service/AttendanceService.java:550`. Riêng hoạt động LMS của một sinh viên không thuộc lớp trả 403 `NOT_IN_YOUR_CLASS` (`service/LmsActivityService.java:53`) |
| Tên đăng nhập không tồn tại vẫn so với mã băm giả | ĐÚNG | `security/auth/LocalCredentialProvider.java:49`; `UserAccountProvider.java:33` |

## 4. Điểm danh

| Khẳng định | Kết quả | Vị trí |
|---|---|---|
| Có cột version, request_id và bảng audit | ĐÚNG | `database/migrations/2026-11-21_attendance.sql`: `request_id` ở dòng 26, `version` ở dòng 33, bảng `attendance_audit` ở dòng 58, bảng `attendance_requests` ở dòng 70 |
| Ghi đè đồng thời trả 409 MARK_CONFLICT | ĐÚNG | `service/AttendanceService.java:271`; `exception/GlobalExceptionHandler.java:49` (409); test `attendance_conflict_test` (app) và `TeachingScopeV3IT` (backend, trên v3) |

## 5. Chỉ số cảnh báo (`service/RiskScore.java`)

| Khẳng định | Kết quả | Vị trí và ghi chú |
|---|---|---|
| Quá hạn ≥3 bài +30, 1–2 bài +15 | ĐÚNG | Dòng 41–42 |
| Lâu chưa nộp ≥14 ngày +40, 7–13 ngày +25, chỉ tính khi có bài quá hạn | ĐÚNG | Dòng 37–40 (`idleCounts`). Chưa từng nộp bài cũng +40 (dòng 38) |
| Tiến độ <30% +25, <60% +10 | ĐÚNG | Dòng 43–46 |
| Không nộp bài trong 7 ngày +10, chỉ tính khi có bài quá hạn | ĐÚNG | Dòng 48–49 |
| Vàng từ 30, Đỏ từ 60 | ĐÚNG | Dòng 14 (`WATCH = 30`, `NEEDS_SUPPORT = 60`); tổng điểm chặn ở 100 |
| SQL tính tín hiệu khớp Java và view | ĐÚNG | Đo ngày 28/11: lệch 0 trên cả v4 và `real` (số lượt ở `RealData`). **Trước khi sửa** AccuracyBacktestIT lệch trên v3/v4 (đúng bằng số ghi danh có bài `due_unclear`) vì chưa có quy tắc `due_unclear` của đợt 25/11; đã sửa (xem P1 trong BAO_CAO_2026-11-28) |

## 6. Dự báo điểm (`service/GradeForecastService.java`)

| Khẳng định | Kết quả | Vị trí |
|---|---|---|
| Chắc qua, An toàn ≤60, Cần cố gắng ≤85, Nguy cơ cao ≤100, Không còn khả thi, Chưa có điểm | ĐÚNG | `passBand`, dòng 266–275: `SURE_PASS`, `SAFE` ≤ 60, `EFFORT` ≤ 85, `HIGH_RISK` (còn khả thi, tức ≤ 100, dòng 258), `NOT_FEASIBLE`, `NO_DATA` |
| Có chốt chặn cách tổng hợp điểm | ĐÚNG | `supportedAggregation`, dòng 85–96 (đợt 27/11); test `ForecastAggregationGuardTest` |

## 7. Kế hoạch tuần (`service/StudyPlanner.java`)

| Khẳng định | Kết quả | Vị trí |
|---|---|---|
| Bài tập 90 phút, bài kiểm tra 45, tài liệu 20; chia khối 45 phút | ĐÚNG | Dòng 22 (`ASSIGN_MINUTES = 90, QUIZ_MINUTES = 45, RESOURCE_MINUTES = 20, SPLIT_MINUTES = 45`) |
| Quỹ thời gian 30/60/90/120 phút | ĐÚNG | Dòng 19 (`BUDGETS`) |
| Kế hoạch 7 ngày | ĐÚNG | Dòng 20 (`HORIZON_DAYS = 7`) |

## 8. Bản cài

| Khẳng định | Kết quả | Minh chứng |
|---|---|---|
| Phiên bản 1.2.1+13 | ĐÚNG với bản 27/11 | `frontend/pubspec.yaml` tại commit `72c0238`. Bản 28/11 nâng lên 1.2.2+14 (bản cài mới, xem bảng tác động) |
| SHA-256 bắt đầu bằng 29DDB73E | ĐÚNG | `Get-FileHash D:\DLU-LMS\Artifacts\real\dlu-lms-group-v4a-29DDB73E.apk` = `29DDB73E7D29926AC9D1B737B4978C190323F243C4E513F177CCD22E0AE8B25A` (đo 28/11) |

## 9. Số liệu trong `KIEM_KE_DU_LIEU_27-11.md` và `SO_LIEU_BAO_CAO_27-11.md`

| Nhóm | Kết quả | Minh chứng |
|---|---|---|
| Kiểm kê và đối chiếu v4–v3 (KIEM_KE mục 1–2; SO_LIEU mục 1–2) | ĐÚNG | Chạy lại `database/audit/2026-11-27_v4_crosscheck.sql` ngày 28/11: kết quả trùng 100% (62/62 dòng) với `doi-chieu-v4.txt` |
| Thông báo LMS (SO_LIEU mục 4), câu hỏi, groupings, sessions (mục 5) | ĐÚNG | Chạy lại `2026-11-28_report_figures.sql`: các khối này không đổi |
| Hoạt động LMS (SO_LIEU mục 3): số ghi danh, có truy cập, trung vị, phân bố ngày, bảng chéo Đỏ/Xanh | SAI sau P1 | Các số này tính tại giờ thực ngày 27/11; tại mốc dữ liệu (12/11/2026 20:51) phạm vi có thêm một học phần và xuất hiện mức Vàng. Giá trị mới ở `SO_LIEU_DATA_AS_OF.md` và bảng tác động (ngoài repo) |
| Tỷ lệ không đạt theo mức của phép đánh giá (tập chính, mốc 1/3) | ĐÚNG theo quy tắc trước 25/11; SAI so với quy tắc hiện hành | Chạy lại ngày 28/11 trên `lms_mobile_group_real`: trùng số cũ. Theo quy tắc ứng dụng đang dùng (`due_unclear`, trên v4) số khác; đã chọn bộ số theo quy tắc hiện hành (bảng tác động dòng 7–10, ngoài repo) |
| Kiểm thử: flutter 544, mvn 442/0/1, IT 9/9 + 6/6 | ĐÚNG với mã 27/11 | Chạy lại ngày 28/11 lúc 10:42–10:53: `D:\DLU-LMS\Logs\gate-28-11-p0-summary.txt`. Số sau 28/11 ghi ở BAO_CAO_2026-11-28 |

## Phụ lục A. Danh sách điểm cuối sinh từ mã (`python tools/List-Endpoints.py`, ngày 28/11/2026)

Controller có điểm cuối: 35; điểm cuối: 103

| # | Controller | Phương thức | Đường dẫn |
|---|---|---|---|
| 1 | AuthController | POST | `/api/v1/auth/demo-login` |
| 2 | DevFlashcardController | GET | `/api/v1/dev/students/{userId}/courses/{courseId}/flashcards` |
| 3 | DevFlashcardController | POST | `/api/v1/dev/students/{userId}/courses/{courseId}/flashcards` |
| 4 | DevFlashcardController | PUT | `/api/v1/dev/students/{userId}/courses/{courseId}/flashcards/{id}` |
| 5 | DevFlashcardController | DELETE | `/api/v1/dev/students/{userId}/courses/{courseId}/flashcards/{id}` |
| 6 | DevReflectionController | GET | `/api/v1/dev/students/{userId}/reflections` |
| 7 | DevReflectionController | POST | `/api/v1/dev/students/{userId}/reflections` |
| 8 | DevStudentController | GET | `/api/v1/dev/students/{userId}/continue-learning` |
| 9 | DevStudentController | GET | `/api/v1/dev/students/{userId}/tasks` |
| 10 | DevStudentController | GET | `/api/v1/dev/students/{userId}/dashboard` |
| 11 | DevStudentController | GET | `/api/v1/dev/students/{userId}/courses` |
| 12 | DevStudentController | GET | `/api/v1/dev/students/{userId}/courses/{courseId}/analytics` |
| 13 | DevStudentController | GET | `/api/v1/dev/students/{userId}/courses/{courseId}/learning-items` |
| 14 | DevStudentController | GET | `/api/v1/dev/students/{userId}/courses/{courseId}/grades` |
| 15 | DevStudentController | GET | `/api/v1/dev/students/{userId}/courses/{courseId}/grade-categories` |
| 16 | DevStudentController | GET | `/api/v1/dev/students/{userId}/courses/{courseId}/attendance` |
| 17 | DevStudentController | GET | `/api/v1/dev/students/{userId}/courses/{courseId}/tasks` |
| 18 | DevTeacherController | GET | `/api/v1/dev/teachers/{teacherId}/courses` |
| 19 | DevTeacherController | GET | `/api/v1/dev/teachers/{teacherId}/courses/{courseId}/analytics` |
| 20 | FlashcardController | GET | `/api/v1/courses/{courseId}/flashcards` |
| 21 | FlashcardController | POST | `/api/v1/courses/{courseId}/flashcards` |
| 22 | FlashcardController | PUT | `/api/v1/courses/{courseId}/flashcards/{id}` |
| 23 | FlashcardController | DELETE | `/api/v1/courses/{courseId}/flashcards/{id}` |
| 24 | HealthController | GET | `/api/v1/health` |
| 25 | LmsActivityController | GET | `/api/v1/dev/students/{userId}/courses/{courseId}/lms-activity` |
| 26 | LmsActivityController | GET | `/api/v1/dev/teachers/{teacherId}/classes/{courseId}/students/{studentId}/lms-activity` |
| 27 | LmsActivityController | GET | `/api/v1/dev/teachers/{teacherId}/classes/{courseId}/lms-activity` |
| 28 | LoginController | GET | `/api/v1/auth/mode` |
| 29 | LoginController | POST | `/api/v1/auth/login` |
| 30 | NotificationController | GET | `/api/v1/dev/students/{userId}/notifications` |
| 31 | NotificationController | POST | `/api/v1/dev/students/{userId}/notifications/{notificationId}/read` |
| 32 | NotificationController | GET | `/api/v1/dev/teachers/{userId}/notifications` |
| 33 | ReflectionController | GET | `/api/v1/students/me/reflections` |
| 34 | ReflectionController | POST | `/api/v1/students/me/reflections` |
| 35 | SearchController | GET | `/api/v1/dev/students/{userId}/search` |
| 36 | SearchController | GET | `/api/v1/dev/teachers/{teacherId}/search` |
| 37 | StudentAchievementController | GET | `/api/v1/dev/students/{userId}/achievements` |
| 38 | StudentAttendanceController | GET | `/api/v1/dev/students/{userId}/attendance` |
| 39 | StudentCalendarController | GET | `/api/v1/dev/students/{userId}/calendar` |
| 40 | StudentFlashcardReviewController | GET | `/api/v1/dev/students/{userId}/flashcards/due` |
| 41 | StudentFlashcardReviewController | POST | `/api/v1/dev/students/{userId}/courses/{courseId}/flashcards/{id}/review` |
| 42 | StudentForecastController | GET | `/api/v1/dev/students/{userId}/courses/{courseId}/peer-comparison` |
| 43 | StudentForecastController | GET | `/api/v1/dev/students/{userId}/courses/{courseId}/grade-forecast` |
| 44 | StudentHealthController | GET | `/api/v1/dev/students/{userId}/learning-health` |
| 45 | StudentHealthController | GET | `/api/v1/dev/students/{userId}/courses/{courseId}/learning-health` |
| 46 | StudentInsightsController | GET | `/api/v1/dev/students/{userId}/insights` |
| 47 | StudentInsightsController | GET | `/api/v1/dev/students/{userId}/goals` |
| 48 | StudentInsightsController | POST | `/api/v1/dev/students/{userId}/goals` |
| 49 | StudentInsightsController | POST | `/api/v1/dev/students/{userId}/goals/{goalId}/cancel` |
| 50 | StudentNotificationPreferenceController | GET | `/api/v1/dev/students/{userId}/notification-preferences` |
| 51 | StudentNotificationPreferenceController | PUT | `/api/v1/dev/students/{userId}/notification-preferences` |
| 52 | StudentPortalController | GET | `/api/v1/dev/students/{userId}/portal/summary` |
| 53 | StudentPortalController | GET | `/api/v1/dev/students/{userId}/portal/transcript` |
| 54 | StudentPortalController | GET | `/api/v1/dev/students/{userId}/portal/program` |
| 55 | StudentPortalController | GET | `/api/v1/dev/students/{userId}/portal/gpa-simulation` |
| 56 | StudentPortalController | GET | `/api/v1/dev/students/{userId}/portal/conduct` |
| 57 | StudentPortalController | GET | `/api/v1/dev/students/{userId}/portal/decisions` |
| 58 | StudentPortalController | GET | `/api/v1/dev/students/{userId}/portal/sources` |
| 59 | StudentRecommendationController | GET | `/api/v1/dev/students/{userId}/courses/{courseId}/study-recommendations` |
| 60 | StudentRecommendationController | GET | `/api/v1/dev/students/{userId}/study-recommendations` |
| 61 | StudentStudyPlanController | POST | `/api/v1/dev/students/{userId}/study-plan/generate` |
| 62 | StudentStudyPlanController | GET | `/api/v1/dev/students/{userId}/study-plan` |
| 63 | StudentStudyPlanController | PUT | `/api/v1/dev/students/{userId}/study-plan/items/{id}/status` |
| 64 | StudentStudyPlanController | POST | `/api/v1/dev/students/{userId}/study-plan/items` |
| 65 | StudentStudyPlanController | PUT | `/api/v1/dev/students/{userId}/study-plan/items/{id}` |
| 66 | StudentStudyPlanController | DELETE | `/api/v1/dev/students/{userId}/study-plan/items/{id}` |
| 67 | StudentStudySessionController | POST | `/api/v1/dev/students/{userId}/study-sessions` |
| 68 | StudentStudySessionController | GET | `/api/v1/dev/students/{userId}/study-sessions/summary` |
| 69 | StudentTermController | GET | `/api/v1/dev/students/{userId}/terms` |
| 70 | StudentWeeklyReportController | GET | `/api/v1/dev/students/{userId}/weekly-report` |
| 71 | TeacherAttendanceController | GET | `/api/v1/dev/teachers/{teacherId}/classes/{courseId}/attendance` |
| 72 | TeacherAttendanceController | POST | `/api/v1/dev/teachers/{teacherId}/classes/{courseId}/attendance/sessions` |
| 73 | TeacherAttendanceController | GET | `/api/v1/dev/teachers/{teacherId}/attendance/sessions/{sessionId}` |
| 74 | TeacherAttendanceController | GET | `/api/v1/dev/teachers/{teacherId}/attendance/sessions/{sessionId}/audit` |
| 75 | TeacherAttendanceController | PUT | `/api/v1/dev/teachers/{teacherId}/attendance/sessions/{sessionId}/marks` |
| 76 | TeacherAttendanceController | POST | `/api/v1/dev/teachers/{teacherId}/attendance/sessions/{sessionId}/bulk` |
| 77 | TeacherAttendanceController | POST | `/api/v1/dev/teachers/{teacherId}/attendance/sessions/{sessionId}/finalize` |
| 78 | TeacherAttendanceController | POST | `/api/v1/dev/teachers/{teacherId}/attendance/sessions/{sessionId}/cancel` |
| 79 | TeacherForecastController | GET | `/api/v1/dev/teachers/{teacherId}/courses/{courseId}/grade-forecast` |
| 80 | TeacherInsightsController | GET | `/api/v1/dev/teachers/{teacherId}/courses/{courseId}/engagement-heatmap` |
| 81 | TeacherInsightsController | GET | `/api/v1/dev/teachers/{teacherId}/courses/{courseId}/class-insights` |
| 82 | TeacherInsightsController | POST | `/api/v1/dev/teachers/{teacherId}/courses/{courseId}/reminders` |
| 83 | TeacherMonitoringController | GET | `/api/v1/dev/teachers/{teacherId}/courses/{courseId}/students` |
| 84 | TeacherMonitoringController | GET | `/api/v1/dev/teachers/{teacherId}/courses/{courseId}/students/{userId}` |
| 85 | TeacherMonitoringController | GET | `/api/v1/dev/teachers/{teacherId}/courses/{courseId}/assignments` |
| 86 | TeacherMonitoringController | GET | `/api/v1/dev/teachers/{teacherId}/courses/{courseId}/assignments/{assignmentId}/students` |
| 87 | TeacherMonitoringController | GET | `/api/v1/dev/teachers/{teacherId}/courses/{courseId}/quizzes` |
| 88 | TeacherMonitoringController | GET | `/api/v1/dev/teachers/{teacherId}/courses/{courseId}/quizzes/{quizId}/students` |
| 89 | TeacherNoteController | GET | `/api/v1/teachers/{teacherId}/notes` |
| 90 | TeacherNoteController | POST | `/api/v1/teachers/{teacherId}/notes` |
| 91 | TeacherNoteController | PUT | `/api/v1/teachers/{teacherId}/notes/{id}/status` |
| 92 | TeacherPortalController | GET | `/api/v1/dev/teachers/{teacherId}/portal/advisor/classes` |
| 93 | TeacherPortalController | GET | `/api/v1/dev/teachers/{teacherId}/portal/advisor/classes/{classId}` |
| 94 | TeacherPortalController | GET | `/api/v1/dev/teachers/{teacherId}/portal/advisor/classes/{classId}/students/{no}` |
| 95 | TeacherPortalController | GET | `/api/v1/dev/teachers/{teacherId}/portal/advisor/classes/{classId}/export` |
| 96 | TeacherPortalController | GET | `/api/v1/dev/teachers/{teacherId}/portal/sources` |
| 97 | TeacherQuizInsightsController | GET | `/api/v1/dev/teachers/{teacherId}/courses/{courseId}/quiz-insights` |
| 98 | TeacherSupportController | GET | `/api/v1/dev/teachers/{teacherId}/support` |
| 99 | TeachingClassController | GET | `/api/v1/dev/teachers/{teacherId}/classes/summary` |
| 100 | TeachingClassController | GET | `/api/v1/dev/teachers/{teacherId}/classes` |
| 101 | TeachingClassController | GET | `/api/v1/dev/teachers/{teacherId}/classes/comparison` |
| 102 | TeachingClassController | GET | `/api/v1/dev/teachers/{teacherId}/classes/{courseId}` |
| 103 | TeachingClassController | GET | `/api/v1/dev/teachers/{teacherId}/classes/{courseId}/students` |
