# Báo cáo 25/11 — chốt nghiệp vụ, trải nghiệm và bằng chứng nghiệm thu

Branch `tinh-gon-sau-bao-ve`, HEAD `eccbaeb` (thay đổi 23/11–25/11 **chưa commit**). Cụm thử PostgreSQL 18.6
`127.0.0.1:55499`, CSDL `lms_mobile_group_real_v3`, vai trò runtime `lms_group_app_test`. Không dữ liệu cá nhân, không mật khẩu/token.

Trạng thái: **đã nghiệm thu cục bộ trên emulator** cho các điều kiện ghi PASS dưới đây; **chưa đủ điều kiện vận hành thực tế**
(chưa thử trên điện thoại thật, chưa có khóa ký phát hành, dữ liệu là bản xuất, xác thực thử phụ thuộc chế độ debug).

## 0. Tiếp nhận

| Hạng mục | Kết quả |
|---|---|
| Git | HEAD eccbaeb, 96 tệp thay đổi chưa commit khi nhận (đợt 23–24/11), giữ nguyên |
| Dòng "Background shell command didn't finish…" | Là lệnh nền của lượt E2E `final2-24-11`. Lượt này đã ghi kết quả đầy đủ (`D:\DLU-LMS\RealData\e2e\final2-24-11\result.json`, 15/15 PASS) trước khi phiên cũ kết thúc; thông báo chỉ do phiên Claude cũ đóng. Không chạy lại, không dừng gì. |
| Dịch vụ khi nhận | PG 55499, backend 8081, emulator đều **không chạy**: máy đã khởi động lại 13:56 24/11 (và lần nữa 17:50; PG dừng không sạch lúc 15:41, tự phục hồi WAL khi bật). Bật lại tách rời, không restore/migrate để "chữa". |

## 1. Mục B — "Học kỳ hiện tại" có bài quá hạn hàng trăm ngày

### Đối soát (courseId + loại hoạt động + sourceId; CSV gốc → nhập → view → API → giao diện)

| Bài (assign id / cmid) | Lớp hiện tại (mở lớp) | Hạn trong CSV `dlu_assign.csv` | Hạn trong `lms.assign` | Lớp gốc cùng bài |
|---|---|---|---|---|
| 29565 / 162276 "Nộp đường dẫn huy hiệu …" | 13895 (08/10/2026, danh mục HK1 2026-2027) | 27/05/2024 | 27/05/2024 | 12170 (24/07/2025, HK1 2025-2026), bài 23223 cùng tên, cùng hạn |
| 28889 / 159349 "Tìm hiểu và so sánh FTP …" | 13709 (07/09/2026, HK1 2026-2027) | 18/08/2025 | 18/08/2025 | 12215 (02/08/2025, HK1 2025-2026), bài 23748 cùng tên, cùng hạn |

Kết luận nguyên nhân: **không phải lỗi nhập, ánh xạ hay phạm vi truy vấn**. Lớp học kỳ hiện tại được sao chép nội dung từ lớp năm
trước trên LMS và giữ nguyên hạn cũ (CSV gốc giống hệt). Toàn bộ: 133 bài trong 18 lớp hiện tại có hạn trước ngày mở lớp
(121 bài sớm hơn trên 30 ngày); trong danh sách việc có 374 lượt chưa xong của 316 sinh viên ở 9 lớp; 1 bài kiểm tra tương tự.
Quy tắc phạm vi (`database/real/40_views.sql`, `derived.real_courses_in_progress`) là **quy tắc theo ngày**: lớp mở từ 15/07/2026 và chưa
kết thúc. So với danh mục học kỳ của LMS: 36 lớp HK1 2026-2027 + 1 lớp danh mục HK1 2025-2026 + 1 lớp HK2 2026-2027; 1 lớp HK1 2026-2027
đã kết thúc nên ngoài phạm vi. Vì vậy nhãn "Học kỳ hiện tại" là suy diễn.

### Thay đổi

- View `derived.unified_tasks`: việc chưa xong có hạn **trước ngày mở lớp** nhận trạng thái mới `due_unclear` thay vì `overdue`
  (không xóa bài, không sửa hạn, vẫn hiện); thêm cột `course_start`. Migration `database/migrations/2026-11-24_due_before_course_start.sql`
  (+ `_rollback.sql`), đã áp dụng trên real_v3/55499; `40_views.sql` cập nhật cho lần dựng lại.
- Ứng dụng: nhóm riêng "Hạn trên LMS trước ngày mở lớp", nhãn "Hạn trước ngày mở lớp" thay cho "Quá hạn 910 ngày", câu ngắn
  "Lớp mở ngày 08/10/2026; hạn này có thể chưa được cập nhật. Hỏi giảng viên hạn nộp thực tế." Vẫn thuộc bộ lọc "Chưa làm", không thuộc
  "Quá hạn"/"Sắp hạn", không vào Ưu tiên hôm nay, không đặt nhắc, phiếu kế hoạch không cảnh báo "đã quá hạn".
- Giảng viên: phân phối bài của lớp đếm riêng `dueUnclear` (vẫn trong tổng), dòng "Hạn trên LMS trước ngày mở lớp: n lượt (không tính
  quá hạn; nên cập nhật hạn trên LMS)"; "Nhắc quá hạn" không gồm các bài này.
- Nhãn phạm vi: "Việc cần làm · Lớp đang học", "Ưu tiên hôm nay · Lớp đang học"; dòng đếm "42 việc · lớp mở từ 15/07/2026, chưa kết thúc";
  phần giải thích mức rủi ro và Cần hỗ trợ nói "lớp đang học (mở từ 15/07/2026…)".

### Ảnh hưởng đo được (tổng hợp, `D:\DLU-LMS\Logs\due-unclear-before-24-11.txt` / `-after-`)

| Chỉ số | Trước | Sau |
|---|---|---|
| Việc `overdue` | 4.433 (959 SV) | 4.059 (852 SV) |
| Việc `due_unclear` | — | 374 (316 SV) |
| Cặp SV–lớp có việc quá hạn | 1.438 | 1.263 |
| Cặp SV–lớp mức Đỏ / Vàng / Xanh | 1.330 / 108 / 726 | 1.159 / 104 / 901 |

| Cần hỗ trợ (API) ngaptt / thanglq / quytd / dungnvh | 0 / 259 (Đỏ 258) / 0 / 46 (Đỏ 44) | 0 / 256 (Đỏ 255) / 0 / 25 (Đỏ 25) |

Với dungnvh, 21 sinh viên rời danh sách Cần hỗ trợ. Giữa hai lần đo (14:47 và 21:24 ngày 24/11) thay đổi về dữ liệu/mã chỉ có phân loại `due_unclear`; mức của các em trước đó dựa vào bài "quá hạn" có hạn trước ngày mở lớp.

Test: `frontend/test/due_unclear_test.dart` (6), `backend/.../TaskDistributionTest.java` (1); `thuat_ngu_test`, `risk_action_flow_test` cập nhật nhãn.

## 2. Mục C — độ chặt của E2E (thay đổi runner)

| Điểm yếu cũ | Sửa | Tệp |
|---|---|---|
| `Get-UiNodes`: dump lỗi/treo vẫn có thể đọc lại `/sdcard/ui.xml` cũ | Xóa tệp cũ trước khi dump; chỉ đọc khi tiến trình dump thoát 0 và báo "dumped to"; đếm `ok/failed/timeout` ghi vào `result.json` (`uiDump`) để tách lỗi môi trường khỏi lỗi app | `tools/e2e/AdbUi.ps1` |
| A1–A4 chỉ so số lớp | Lấy đủ các trang `/classes` (limit 100, đến hết `total`), so **tập** courseId với nguồn phân công (CSV), báo thiếu/thừa/trùng | `Scenarios-25-11.ps1` `Run-AllTeachersStrict` |
| G5 chỉ kiểm API | Mở lại app → Lớp tôi dạy → đúng lớp → Điểm danh → dòng của đúng buổi ("Đã chốt · đã ghi m/N") → màn buổi: dòng số đếm = API | `Run-G5Strict` |
| G8 chỉ kiểm học kỳ mặc định | Đổi học kỳ (mặc định → Tất cả → học kỳ khác), đổi môn; tập lớp = lớp của GV trong phạm vi; n/N; nhóm thiếu dữ liệu có lý do + sĩ số, không có %; thứ hạng chỉ khi chọn môn | `Run-G8Strict` |
| Không kiểm tài khoản nhiều lớp | G9: API mọi GV: tập lớp của màn so sánh "Tất cả học kỳ" = tập lớp; UI với GV nhiều lớp nhất | `Run-G9ManyClasses` |
| S3 dùng regex "có dạng ngày bất kỳ", tìm chữ "Đã học" | Xác định đúng việc của thẻ qua API; chọn đúng "Ngày mai d/m"; API: đúng ngày, 45 phút, ghi chú riêng của lượt, đúng sourceId; **bấm đúp** nút lưu → đúng 1 mục; thêm lại cùng ngày → hỏi, "Không thêm" → vẫn 1; Lịch (tuần) → mục nằm dưới đúng ngày → Kế hoạch tuần mở **đúng ngày**; đổi ngày → **cùng id**, giữ phút/ghi chú; đánh dấu → API đúng id `done`, không mục khác đổi; mở lại app → lịch → mục vẫn đã đánh dấu; xóa qua giao diện | `Run-S3Strict` |
| Học vụ chỉ mở đúng tiêu đề | S4: mỗi mục gọi API của chính chủ: có nguồn → giá trị trên màn (GPA hệ 4/10, tín chỉ; điểm/xếp loại rèn luyện gần nhất) = API; không nguồn (404) → "Chưa có dữ liệu Portal cho MSSV này"; đọc học vụ người khác → 403 | `Run-S4HocVu` |

## 3. Mục D — lỗi có kiểm soát trên giao diện thật

Cơ chế: `tools/e2e/FaultProxy.ps1` (proxy cục bộ 127.0.0.1:8091, emulator → `adb reverse tcp:8081 tcp:8091`). Quy tắc lỗi đọc từ
`D:\DLU-LMS\Temp\fault-rules.json` ở từng yêu cầu; yêu cầu bị chặn **không tới máy chủ**. APK và backend không có mã gây lỗi hay bỏ
xác thực; nhật ký proxy chỉ có giờ/phương thức/đường dẫn/mã. Runner: `tools/e2e/Run-Faults.ps1` (D1–D5).

## 4. Mục F — chuẩn bị đo hiệu năng

- Emulator x86_64 hỗ trợ bản profile (AOT android-x64). Trước đây bản profile không gọi được backend local vì HTTP local chỉ mở khi
  `kDebugMode`. Sửa: cho phép thêm `kProfileMode` khi build có `LOCAL_DEVELOPMENT=true` (`api_constants.dart`, `api_service.dart`) và
  cấu hình mạng local riêng cho `src/profile` (giống `src/debug`). **Release không đổi** (`kDebugMode`/`kProfileMode` đều false; `src/main`
  không có cấu hình cleartext).
- Số khung hình lấy từ engine Flutter (`FrameTiming`: build UI và raster mỗi khung) qua `lib/core/frame_stats.dart` — chỉ chạy ở bản
  profile, in một dòng tóm tắt `DLU_FRAMES` mỗi ~3 s hoạt động ra logcat; `tools/e2e/Measure-Frames.ps1` thao tác bằng ADB và đọc các dòng đó.
  Khởi động nguội: `am start -W` (TotalTime).
- Trường hợp ANR 23/11 khi chạy flutter test song song emulator: **chưa kết luận nguyên nhân** (không tái hiện, không có traces đầy đủ).

## 5. Kết quả chạy trên emulator (theo lượt)

| Lượt | APK | Kết quả | Ghi chú |
|---|---|---|---|
| `v3i-25-11-a` (24/11 21:2x–21:4x) | v3i `071FB83E` (1.1.5+7) | 15/17 PASS; S3, S4 FAIL **do runner** | S3: API kế hoạch ghi loại `assign`, danh sách việc ghi `assignment` (mục tạo đúng: ngày mai, 45 phút, đúng bài, đúng ghi chú). S4: ba số GPA nằm chung một nút trợ năng; màn hiện đúng 2,30 / 6,47 / 135 = API. Đã sửa cả hai. UI dump: 367 thành công, 3 thất bại, 0 quá hạn (đã thử lại; không đọc dữ liệu cũ). |

Lỗi ứng dụng tìm được bằng lượt này (ảnh `S4-hoc-vu-noi-dung-fail.png`): thông báo "Đã thêm vào kế hoạch … · Xem" của S3 vẫn còn trên màn
Bảng điểm sau 3 phút, qua cả đăng xuất/đăng nhập lại. Nguyên nhân: Flutter 3.44 mặc định giữ thông báo có nút hành động (`persist`), và
`ScaffoldMessenger` nằm trên mọi màn. Sửa: hai thông báo có nút (`student_task_center_screen`, `reminder_settings_screen`) tự tắt sau 6 s;
`signOut` xóa mọi thông báo. Test `signout_snackbar_test.dart`.

Quan sát giao diện từ ảnh của lượt này và đã sửa: màn So sánh — hai ô Học kỳ/Môn đặt cạnh nhau bị cắt chữ ("HK3 2025-2026 …", "Chưa có mã mô…")
che mất số lớp → xếp dọc; Việc cần làm — 5 chip lọc xuống 2 dòng ở 411 dp → bỏ dấu tích, đệm nhỏ (vẫn cho xuống dòng khi chữ lớn).
Tổng quan: danh sách ưu tiên không lấy việc "hạn trước ngày mở lớp"; nếu chỉ còn loại việc này, thẻ nói "… việc chưa có hạn rõ ràng …"
thay vì "Không còn việc đang chờ".
| `v3j-25-11-a` (24/11 22:1x–22:3x) | v3j `232255FF` (1.1.6+8) | G1–G8, S1, S2, A1–A3 PASS; S3, G9, S4 FAIL **do runner**; A4 không chạy xong (Claude Code dừng tiến trình vì máy thiếu RAM) | S3: cùng ngày app chặn ngay trong phiếu ("Việc này đã có trong kế hoạch ngày này."), hộp thoại "thêm buổi nữa" chỉ khi khác ngày — runner kỳ vọng sai. G9: số hạng nằm chung nút với tên lớp. S4: màn thiếu nguồn hiển thị đúng nhưng ít màu nên bị bước "ảnh trắng" của runner từ chối. Đã sửa cả ba. |

Lỗi nghiệp vụ tìm được bằng lượt v3j (ảnh `G9-so-sanh-nhieu-lop-fail.png`): chọn môn "Chưa có mã môn (102)" thì app **xếp hạng 22 lớp của nhiều môn khác nhau**
(Đồ án tốt nghiệp, Bảo trì máy tính, Triển khai hệ thống…). Sửa: nhóm "Chưa có mã môn" không xếp hạng, ghi "lớp chưa có mã môn, không xếp hạng";
test mới trong `class_comparison_test.dart`. Kèm theo: kiểm tra cũ "không có thứ hạng" (`'^1\.$'`) của runner luôn đúng một cách rỗng vì số hạng
không phải nút riêng — đã thay bằng mẫu khớp đầu nhãn dòng.

Gate sau các sửa (trước lỗi "Chưa có mã môn"): `flutter analyze` sạch; `flutter test` 524/524 bản gọn và 524/524 bản đầy đủ
(`flutter-test-25-11-gon.log`, `-daydu.log`); `mvn test` 432 (0 lỗi, 1 bỏ qua) + `TeachingScopeV3IT` 9/9 (`mvn-25-11.log`).

Các lượt tiếp theo:

| Lượt | APK | Kết quả | Ghi chú |
|---|---|---|---|
| `v3k-25-11-a` | v3k `5F9A49F3` | dừng sau S2: màn emulator đen (cây giao diện vẫn có nội dung) khi chạy emulator với `-memory 3072` — lỗi môi trường; bỏ lượt, chạy lại với RAM mặc định | |
| `v3k-25-11-b` + `-s3b` | v3k `5F9A49F3` | 16/17 + S3 1/1 | S3 lỗi runner (tiêu đề ngày chung nút với "Đã học x/y"; tắt hẳn app thì phải đăng nhập lại — đúng thiết kế) |
| **`v3n-25-11-final` (25/11 00:53–01:15)** | **v3n `2BCFB6B3` (1.2.0+12, APK cuối)** | **17/17 PASS** | UI dump 422 thành công / 4 thất bại (đã thử lại) / 0 quá hạn |
| **`faults-v3n-final` + `-d1`** | **v3n `2BCFB6B3`** | **D1–D5 PASS** | D1 chạy lại riêng vì bước dọn của runner hỏng đường dẫn `psql`; mục tiêu thử của lượt hỏng đã xóa đúng id |

Lỗi giao diện tìm được bằng mục D (ảnh `faults-25-11-c\D1-muc-tieu-fail.png`): máy chủ lỗi khi tạo mục tiêu thì thông báo nằm sau hộp thoại và
bàn phím — bấm "Tạo mới" không thấy phản hồi. Sửa: lỗi hiện ngay trong hộp thoại, giá trị giữ nguyên; test trong `state_integrity_test.dart`.
Kiểm lại trên APK cuối: `faults-v3n-final-d1\D1-tao-loi.png`.

Phát hiện khi chạy mục D nhưng **không phải lỗi app**: 10 dòng "nhắc" sau đăng xuất là phần *lịch sử nhắc đã hủy* của `dumpsys alarm`
(`Reason=alarm_cancelled`); runner nay chỉ đếm phần "pending alarms". Nhắc đang chờ khi đổi tài khoản: A 0 → đăng xuất 0 → B 3 → đăng xuất B 0.

## 6. Tóm tắt diff để quyết định commit (chưa commit)

Trên HEAD `eccbaeb`: khoảng 90 tệp sửa và 45 tệp/thư mục mới (đếm lúc 24/11 22:5x: 82 sửa, +3.389/−758 dòng; 43 mới), gồm cả đợt 23/11, 24/11 và 25/11.
Đã quét thay đổi: không có mật khẩu/token/khóa; `.local/` (mật khẩu thử) bị Git bỏ qua.

| Nhóm | Nội dung chính |
|---|---|
| CSDL | 2 migration + rollback (`2026-11-23_personal_plan_and_session_idempotency`, `2026-11-24_due_before_course_start`, cả hai đã áp dụng trên 55499); `database/real/40_views.sql`; `database/audit/` (truy vấn đối soát, chỉ số đếm) |
| Backend | kế hoạch cá nhân (POST/PUT/DELETE), phiên học không trùng, điểm danh chống ghi đè từng SV (MARK_CONFLICT), so sánh tiến độ các lớp, `dueUnclear` trong phân phối bài, mã lỗi trong 400, Hikari timeout; test mới `PersonalPlanServiceTest`, `ClassComparisonTest`, `TaskDistributionTest`, IT 9 |
| Frontend | C1–C6 (nhắc việc, GPA, mục tiêu, kế hoạch, học tập trung, điểm danh), kế hoạch cá nhân, màn So sánh, `due_unclear`, nhãn "Lớp đang học", thông báo có nút tự tắt + xóa khi đăng xuất, "Chưa có mã môn" không xếp hạng, chip lọc gọn, ngôn từ tự nhiên, lỗi tạo mục tiêu hiện trong hộp thoại, ô số liệu/lưới theo cỡ chữ, thanh điều hướng bản đầy đủ luôn có nhãn, tiêu đề Việc cần làm ngắn; profile được HTTP local + `frame_stats` (chỉ profile); tên/biểu tượng/màn chờ Android, ký release qua `key.properties` ngoài Git; phiên bản 1.2.0+12 |
| Công cụ | runner E2E (AdbUi chống đọc dump cũ, Session, Scenarios-24-11/25-11), FaultProxy + Run-Faults, Measure-Frames, Api-Snapshot, `check_assign_csv.py`, Start/Stop-Demo, Build-RealV3 |
| Tài liệu | BAO_CAO_23-11/24-11/25-11, BANG_CHI_SO_23-11, BAN_CAI_VA_KET_NOI, KICH_BAN_PHAN_BIEN_23-11, đính chính KIEM_TOAN 21/11, HANDOFF, RESUME_STATE |

Đề xuất tách commit theo nhóm trên (CSDL+backend, frontend, công cụ, tài liệu) để dễ xem lại; quyết định thuộc chủ dự án.

## 7. Ma trận điều kiện (APK cuối v3n `2BCFB6B3`, emulator-5554, backend mã hiện tại, real_v3/55499)

| Điều kiện | Kết quả | Bằng chứng |
|---|---|---|
| B: bài hạn trước ngày mở lớp không tính quá hạn/ưu tiên/nhắc/rủi ro | PASS (DB + test + app thật) | mục 1; S1 `v3n-25-11-final` |
| GV: tập lớp đủ trang = nguồn phân công (ngaptt, thanglq, quytd, dungnvh) | PASS | A1–A4 |
| G5: mở lại app → đúng buổi → số trên màn = API | PASS | `G5-mo-lai-buoi.png` |
| G8/G9: đổi học kỳ, môn; tập lớp; n/N; nhóm thiếu dữ liệu không %; "Chưa có mã môn" không xếp hạng; GV nhiều lớp (109) | PASS | G8, G9 |
| Xếp hạng cùng một môn có mã, trên giao diện | **NOT_RUN trên UI** (dữ liệu không có môn có mã nào đủ 2 lớp có số liệu); PASS bằng test widget | ghi chú G9; `class_comparison_test` |
| S3: đúng việc/ngày/id/phút/ghi chú; bấm đúp → 1 mục; chống trùng cùng ngày và khác ngày; lịch → đúng ngày; đổi ngày giữ id; đánh dấu đúng id; mở lại app | PASS | S3 |
| S4 Học vụ: có nguồn = API (GPA hệ 4/10, tín chỉ, rèn luyện); thiếu nguồn báo rõ; đọc của người khác → 403 | PASS | S4 |
| D1 mục tiêu: học phần lỗi → giữ nội dung → Thử lại khôi phục → tạo lỗi không báo thành công → tạo thật một lần | PASS | D1 |
| D2 GPA: tải lại lỗi giữ dữ liệu + lựa chọn, có banner; Thử lại khôi phục | PASS | D2 |
| D3 nhắc khi một nguồn lỗi: báo đúng nguồn | PASS; giữ nhắc cũ: **chưa chứng minh được** (tài khoản thử không có nhắc đang chờ: 0 → 0) | D3 |
| D4 đánh dấu khi máy chủ lỗi: không giữ dấu, API không đổi | PASS | D4 |
| D5 đổi tài khoản: nhắc của tài khoản trước không còn | PASS (A 0 → 0 → B 3 → 0) | D5 |
| Học tập trung (C5), nhắc sau khởi động lại máy, bảo toàn dữ liệu khi nâng cấp | **Bằng chứng trên APK cũ** (24/11). Diff đợt này không đổi `focus_*`, `reminder_service`, khóa SharedPreferences → không chạy lại. Cài đè v3i→v3n giữ dữ liệu (đăng nhập nhớ tên, cài đặt "Sáng") | BAO_CAO_24-11 mục 7 |
| E: ảnh 360/390/430 dp, chữ 1,0/1,3; bản gọn 48 ảnh; bản đầy đủ (360 dp 1,3 và 430 dp 1,0) | PASS cho các màn có ảnh; **tối: NOT_RUN** (tài khoản thử chọn "Sáng" trong app nên chế độ tối của hệ thống không áp dụng); Kế hoạch tuần bản đầy đủ: script chưa mở được (đường vào khác) | `D:\DLU-LMS\RealData\screens\25-11-ui-gon\`, `…\25-11-ui-daydu\` |
| F: đo khung hình bản profile | Đã đo (mục 8); kết luận độ mượt trên điện thoại: **NOT_RUN** (cần máy thật) | `D:\DLU-LMS\RealData\perf\25-11\frames.json` |
| Điện thoại thật | **NOT_RUN** (không có thiết bị kết nối) | — |

Cải thiện giao diện (ảnh trước trong các lượt v3i/v3j/v3k, ảnh sau trong `25-11-ui-*`): So sánh (ô chọn bị cắt → xếp dọc); Việc cần làm (tiêu đề bị
cắt "Việc cần làm · Lớp …" → tiêu đề ngắn, phạm vi nằm ở dòng đếm; chip lọc gọn hơn nhưng ở 390 dp vẫn 2 dòng — chưa đạt một dòng, không thu nhỏ chữ);
Phân tích học tập bản đầy đủ (nhãn "Chuỗi ngà…" → đủ chữ; giá trị bị cắt → lưới cao theo cỡ chữ); thanh điều hướng bản đầy đủ (chỉ biểu tượng → luôn có nhãn).

## 8. Hiệu năng (bản profile v3l `90321ECC`, emulator x86_64, RAM mặc định; máy chủ còn ~2,3 GB trống, loadavg emulator 1,5)

Cách đo: `FrameTiming` của engine Flutter (build = luồng giao diện, raster = vẽ), tóm tắt mỗi ~3 s hoạt động (`lib/core/frame_stats.dart`, chỉ bản profile);
thao tác bằng ADB (`tools/e2e/Measure-Frames.ps1`). Khởi động nguội (`am start -W`, TotalTime): 1.811 / 2.015 / 3.369 ms.

| Bước | Khung | > 16 ms | > 33 ms | build p90 lớn nhất (ms) | raster p90 lớn nhất (ms) |
|---|---|---|---|---|---|
| GV đăng nhập → Lớp tôi dạy (thanglq, 109 lớp) | 160 | 33% | 12 | 13,6 | 69 |
| Cuộn Lớp tôi dạy | 107 | 65% | 12 | 8,4 | 38,7 |
| Mở / cuộn So sánh | 59 / 128 | 71% / 71% | 8 / 16 | 10 / 8,8 | 34,8 / 35,3 |
| Mở lớp 183 SV / cuộn | 100 / 147 | 38% / 40% | 12 / 2 | **38** / 9,8 | 94,4 / 71 |
| SV đăng nhập → Tổng quan | 221 | 20% | 6 | 11,2 | 62,9 |
| Cuộn Việc cần làm | 158 | 35% | 1 | 5,1 | 19,8 |

Đọc kết quả: luồng giao diện (build) đa số dưới 14 ms; ngoại lệ là lúc mở lớp 183 SV (p90 38 ms). Phần chậm là raster — emulator vẽ bằng GPU
mô phỏng trên máy đang tải, nên chưa đủ để kết luận độ giật trên điện thoại. Không dùng thời gian SQL hay thời gian dump UI thay số khung hình.
Bản profile ký bằng khóa debug như bản debug nên cài đè giữ dữ liệu; điều kiện an toàn của release không đổi.

## 9. Bản cài

| Bản | Tệp | SHA-256 | Dùng cho |
|---|---|---|---|
| **APK cuối, bản gọn, 1.2.0+12** (debug, `LOCAL_DEVELOPMENT`, API 127.0.0.1:8081) | `D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3n-2BCFB6B3.apk` | `2BCFB6B31DCEA048924F85AA38A4AD9BE5A503E20836885301E7539F45A75A1F` | phản biện cục bộ; đang cài trên emulator (SHA trên máy = bản build) |
| Bản đầy đủ 1.2.0+12 (`APP_MODE=day_du`) | `…\dlu-lms-group-v3n-daydu-F5955D48.apk` | `F5955D481389713A953F84DFBFD1A7C031304F55B9C74973AB00D70610A5DCDA` | ảnh mục E |
| Profile 1.1.8+10 | `…\dlu-lms-group-v3l-profile-90321ECC.apk` | `90321ECC36F6C06C0D6A2AC0222A93C4BCFE16FC8D35D3844D0CBEE0FFB7D25D` | đo khung hình |

Backend: mã hiện tại (chưa commit), cổng 8081, `DEMO_MODE=on`, `-AttendanceTestData`. Schema: real_v3/55499 với 2 migration 23/11 và 24/11 đã áp dụng.
Gate cuối: `flutter analyze` sạch; `flutter test` 530/530 bản gọn và 530/530 bản đầy đủ (`flutter-test-25-11-*-final3.log`);
`mvn test` 432 (0 lỗi, 1 bỏ qua) + `TeachingScopeV3IT` 9/9 (`mvn-25-11.log`; backend không đổi sau lần chạy này).

Bản cục bộ phục vụ phản biện khác bản dùng thử thực tế. Bản dùng thử thực tế cần: build **release** với `API_BASE_URL` HTTPS thật và khóa ký riêng
(`key.properties` ngoài Git — chủ dự án tạo và giữ); giữ `applicationId` `com.example.lms_mobile_app` nếu muốn cập nhật đè lên máy đã cài (đổi id = ứng dụng mới).

## 10. Dữ liệu để nhóm đúng khóa/ngành

Nguồn hiện có không đủ (xem `docs/KIEM_TOAN_DU_LIEU_21-11.md` §3, `database/audit/2026-11-23_missing_student_code.sql`): `dlu_user` không có
`idnumber`; 1.018 tài khoản trong danh sách lớp chưa có MSSV — đây là số **tài khoản**, không phải số sinh viên (một người có thể có nhiều tài khoản;
không suy danh tính từ tên đăng nhập hay tên môn). Tối thiểu cần từ trường: (1) bảng ID tài khoản LMS → MSSV; (2) bảng MSSV → khóa, ngành, lớp sinh hoạt.

## 11. Còn cần chủ dự án

1. Thử trên điện thoại thật: cài `v3n-2BCFB6B3` bằng `adb install -r`, `adb reverse tcp:8081 tcp:8081`, chạy `tools\Run-E2E-V3.ps1 -AllTeachers -Serial <máy>`.
2. Tạo khóa ký phát hành và địa chỉ API HTTPS cho bản dùng thử.
3. Hai bảng ánh xạ ở mục 10.
4. Quyết định commit (mục 6); chưa commit/push/deploy.

Dữ liệu thử của đợt đã dọn: buổi điểm danh thử 11 → 0 (buổi thật không bị chạm), mục kế hoạch "E2E …" 0, mục tiêu thử 0.
Sự cố môi trường trong đợt: máy khởi động lại 24/11 13:56 và 17:50 (PG dừng không sạch 15:41); Claude Code dừng hai lượt chạy nền vì thiếu RAM
(test lúc 21:50, E2E v3j ở A4); emulator với `-memory 3072` ngừng vẽ. Đã đóng 20 tiến trình nền Dell/Logitech theo cho phép của chủ dự án.
