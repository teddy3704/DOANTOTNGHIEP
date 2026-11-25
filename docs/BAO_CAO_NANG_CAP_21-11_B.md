# Nâng cấp 21/11 (đợt b): sửa lỗi hành trình, tinh gọn giao diện, kiểm thử trên app thật

Tài liệu hiện hành, nối tiếp [`BAO_CAO_SAU_GOP_Y_20-11.md`](BAO_CAO_SAU_GOP_Y_20-11.md). Không có tên đăng nhập, MSSV hay dữ liệu
cá nhân; giảng viên gọi GV-1..GV-4, sinh viên SV-1. Ảnh nghiệm thu (có MSSV thật) ở `D:\DLU-LMS\RealData\screens\v3\` (ngoài Git,
chưa che: không đưa vào báo cáo công khai). **Đã commit trong eccbaeb** (đính chính 23/11; lúc viết là "chưa commit").

## 1. Lỗi thật đã tìm thấy → nguyên nhân → sửa → kiểm chứng

Mức: **A** chặn dùng / sai dữ liệu · **B** chức năng chưa hoàn chỉnh · **C** khó thao tác · **D** câu chữ, bố cục.

| # | Mức | Triệu chứng | Nguyên nhân / bằng chứng | Sửa | Kiểm chứng |
| --- | --- | --- | --- | --- | --- |
| 1 | A | Việc chưa có hạn biến mất khỏi Việc cần làm | Màn cũ chỉ dựng nhóm Quá hạn/Hôm nay/48 giờ/Tuần/Sắp tới/Đã xong; SV-1 thật có **25/42 việc không có hạn** | Mỗi việc đúng một nhóm, thêm "Chưa có hạn" và "Chưa rõ trạng thái" (việc chưa rõ trạng thái quá hạn từng bị xếp "Sắp tới") | `student_journey_regression_test` (5 việc → đủ 5); app: 42 việc hiển thị |
| 2 | A | GPA dự kiến gán điểm đã chọn sang môn khác sau tải lại/đổi thứ tự; xóa môn có thể lỗi | `late final` bộ tính + lựa chọn theo **vị trí** trong danh sách | Khóa ổn định theo mã môn (+ cải thiện, + số lần trùng); dựng lại bộ tính khi dữ liệu đổi; môn chưa chạm theo dự báo mới | regression: đổi thứ tự / xóa / tải lại |
| 3 | A | Tải lại GPA làm mất lựa chọn; tab GPA không kéo để tải lại được | `PortalView` thay nội dung bằng vòng xoay khi tải lại (huỷ state); tab không có `RefreshIndicator` | Giữ dữ liệu cũ khi đang tải lại; kéo để tải lại cả Học kỳ và GPA dự kiến | test + app |
| 4 | A | Thẻ GPA ở Tổng quan: "Kéo xuống để thử lại" nhưng không tải lại | `late final Future` trong thẻ | Tổng quan giữ Future, kéo xuống và nút **Thử lại** gửi yêu cầu mới; tách 3 trường hợp: đang tải / lỗi / chưa có dữ liệu | regression đếm số yêu cầu |
| 5 | A | Báo "Bạn đã hoàn thành tất cả việc cần làm" khi chưa có việc nào | Chỉ xét danh sách việc chờ rỗng | Tách: chưa có việc / không còn việc chờ / chỉ còn việc chưa có hạn | regression |
| 6 | A | 1.027 SV trong danh sách lớp không có MSSV; 9 người trong số đó có MSSV ngay trong tên đăng nhập | `derived.class_roster`: lớp đầy đủ chỉ lấy `idnumber`, lớp chỉ ghi danh chỉ lấy tên đăng nhập đúng 7 số. `dlu_user.csv` không có cột MSSV (id, auth, deleted, username, email) | Migration `2026-11-21_roster_student_code.sql` (+ rollback): một quy tắc cho cả hai nhánh: idnumber → tên đăng nhập 7 số → `<7 số>@dlu.edu.vn`. 22.154 → **22.163/23.181**. 1.018 còn lại có tên đăng nhập không phải mã số: **không đoán** | `TeachingScopeV3IT.rosterStudentCodeFollowsTheVerifiedRuleOnly` |
| 7 | B | Mọi SV thiếu MSSV hiện cùng nhãn "Thiếu MSSV": khi điểm danh không phân biệt được | Nhãn cố định | "Không có MSSV · ID LMS n" (định danh thật, không tạo mã) | model + app |
| 8 | B | Lọc "Khóa tuyển/Ngành" chỉ ra một nhóm "Chưa xác định" | Đo trên DB: 2.907 hồ sơ, khóa/ngành/lớp = **0** | Ẩn bộ nhóm khi nguồn không có giá trị (không suy từ MSSV) | app (ảnh `explore-b2-gv/03`) |
| 9 | A | Chuyên cần trong chi tiết học phần: LMS lỗi thì mất cả phần điểm danh ứng dụng | Phần ứng dụng nằm trong luồng tải của LMS (đã tách trong bản dở trước) | Hai khối tải, báo lỗi, **Thử lại riêng** | regression: LMS 500 → khối app vẫn hiện; thử lại LMS không gọi lại app |
| 10 | B | SV không xem được điểm danh của lớp không có trong danh sách Học phần (lớp chỉ có ghi danh) | Học phần lấy 173 lớp đầy đủ; điểm danh trả mọi lớp | Màn **Điểm danh** (Học phần › nút trên thanh tiêu đề, và Cá nhân): mọi lớp có dữ liệu, mỗi lớp hai nguồn | app S1 |
| 11 | B | `MyCourseAttendanceView` gọi API mỗi lần dựng, không có thử lại | `FutureBuilder(future: api…)` trong `build` | Tải một lần, có Thử lại | test cũ + mới |
| 12 | B | Tổng quan lỗi "Tiếp tục học" làm mất cả việc sắp tới | `Future.wait` không bắt lỗi nguồn phụ | Nguồn phụ lỗi → danh sách rỗng | code |
| 13 | A | 5 chỗ `setState(() => _future = …)` (trả Future trong setState → assert, không tải lại) | Mẫu DO_NOT_REPEAT; 1 chỗ có sẵn ở Phân tích GV, 4 chỗ mới | Viết khối `{}` | regression "Thử lại" GPA |
| 14 | B | Học vụ (CTĐT, quyết định) không có lối vào ở bản gọn | Chỉ có Bảng điểm (icon) | Tab **Học vụ**: Bảng điểm · Chương trình đào tạo · Rèn luyện · Quyết định học vụ + Học kỳ + GPA dự kiến | E2E S1 mở từng mục và quay lại |
| 15 | C | Chức năng phụ dồn trong "Tiện ích khác" | Một danh sách 6 mục | Cá nhân theo nhóm: Kế hoạch và nhắc nhở · Ôn tập và tập trung · Tiến bộ của bạn · Học vụ · Cài đặt; mỗi mục có mô tả ngắn | test + ảnh `explore-b1/08` |
| 16 | C | Học phần: không tìm/lọc; lặp học phần nếu máy chủ trả trùng; thứ tự nhóm có thể đổi (sort không ổn định); kéo tải lại lỗi không bắt | — | Tìm theo tên/mã **không dấu**, lọc Còn việc / Có bài quá hạn, đếm "n / tổng", Xóa bộ lọc, phân biệt "chưa có học phần" và "không tìm thấy"; bỏ trùng; nhóm ổn định; giữ nhóm mở/đóng | regression + E2E S1 (gõ ASCII) |
| 17 | D | Theme: màu chính #65A30D trên chữ trắng ~3:1; theme tối thiếu chip/ô nhập/thanh điều hướng | — | Một hàm theme cho sáng/tối: chính #4D7C0F (~5:1), nút/ô nhập ≥ 48 dp, thẻ phẳng viền mảnh, ExpansionTile không kẻ thừa | test 360–412 dp × 1,0–1,5, sáng/tối |
| 18 | D | Mọi tiêu đề mục có ngôi sao; trạng thái trống dùng dấu tích (đọc như "đã xong"); dãy "0" khi chưa có buổi điểm danh; "0 tín chỉ" khi chưa biết tín chỉ | — | Tiêu đề trơn; biểu tượng trung tính; "Chưa có buổi đã chốt"; không in 0 tín chỉ khi chưa có số liệu | ảnh trước/sau |
| 19 | D | Lời giới thiệu so sánh với LMS ("Khác LMS", "Ứng dụng làm gì mà LMS và Portal chưa có"), nút "Chế độ demo", chi tiết "máy chủ/bản xuất" | Bản dở trước đã bỏ phần lớn; còn công tắc "Khác LMS" trong Cá nhân | Bỏ công tắc; câu báo lỗi nói việc người dùng cần làm | test |
| 20 | A | Bản dở trước đổi nhãn nguồn Portal "mô phỏng" thành "dữ liệu tham khảo" | Che tính mô phỏng | Ghi rõ "dữ liệu mô phỏng, không phải kết quả chính thức"; liên kết "mô phỏng, cần đối chiếu" | `portal_test` |
| 21 | B | Runner E2E trả mã 0 khi có kịch bản FAIL | Không có `exit` theo kết quả | `exit 1` khi có kịch bản không đạt hoặc không có kịch bản | đọc mã + lượt chạy |

## 2. Thay đổi theo vai trò

**Sinh viên.** Thanh điều hướng: Tổng quan · Học phần · Việc cần làm · Điểm cần đạt · **Học vụ**. Tổng quan: cảnh báo kèm lý do và một
hành động, Việc ưu tiên có **Xem tất cả**, thẻ GPA ba trạng thái. Việc cần làm: tìm không dấu, lọc môn + trạng thái, nhóm theo hạn hoặc
theo môn, Xóa bộ lọc, đếm "n / tổng". Chi tiết học phần: nội dung theo phần (phần đầu mở, phần khác thu gọn), việc theo trạng thái (đã
xong thu gọn), điểm theo mục, chuyên cần hai nguồn. Lối vào đủ cho học tập trung, thẻ ôn tập, phân tích, thành tích, lịch, kế hoạch,
mục tiêu, nhắc nhở, điểm danh, nguồn dữ liệu.

**Giảng viên.** Giữ Lớp tôi dạy / Cần hỗ trợ / Dự báo / Phân tích / Lớp cố vấn. Danh sách SV: mỗi dòng có biểu tượng + chữ mức
(Đỏ/Vàng/Xanh/Chưa có dữ liệu theo dõi), không còn dòng phụ trống; nhóm khóa/ngành chỉ khi có dữ liệu. Điểm danh: không còn dãy số 0.

## 3. Phân công giảng viên (đối chiếu bằng định danh)

Không đổi so với đợt 20/11: `Check-TeacherScopeApi.ps1` so **tập ID lớp** (thiếu/thừa/trùng), không chỉ tổng; `TeachingScopeV3IT`
(6/6, chạy lại 21/11 b) so tập lớp API với đáp án đọc thẳng CSV gốc cho cả 4 GV. Người dạy = vai trò teacher/editingteacher (shortname
hoặc archetype) ở ngữ cảnh khóa; không suy từ tên.

## 4. Kiểm thử

| Kiểm tra | Kết quả | Bằng chứng |
| --- | --- | --- |
| `flutter analyze` | PASS (sạch) | 21/11 |
| `flutter test` (mặc định) / `--dart-define=APP_MODE=day_du` | PASS 477/477 · 477/477 | gồm 14 test hồi quy mới `student_journey_regression_test.dart` và ma trận 360/390/430 dp × sáng/tối × chữ 1,0/1,3 (`gon_mode_test`) |
| `mvn test` | PASS 408 chạy, 0 lỗi, 1 bỏ qua (có sẵn) | `mvn.log` |
| `TeachingScopeV3IT` (SQL thật, quyền runtime) | PASS 6/6 | `D:\DLU-LMS\Logs\mvn-v3it-21-11b.log` |
| APK build + cài + SHA trên máy = SHA bản build | PASS | mục 5 |
| Kiểm tra tay trên emulator (SV-1, GV-1) | PASS sau sửa | `screens\v3\explore-b1`, `explore-b2-gv` |
| E2E `Run-E2E-V3.ps1` | xem mục 6 | `RealData\e2e\b-r*` |
| 390/430 dp | PASS ở widget test (không tràn, 5 tab SV + Cá nhân); emulator 411 dp. Thiết bị thật 390/430 dp: NOT_RUN | — |

## 5. APK

`D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3b-3876A903.apk`, SHA-256
`3876A9036EF2048DC93FB7E11E58F7BC65F902C460F5A4C3DCB1BB61C7E0813D`; đã cài emulator-5554, SHA đọc trên máy = bản build. Build: `flutter build apk --debug --dart-define=LOCAL_DEVELOPMENT=true
--dart-define=API_BASE_URL=http://127.0.0.1:8081/api/v1`, cài bằng `adb install -r -t` (Start-Demo chỉ cài APK mặc định nếu app
chưa có, nên phải cài tay bản mới).

## 6. E2E và trạng thái cuối

Runner `tools/Run-E2E-V3.ps1` (thay đổi đợt này, nay nằm trong eccbaeb; trường `runner` trong kết quả các lượt 21/11 ghi HEAD 3a66505). Kịch bản SV mở rộng:
Tổng quan → Học phần (gõ ASCII "zzqx" → "Không tìm thấy", Xóa bộ lọc) → Việc cần làm → Điểm cần đạt → Học vụ (mở và quay lại
Bảng điểm, Chương trình đào tạo, Rèn luyện, Quyết định học vụ) → Cá nhân → Điểm danh; S2 tìm học phần không dấu → Chuyên cần
hai khối, buổi đã chốt đúng trạng thái; API SV khác → 403.

| Lượt (APK 3876A903, cùng bản) | Kết quả | Ghi chú |
| --- | --- | --- |
| b-final-e1 | 11/11 PASS, exit 0 | G1–G5, S1–S2, A1–A4 (GV-1..GV-4 đăng nhập UI, số tổng = API = CSV) |
| b-final-e2 | 7/7 PASS, exit 0 | |
| b-final-e3 | 7/7 PASS, exit 0 | |

Trước đó (lịch sử, giữ trong `RealData\e2e`): b-r1/b-r2 FAIL do runner (ô tìm không có nhãn, Nav lệch khi nội dung sát thanh
điều hướng, Sign-Out chưa theo trang Cá nhân mới, chọn nhầm ô tìm thay vì dòng học phần) — đã sửa runner, không phải lỗi app;
b-final-2/3, c1–c2, d1–d3 FAIL khi máy thiếu RAM (Gradle daemon 1 GB còn chạy) và khi chạy ngay sau `pm clear` (lần đăng nhập
đầu sau xóa dữ liệu app; chạy riêng G1 sau `pm clear` thì PASS) — runner đã thêm chờ ô nhập; chuỗi lượt chính thức không xóa dữ liệu
app giữa các lượt. Exit code: các lượt FAIL đều trả 1 (kiểm chứng sửa lỗi #21).

Dữ liệu điểm danh thử: dọn sau cùng (`Remove-AttendanceTestData.ps1 -Apply`), buổi thật không bị đụng (0).

## 7. Giới hạn và việc còn lại

- 1.018 SV trong danh sách lớp có tên đăng nhập không phải mã số và nguồn không có MSSV: hiện "Không có MSSV · ID LMS n".
- Khóa tuyển/ngành/lớp sinh hoạt: không có trong bản xuất → không nhóm.
- Điểm danh LMS: bản xuất chỉ có điểm mục điểm danh, không có buổi → chỉ ghi "điểm chuyên cần".
- Portal tắt trên dữ liệu thật; Học vụ đọc bảng điểm sinh viên nhập (nếu có).
- Backend vẫn chạy chế độ **dữ liệu điểm danh thử** (`-AttendanceTestData`): nhãn "dữ liệu thử" vẫn hiện, không gỡ.
- Không phải "sẵn sàng vận hành": chỉ chạy trên DB cục bộ (cụm thử 55499); 55432 chưa có v3 (thiếu credential postgres).
