# Báo cáo 23/11/2026 — hoàn thiện để sử dụng thực tế và nghiệm thu

Mốc: HEAD `eccbaeb` + thay đổi **chưa commit** của đợt này (không tự commit). Branch `tinh-gon-sau-bao-ve`.
Môi trường: PostgreSQL 18.6 `127.0.0.1:55499` / `lms_mobile_group_real_v3` (cụm thử, quyền runtime `lms_group_app_test`),
backend Spring Boot chạy từ mã nguồn hiện tại (`spring-boot:run`, hồ sơ `real`, `app.attendance.test-data=true`,
`DEMO_MODE=on`), emulator `emulator-5554`. Dữ liệu: bản xuất Moodle 11/2026 (bài nộp mới nhất 12/11/2026).
Bảng chỉ số và nguồn: [`BANG_CHI_SO_23-11.md`](BANG_CHI_SO_23-11.md). Bản cài: [`BAN_CAI_VA_KET_NOI.md`](BAN_CAI_VA_KET_NOI.md).
Kịch bản phản biện: [`KICH_BAN_PHAN_BIEN_23-11.md`](KICH_BAN_PHAN_BIEN_23-11.md).

**Kết luận phạm vi:** đã nghiệm thu trong môi trường cục bộ (mục 6). **Chưa** đủ điều kiện vận hành thực tế: chưa có máy
chủ HTTPS, đăng nhập chính thức, khóa ký phát hành, dữ liệu LMS cập nhật định kỳ.

## 1. Hiện trạng khi nhận việc (đã kiểm, không suy từ tài liệu)

| Mục | Kết quả kiểm |
| --- | --- |
| Git | HEAD `eccbaeb`, cây sạch. Tài liệu 21/11 ghi "CHƯA COMMIT" nhưng nội dung đã nằm trong `eccbaeb` → đã đính chính (HANDOFF, BAO_CAO_DOT_C, BAO_CAO_NANG_CAP_B) |
| PostgreSQL 55499 | **không chạy**: log cho thấy khởi động 13:14 rồi biến mất không có dòng tắt; lần 21/11 kết thúc bằng `0xC000013A` |
| Nguyên nhân | cụm 55499 chạy *bên trong* cửa sổ PowerShell của Start-Demo; `Stop-Demo` chỉ `pg_ctl stop` cụm 55432 rồi **kill** cửa sổ → PostgreSQL chết không sạch. Đóng cửa sổ bằng tay cũng vậy |
| Backend 8081 | chạy từ mã `eccbaeb` (`spring-boot:run`), `/health` treo 30 s+ vì mất CSDL (Hikari mặc định 30 s) |
| Emulator / APK | emulator không chạy; APK nghiệm thu gần nhất `3D19D60B…` |
| Điểm danh | chế độ dữ liệu thử; 0 buổi thử còn lại |

Đã làm: khởi động lại 55499 **tách rời** (console ẩn riêng, sống độc lập với terminal); `Start-Demo` khởi động 55499 như
vậy, `Stop-Demo` dừng 55499 bằng `pg_ctl stop -m fast` trước khi đóng cửa sổ. Hikari `connection-timeout=5000`: đo thật,
dừng CSDL → `/health` = **DOWN/DISCONNECTED sau 5,1 s**; bật lại → UP tự động. Không restore/migrate/seed để "làm app chạy".

## 2. Lỗi dữ liệu và trạng thái đã sửa (mục C) — tái hiện bằng kiểm thử trước khi sửa

| # | Lỗi (đã xác nhận trong mã) | Sửa | Kịch bản chứng minh (test) |
| --- | --- | --- | --- |
| C1 | `reschedule` bắt lỗi nguồn tasks → danh sách rỗng → `cancelAll()` → mất nhắc hạn hợp lệ. Id nhắc theo vị trí (đổi thứ tự = id khác). Bản gọn không tự làm mới nhắc | Ảnh chụp từng nguồn (lần tải tốt gần nhất, theo **chủ tài khoản**); lỗi nguồn → giữ nhắc của nguồn đó và báo "cập nhật một phần"; id ổn định (FNV của loại + id việc; nhắc hằng ngày theo ngày lịch); hủy theo chênh lệch, không `cancelAll`; tài khoản khác → hủy hết của người trước; đăng xuất xóa cả ảnh chụp. Bản gọn làm mới nhắc khi mở app (không hỏi quyền) | `reminder_test.dart`: tasks 500 sau lần tốt → nhắc cũ còn đúng id/giờ, nguồn khác vẫn cập nhật; tải tốt mà hết việc → hủy đúng nhắc; đổi hạn → cùng id; thẻ ôn chỉ đúng trong ngày; đăng xuất/đổi tài khoản; thu hồi quyền → hủy, cấp lại → không trùng; màn cài đặt hiện "đang giữ nhắc theo dữ liệu lúc …" |
| C2 | `PortalView`: lỗi khi tải lại → `FutureBuilder` mất dữ liệu → `ErrorView` thay cây con → mất giả định GPA | Giữ dữ liệu gần nhất + banner "Chưa cập nhật được … Đang hiện dữ liệu tải lúc hh:mm · Thử lại"; `GlobalKey` giữ trạng thái khi banner xuất hiện. Giả định GPA theo khóa học phần (đã có); học phần bị xóa / đổi tín chỉ / điểm ngoài thang → **thông báo rõ**, không bỏ âm thầm | `state_integrity_test.dart` C2: chọn A → refresh 503 → giả định còn → thử lại OK → vẫn đúng môn; đổi tín chỉ → báo; học phần bị xóa → báo đã bỏ giả định |
| C3 | Thêm mục tiêu: lỗi `getStudentCourses()` bị nuốt → thanh tải vô hạn | Trạng thái lỗi + Thử lại, rỗng, đang tải; nội dung đã nhập giữ khi thử lại; vẫn tạo được **mục tiêu chung** (`course_id = null`, backend hỗ trợ). Bỏ `Lỗi: $e` | C3: lỗi → nút Thử lại, không spinner; nhập 80 → thử lại → còn 80 → tạo mục tiêu chung |
| C4 | Đánh dấu kế hoạch: nhiều request song song, response cũ ghi đè lựa chọn mới; lỗi khôi phục về trạng thái trước lần bấm đầu | Mỗi mục **một request tại một thời điểm**, lựa chọn mới nhất được gửi sau khi request đang chạy trả lời; lỗi → về trạng thái **máy chủ đã xác nhận gần nhất** + thông báo nêu tên việc; "Đang lưu…" theo mục; tải lại không che lựa chọn đang lưu | C4 (Completer điều khiển thứ tự): xong→chưa xong liên tiếp → request tuần tự, cuối = chưa xong, UI = máy chủ; request 2 lỗi → về "xong" đã lưu; request 1 lỗi khi có lựa chọn mới chờ → dừng, hiện trạng thái đã lưu |
| C5 | Học tập trung: Back thoát mất phiên; bị Android hủy process mất phiên; thử lưu lại sau khi mất phản hồi → lưu **trùng** | Phiên lưu trên máy (`FocusSessionStore`, theo chủ tài khoản): rời màn/nền/bị hủy → mở lại tiếp tục đúng giờ; hết giờ khi vắng → lưu với giờ kết thúc thật; **Tạm dừng/Tiếp tục**; Back hỏi (Tiếp tục học / Kết thúc và lưu / Rời màn hình); Hủy phiên có xác nhận. Máy chủ: một phiên / (SV, thời điểm bắt đầu) — gửi lại trả bản đã lưu (`alreadySaved`), chỉ mục duy nhất chặn hai bản đến cùng lúc | `state_integrity_test.dart` C5 (5 test) + `PersonalPlanServiceTest` (gửi lại, đua) + IT dưới quyền runtime (`study_sessions_user_started_uq`) |
| C6 | `_fetch()` (lọc/tải thêm) nhận version mới nhưng giữ `_pending` tạo từ version cũ → `_save()` gửi version mới → **ghi đè âm thầm** người khác. "Tải lại, giữ thay đổi" cũng dẫn đến ghi đè | App: lưu bằng **version gốc** của thay đổi + trạng thái gốc từng SV (`expected`); tải lại không đổi gốc của dòng đang sửa, dòng bị sửa ở nơi khác hiện "Nơi khác vừa lưu: …". Máy chủ: `merge=true` → so từng SV (compare-and-set) trong khóa dòng của buổi; có SV bị đổi → **409 MARK_CONFLICT**, không ghi gì; app hiện hộp thoại từng SV (mặc định giữ kết quả nơi khác), lưu tiếp phần không xung đột. Vẫn giữ requestId chống gửi trùng, kiểm quyền GV, lý do khi sửa sau chốt | `attendance_conflict_test.dart` (6): kịch bản bắt buộc A v1 / B v2 / A đổi lọc / A lưu; chọn của tôi; B đổi SV khác (không hỏi); cùng giá trị; mất mạng + gửi lại cùng requestId; "Để sau". `TeachingScopeV3IT.twoDevicesNeverOverwriteEachOtherSilently` trên CSDL thật |

## 3. Chức năng bổ sung và hoàn thiện

**Kế hoạch cá nhân (D3) — trước đây báo "chưa có API", nay làm trọn backend + lưu trữ + giao diện.**
Migration `2026-11-23_personal_plan_and_session_idempotency.sql` (+ rollback; đã áp dụng v3): `origin` auto/manual, `note`,
chỉ mục duy nhất (SV, loại, id việc, ngày) cho mục của SV. API `POST/PUT/DELETE …/study-plan/items[/{id}]`.
Quy tắc: tiêu đề/học phần lấy từ việc LMS (không tin client); việc đã nộp → từ chối; cùng việc cùng ngày → từ chối; ngày khác
→ hỏi "Thêm buổi nữa?"; "Lập kế hoạch tự động" **không xóa** mục của SV và không xếp lại việc SV đã tự xếp; mục giữ liên kết
theo id việc nên **hạn LMS hiện tại** được hiện lại mỗi lần (đổi hạn không làm mất liên kết); "đã học" (tick) tách khỏi "đã
nộp/làm trên LMS". Giao diện: Việc cần làm › **Thêm vào kế hoạch** (ngày, thời lượng, ghi chú; Lưu luôn thấy kể cả khi bàn
phím mở) › *Xem* mở đúng ngày; Kế hoạch tuần › **Thêm việc học**, *Đổi ngày, thời lượng*, *Xóa khỏi kế hoạch*, *Mở trên
LMS*; Lịch › chạm mục kế hoạch mở đúng ngày (trước đây mở học phần hoặc không làm gì với việc riêng).
CSDL chưa có migration: API trả 409 `PLAN_PERSONAL_UNAVAILABLE` và app ẩn nút thêm (không ghi mục mà lần lập kế hoạch sau sẽ xóa).

**So sánh tiến độ giữa các lớp (E) — khôi phục, thiết kế lại cho điện thoại.** `GET …/classes/comparison?term=&subject=`;
màn Lớp tôi dạy › biểu tượng bảng xếp hạng. Chọn học kỳ (mặc định mới nhất) và môn; ba nhóm: *Đủ dữ liệu để so sánh*
(≥ 50% SV có số liệu, xếp hạng), *Ít dữ liệu* (xếp riêng), *Chưa có dữ liệu tiến độ* (lý do: chỉ ghi danh / không có hoạt
động có chấm điểm / chưa SV nào có số liệu — **không hiện 0%**). Mỗi lớp: %, thanh, "n/N SV có số liệu · k hoạt động có
chấm điểm", phân bố; ghi thời điểm dữ liệu "bản xuất đến 12/11/2026"; *Cách tính*. Danh sách dọc, không bảng ngang.
Trên GV nhiều lớp nhất: 109 lớp, chỉ 22 lớp có số liệu tiến độ — chính là lý do phải tách nhóm.

**Khác:** thông báo lỗi kỹ thuật `Lỗi: $e`/`snapshot.error` (2 màn phân tích, mục tiêu) → thông báo thân thiện + Thử lại;
400 của backend có `code` máy đọc được; thông báo snackbar thay thế nhau (trước đây xếp hàng, hiện chậm vài giây).

Lỗi thật phát hiện nhờ test mới: `semanticsValue` không phải số làm crash trợ năng của thanh tiến độ; `ExpansionTile` dùng
chung ô `PageStorage` với vị trí cuộn của danh sách → crash "double is not bool" khi cuộn rồi mở rộng (màn So sánh, và
cùng mẫu ở Điểm danh của tôi) — đã sửa cả hai.

## 4. Dữ liệu và giải trình (H)

- Bảng nguồn từng chỉ số, công thức, phạm vi, thời điểm, khi thiếu, giới hạn, loại kết quả: `BANG_CHI_SO_23-11.md`.
- Cảnh báo "Cần hỗ trợ" là **quy tắc cộng điểm** (bảng điểm đầy đủ trong tài liệu), không phải mô hình AI, chưa kiểm định dự báo.
- **Đối soát 1.018**: truy vấn đã lưu `database/audit/2026-11-23_missing_student_code.sql`. Phân hoạch đầy đủ
  **187 + 784 + 47 = 1.018**, còn lại 0. Số 182 của 21/11 không tái lập được với định nghĩa nào trên dữ liệu hiện tại
  (editingteacher → 183; mọi vai trò dạy → 187); truy vấn cũ không được lưu → đã đính chính tài liệu, không sửa số cho khớp.
  Ba đơn vị: lượt ghi danh 58.971 (3.741 chưa MSSV) · tài khoản 23.181 (1.018) · sinh viên duy nhất: không xác định được cho
  nhóm chưa MSSV. Danh mục xin cô giữ nguyên thứ tự ưu tiên, mục 1 sửa thành "187 là tài khoản giảng dạy".

## 5. Bản cài (I)

Tên **DLU LMS**, biểu tượng thích ứng + màn chờ tự vẽ (repo không có logo DLU hợp lệ), phiên bản 1.1.0+2, ký release đọc
`key.properties` ngoài Git (chưa tạo khóa: việc của owner), **giữ** applicationId để không mất đường cập nhật. Chi tiết và
lộ trình chuyển khóa/ID: `BAN_CAI_VA_KET_NOI.md`.

## 6. Ma trận nghiệm thu (PASS / FAIL / NOT_RUN)

Đợt nghiệm thu: **mã** `eccbaeb` + diff chưa commit 23/11 · **APK** `D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3d-9537CF20.apk`,
SHA-256 `9537CF209A81D5E6CE4D019F38ADEE4534BB24C0CEA8B4B5D002DC6F16DDC270` (debug, `API_BASE_URL=http://127.0.0.1:8081/api/v1`,
1.1.0+2), SHA trên emulator = bản build · **backend** mã hiện tại, `real`, điểm danh thử, `DEMO_MODE=on` · **schema** real_v3 +
migration 2026-11-23 · **dữ liệu** bản xuất 11/2026 (bài nộp mới nhất 12/11/2026) · **ngày chạy** 23/11/2026.

| # | Hạng mục | Kết quả | Bằng chứng |
| --- | --- | --- | --- |
| G1 | `flutter analyze` | PASS (0 issue) | |
| G2 | `flutter test` bản gọn / bản đầy đủ (`APP_MODE=day_du`) | PASS 515/515 · 515/515 (đợt c: 483) | `D:\DLU-LMS\Logs\flutter-test-23-11-a.log`, `…-daydu.log` |
| G3 | `mvn test` + `TeachingScopeV3IT` (SQL thật, quyền runtime) | PASS 431 (0 lỗi, 1 bỏ qua có sẵn) · IT 9/9 | `D:\DLU-LMS\Logs\mvn-23-11-final.log` |
| 1 | Bảo toàn chức năng cũ và lối vào | PASS (tự động: toàn bộ test cũ giữ nguyên, không sửa để hợp thức hóa; lối vào mới chỉ thêm) · NOT_RUN E2E giao diện | test suite; E2E cần mật khẩu thử |
| 2 | Lỗi dữ liệu/trạng thái C1–C6 | PASS (test hồi quy từng kịch bản, mục 2) | `reminder_test`, `state_integrity_test`, `attendance_conflict_test`, IT |
| 3 | Kế hoạch cá nhân trọn vòng | PASS widget + service + IT · NOT_RUN trên emulator | `personal_plan_test`, `PersonalPlanServiceTest`, IT order 7 |
| 4 | Học tập trung khi đổi màn / nền / bị hủy | PASS (widget, đồng hồ giả) · NOT_RUN trên emulator | C5 |
| 5 | Điểm danh hai phiên, mất mạng, gửi lại, sửa sau chốt, hủy | PASS (widget + IT CSDL thật) · NOT_RUN E2E | `attendance_conflict_test`, IT order 5–6 |
| 6 | Phân quyền SV/GV/lớp | PASS (test bảo mật có sẵn + IT: GV khác 403) | `TeachingAttendanceSecurityTest`, IT |
| 7 | Đăng xuất/đổi tài khoản không lộ dữ liệu/nhắc của người trước | PASS (nhắc nhở, phiên học tập trung theo chủ tài khoản) | C1, C5 |
| 8 | Học vụ có / không có dữ liệu | PASS widget (portal_test, C2) · NOT_RUN E2E | |
| 9 | Màn GV, màn phụ, biểu mẫu, chữ 1,3×, bàn phím | PASS widget (360 dp × chữ 1,0/1,3; bàn phím mở ở bảng thêm kế hoạch) · NOT_RUN chụp màn trên emulator khi đã đăng nhập | `class_comparison_test`, `personal_plan_test` |
| 10 | Cài/cập nhật | PASS trên **emulator**: cài đè 1.0.0 → 1.1.0 (versionCode 1→2), không gỡ, không xóa dữ liệu, `firstInstallTime` giữ nguyên, app mở và còn nhớ tên đăng nhập; tên "DLU LMS" + biểu tượng mới trên màn hình chính · **NOT_RUN** thiết bị thật (không có máy kết nối) | `D:\DLU-LMS\RealData\screens\23-11\01-launcher.png`, `02-start.png` |
| 11 | Health kiểm kết nối dữ liệu | PASS: dừng CSDL → DOWN/DISCONNECTED sau 5,1 s; bật lại → UP | mục 1 |
| 12 | E2E hành trình qua giao diện (Run-E2E-V3) | **NOT_RUN**: cần `DLU_TEST_PASSWORD` (không có trong phiên/tệp) | |
| 13 | Hiệu năng | So sánh tiến độ: SQL 0,43 s cho GV 109 lớp (đo bằng `\timing`, không phải thời gian runner) · đo cuộn/tải trên emulator NOT_RUN | |

Dữ liệu điểm danh thử sau các lượt IT: 6 buổi / 852 dòng đã xóa bằng `tools\Remove-AttendanceTestData.ps1 -Apply` (buổi thật: 0 bị chạm).

## 6b. Hướng dẫn tự kiểm tra nhanh

1. `tools\Start-Demo.ps1 -Database real_v3 -AttendanceTestData` (55499 tự chạy tách rời; đóng bằng `tools\Stop-Demo.ps1`).
2. `Invoke-RestMethod http://127.0.0.1:8081/api/v1/health` → `UP / CONNECTED / real`.
3. Cài APK trên (`adb install -r -t …v3d-9537CF20.apk`), so `adb shell sha256sum` với SHA ở trên.
4. Đi theo `KICH_BAN_PHAN_BIEN_23-11.md` (SV: Việc cần làm › Thêm vào kế hoạch; GV: Lớp tôi dạy › So sánh tiến độ; Điểm danh).
5. Sau khi thử: `tools\Remove-AttendanceTestData.ps1 -Apply`.

## 7. Giới hạn, dữ liệu còn thiếu

- Dữ liệu: khóa/ngành/lớp sinh hoạt, MSSV của 1.018 tài khoản, completion/log, điểm danh Moodle theo buổi, Portal thật, thời
  khóa biểu: **chưa được cung cấp** (danh mục xin cô, KIEM_TOAN mục 4).
- Màu/cỡ chữ cố định còn trong các màn phân tích của **bản đầy đủ** (117 chỗ màu trạng thái, 181 chỗ `fontSize`, tập trung ở
  `teacher_analytics_*`, `student_analytics_screen`) — không thay hàng loạt trong đợt này vì rủi ro hồi quy; màn của bản gọn
  dùng màu theo theme.
- Thiết bị thật, chữ lớn trên máy thật, sáng/tối trên máy thật: xem ma trận.
