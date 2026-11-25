# Báo cáo 24/11/2026 — hoàn thiện trải nghiệm và nghiệm thu qua app thật (emulator)

Nối tiếp [`BAO_CAO_23-11.md`](BAO_CAO_23-11.md). Mốc: HEAD `eccbaeb` + thay đổi **chưa commit** của 23–24/11 (không tự commit).
Môi trường: PostgreSQL 18.6 `127.0.0.1:55499` / `lms_mobile_group_real_v3` (+ migration 2026-11-23), backend chạy từ mã
hiện tại (`spring-boot:run`, hồ sơ `real`, điểm danh ở chế độ dữ liệu thử, `DEMO_MODE=on`), emulator `emulator-5554`
(Pixel, 1080×2400, 420 dpi ≈ 411 dp). Dữ liệu: bản xuất Moodle 11/2026 (bài nộp mới nhất 12/11/2026).

**Phạm vi kết luận:** "đã kiểm trên emulator trong môi trường cục bộ". Chưa kiểm trên điện thoại thật; chưa có khóa ký phát
hành; chưa đủ điều kiện vận hành thực tế (xem `BAN_CAI_VA_KET_NOI.md`).

## 1. Tài khoản đã dùng (che thông tin)

| Vai trò | Tài khoản | Cách chọn / đối chiếu |
| --- | --- | --- |
| Giảng viên | GV-1 … GV-4 (4 tài khoản được giao: 70 / 60 / 46 / 109 lớp) | tập id lớp đối chiếu CSV gốc (thư mục ngoài Git `doi-chieu-20-11`) = API = số trên màn |
| Sinh viên A | 221**** | có tệp bảng điểm Portal do chính SV cung cấp (MSSV trong tên tệp) **và** MSSV này có trong danh sách lớp (`derived.class_roster.student_code`, lấy từ `idnumber`/quy tắc 7 số đã kiểm) → danh tính đối chiếu được; 3 việc chưa xong |
| Sinh viên B | SV đầu tiên có MSSV 7 số trong buổi điểm danh thử của GV-1 (runner chọn qua API) | MSSV từ danh sách lớp, không đoán từ tên đăng nhập |

Mật khẩu thử cục bộ chỉ đọc từ `.local\test-password.txt` (ngoài Git) vào biến môi trường của tiến trình; không in, không
ghi vào mã hay log.

## 2. Lỗi tìm thấy khi dùng app thật và đã sửa (24/11)

| # | Phát hiện trên emulator | Ảnh hưởng | Sửa | Kiểm lại |
| --- | --- | --- | --- | --- |
| 1 | Thanh điều hướng dưới chỉ hiện chữ của tab đang chọn (SV và GV) | 4/5 biểu tượng không có nhãn, khó hiểu | luôn hiện nhãn | ảnh `24-11-plan/p09` |
| 2 | Nút "Xem tất cả"/"Tất cả" lơ lửng giữa dòng | trông lỗi bố cục | tiêu đề mục: nút sát lề phải | ảnh |
| 3 | 4 nút công cụ học tập rộng hẹp khác nhau | mép phải nham nhở | lưới 2 cột bằng nhau | ảnh |
| 4 | Thẻ "Tiếp tục học" lặp tên chương | thừa chữ | không lặp khi tiêu đề đã có | — |
| 5 | Menu ⋮ của mục kế hoạch bị gộp vào ô đánh dấu | trình đọc màn hình không mở được Sửa/Xóa | tách nút ⋮ | test `personal_plan_test` (không còn PopupMenuButton trong CheckboxListTile) |
| 6 | Ô ngày Kế hoạch tuần: ngày CN bị cắt; đọc thành "0, T2 23/11 0′" | phải vuốt mới thấy; đọc khó | 7 ngày vừa chiều ngang khi đủ chỗ; nhãn trợ năng "T5 26/11, 45 phút trong kế hoạch" | ảnh `p02`; test có hành động chạm |
| 6b | (do sửa 6 gây ra, phát hiện khi chạy UI) ô ngày mất hành động chạm với trợ năng | trình đọc màn hình không chọn được ngày | khai báo `onTap` trên nút ngữ nghĩa | test hồi quy `hasAction(tap)` |
| 7 | "90/90 phút" là phút đã xếp nhưng thanh là phút đã học | hai số lẫn nhau | "Đã học x/y phút", thanh theo cùng số | ảnh |
| 8 | Nút ngân sách "30′ 60′ 90′ 120′" | ký hiệu khó hiểu | tiêu đề "Thời gian học mỗi ngày (phút)" + số | ảnh |
| 9 | Ngân sách tự nhảy 90 → 60 sau khi lưu một mục | lựa chọn của người dùng bị đổi | chỉ lấy mức máy chủ suy ra ở lần tải đầu | — |
| 10 | Việc quá hạn: mọi ngày đều cảnh báo "Ngày này sau hạn nộp" | câu sai ngữ cảnh | "Việc này đã quá hạn trên LMS. Vẫn có thể xếp lịch để hoàn thành." | ảnh `p04` |
| 11 | Thẻ việc không cho biết đã có trong kế hoạch | dễ thêm trùng, không biết ngày | nút đổi thành "Trong kế hoạch: T5 26/11" | ảnh `p09`, test |
| 12 | Mục kế hoạch chỉ ghi "Hạn LMS" | chưa phân biệt rõ đã học / đã nộp | "Đã học" và "Chưa nộp trên LMS · hạn …" / "Đã nộp bài trên LMS" tách dòng | ảnh `p02` |
| 13 | So sánh lớp đánh số hạng giữa các môn khác nhau | xếp hạng gây hiểu nhầm (1 hoạt động vs 13) | chỉ xếp hạng khi đã chọn một môn | test |
| 14 | "Hoàn thành hết 93 · từ 50% 0 · dưới 50% 0" | khó đọc | "Xong tất cả: 93 SV · từ 50% trở lên: 0 · dưới 50%: 0" | ảnh |
| 15 | Câu chữ kiểu "bị cộng điểm": "+30", "Vì sao có điểm này", "Không có tiêu chí nào bị cộng điểm", "Cần dưới 30 điểm… giảm số điểm", "điểm theo dõi giảm từ 90 xuống 15", "mức Vàng (từ 30 điểm)" | người đọc cảm giác SV bị chấm điểm phạt | lý do nói bằng mức ảnh hưởng ("ảnh hưởng nhiều/vừa/ít"); chỉ số gọi là "Chỉ số cần chú ý"; bảng Cách tính giữ con số dưới tên "trọng số"; gợi ý: "…thì sẽ chuyển lên mức Xanh" (backend + app) | test cập nhật, có kiểm không còn "+30"/"+40" |
| 16 | Màn Kế hoạch tuần tràn ở 320 dp, chữ 1,3× (tiêu đề ngày, ô ngày) | chữ bị cắt | chữ trong ô tự thu nhỏ; số phút co được | `polish_n18_test` 320/360/390 × sáng/tối × 1,3 |
| 17 | Runner E2E: sau khi đăng xuất, một lần dump UI rỗng làm runner bấm Back và thoát app | 6/11 kịch bản hỏng giả | chờ màn đăng nhập, không bấm Back ở màn đăng nhập, mở lại app nếu không ở tiền cảnh | lượt E2E sau |

## 3. Dữ liệu: rà lại nguồn đã cung cấp (mục 7 của yêu cầu)

| Nội dung | Kết luận | Bằng chứng |
| --- | --- | --- |
| MSSV của tài khoản | **Có nguồn một phần, đã nối**: `idnumber` (qua bảng `lms.user` của 173 lớp CNTT) + quy tắc tên đăng nhập 7 số / `7 số@dlu.edu.vn` (đã kiểm 21/11). 1.018 tài khoản còn lại: **nguồn thực sự không có** — `query.txt` chỉ lấy `ID, auth, deleted, username, email` từ `dlu_user` (5 cột, đã đếm lại 24/11) | `D:\DLU-LMS\RealData\Data_11-2026\...\query.txt`; `database/audit/2026-11-23_missing_student_code.sql` |
| Khóa tuyển, ngành, lớp sinh hoạt | **Chưa được cung cấp** (không có cột/tệp nào trong 19 CSV; không có cohort, user_info_data) | đếm cột 19 CSV (24/11) |
| Bảng điểm, rèn luyện Portal | **Có cho 2 SV** (tệp do chính SV cung cấp, ngoài repo) — đã nhập, dùng cho Học vụ của 2 SV này | `D:\DLU-LMS\RealData\portal\` |
| Điểm danh Moodle theo buổi, nhật ký truy cập, completion | **Chưa được cung cấp** | như KIEM_TOAN_DU_LIEU mục 2 |

Dữ liệu thử do đợt này tạo và đã dọn: buổi điểm danh thử (`is_test`, xóa bằng `tools\Remove-AttendanceTestData.ps1 -Apply`),
mục kế hoạch thử (ghi chú "E2E…", xóa qua giao diện), 1 phiên học tập trung thử của SV A (xóa theo đúng user + thời điểm).
Không gửi thông báo/nhắc tới người dùng thật; không ghi gì lên LMS.

## 4. Lỗi tìm thấy nhờ kịch bản UI mới (sau mục 2)

| # | Phát hiện | Sửa | Kiểm lại |
| --- | --- | --- | --- |
| 18 | **Sửa buổi đã chốt → nhập lý do → Xác nhận: app hiện màn đỏ** (`_dependents.isEmpty`). Hộp thoại lý do hủy `TextEditingController` ngay khi đóng, lúc ô nhập còn trên màn. Cùng mẫu ở "Hủy buổi" và "Mục tiêu tự chọn" (Điểm cần đạt) | hộp thoại nhập dùng chung `showTextInputDialog` tự quản lý vòng đời controller | E2E G6 PASS trên APK sau sửa; widget test sửa sau chốt |
| 19 | Mục tiêu: màn trống chỉ một dòng chữ, nút "+" không nhãn | trạng thái trống có biểu tượng; nút "Thêm mục tiêu" | ảnh sweep |
| 20 | Tiêu đề "Phân tích Học tập" viết hoa lệch | "Phân tích học tập" | — |

Ghi nhận không phải lỗi app: một lần ANR ("DLU LMS isn't responding") ở lần mở đầu sau khi cài, đúng lúc máy chủ đang chạy song song
toàn bộ test Flutter (CPU đầy) với bản debug (JIT). Chạy lại khi máy rảnh: không lặp lại qua 4 lượt E2E. Cần kiểm lại trên bản
release (AOT) và điện thoại thật.

## 5. Hành trình đã chạy qua giao diện thật (emulator)

**Sinh viên A (thủ công, có ảnh `D:\DLU-LMS\RealData\screens\23-11b`, `24-11-plan`, `24-11-upgrade`, `24-11-reminder`):**
Việc cần làm → Thêm vào kế hoạch (Ngày mai, 90 phút, ghi chú) → *Xem* mở đúng ngày → Đổi ngày/thời lượng/ghi chú → đánh dấu
"Đã học" (dòng LMS vẫn "Chưa nộp trên LMS") → mở lại app còn nguyên → Lịch chạm ngày 26 → mở đúng Kế hoạch ngày 26 → thêm trùng
cùng ngày bị từ chối, ngày khác hỏi "Thêm buổi nữa?", bấm Lưu hai lần liên tiếp chỉ tạo một mục → sửa khi mất mạng: báo "Đang
ngoại tuyến…", giữ nội dung đã nhập, có mạng lại lưu được → xóa các mục thử (API: 0 mục còn lại).
Học tập trung: bắt đầu → Back (hỏi 3 lựa chọn) → Rời màn hình → cập nhật app → mở lại: "Đang tiếp tục phiên học trước", thời
gian đúng → về nền + hệ điều hành kết thúc tiến trình (`am kill`) → mở lại: phiên còn → Tạm dừng (giờ đứng) → nền → Tiếp tục →
Kết thúc và lưu → máy chủ đúng **1** phiên, 5 phút (không tính thời gian tạm dừng).
Nhắc nhở: cấp quyền thông báo qua hộp thoại hệ thống → thông báo thử hiện → có mục kế hoạch ngày mai → nhắc 19:00 25/11 được đặt
→ **khởi động lại emulator** → báo thức vẫn đăng ký (bộ nhận BOOT_COMPLETED). Rà 9 lối vào Công cụ học tập: mở được hết, không
màn lỗi (`24-11-sweep`).
Cập nhật bản cài: 1.0.0/1.1.0 → 1.1.1 → … → 1.1.4 bằng `install -r`, không gỡ, không xóa dữ liệu: 13/13 khóa dữ liệu trên máy giữ
nguyên (phiên học tập trung đang chạy, ảnh chụp nhắc nhở, giao diện tối, tên đăng nhập đã nhớ).

**Tự động (runner `tools\Run-E2E-V3.ps1` + `tools\e2e\Scenarios-24-11.ps1`):** G1 Lớp tôi dạy = API = CSV · G2 tạo buổi thử ·
G3 ghi 4 trạng thái, lưu nháp, chốt (chưa ghi nhận không thành vắng) · **G6 sửa sau chốt có lý do + lịch sử** · G4 Cần hỗ trợ
theo lớp · G5 mở lại app · S1 SV đi các tab, Học vụ 4 mục · S2 SV xem buổi của mình, 403 với dữ liệu người khác và API GV ·
**G7 hai phiên (A = app, B = API): đổi lọc thấy "Nơi khác vừa lưu", hộp thoại xung đột giữ kết quả B; vòng 2 chọn giữ của mình;
mất mạng (cắt kết nối) không báo đã lưu, có mạng lưu đúng một lần; hủy buổi có lý do** · **G8 So sánh lớp: số lớp, n/N, thời điểm
dữ liệu = API** · **S3 kế hoạch cá nhân** · A1–A4 bốn GV đăng nhập, số tổng = API = CSV gốc.

## 6. Hiệu năng (đo trên app, không dùng thời gian SQL thay thế)

| Đo | Kết quả | Ghi chú |
| --- | --- | --- |
| GV 109 lớp: bấm Đăng nhập → số tổng "Lớp tôi dạy" hiện | 5,6 s | gồm độ trễ thăm dò UI (mỗi lần dump 0,5–2,6 s) và bản debug (JIT) |
| So sánh tiến độ: bấm → số liệu hiện | 5,7 s | như trên |
| API tương ứng (máy chủ) | summary 4–11 ms, danh sách 3–30 ms, comparison 127–151 ms | đã có bộ nhớ đệm |
| Khung hình khi cuộn | **NOT_RUN** | `dumpsys gfxinfo` không đếm khung hình của Flutter (vẽ trên surface riêng); cần bản `--profile` + DevTools |

## 7. Ma trận nghiệm thu

Mốc: HEAD `eccbaeb` + diff chưa commit 23–24/11 · backend mã hiện tại, hồ sơ `real`, điểm danh dữ liệu thử, `DEMO_MODE=on` ·
schema `lms_mobile_group_real_v3` + migration 2026-11-23 · dữ liệu bản xuất 11/2026 (bài nộp mới nhất 12/11/2026).

**APK cuối:** `D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3h-B4B98CBC.apk`, phiên bản **1.1.4+6**, SHA-256
`B4B98CBCBC700D198497B807B3AC8207A92E31D04B6293099BAE785D41B4DC08` (debug, `API_BASE_URL=http://127.0.0.1:8081/api/v1`), đã cài
emulator-5554, SHA trên máy = bản build. APK có E2E đầy đủ gần nhất: `dlu-lms-group-v3g-19B30320.apk` (1.1.3+5), SHA-256
`19B30320C3AC4901AD17483C5C95BFF4181C3EDB0B717EE1C02CDB68100A2570`. E2E đầy đủ trên đúng APK cuối: **15/15 PASS** (lượt final2-24-11).

### 7a. Kiểm thử tự động

| Hạng mục | Kết quả | Bằng chứng |
| --- | --- | --- |
| `flutter analyze` | PASS (0 issue) | |
| `flutter test` bản gọn / bản đầy đủ | PASS 516/516 · 516/516 | `D:\DLU-LMS\Logs\flutter-test-24-11-b.log`, `…-24-11-daydu.log` |
| `mvn test` + `TeachingScopeV3IT` (SQL thật, quyền runtime) | PASS 431 (0 lỗi, 1 bỏ qua có sẵn) · IT 9/9 | `D:\DLU-LMS\Logs\mvn-24-11.log` |
| Cỡ 320/360/390/430 dp × chữ 1,0/1,3 × sáng/tối | PASS (widget test: polish_n18, class_comparison, class_workspace) | |

### 7b. Thao tác UI trên emulator (không phải thiết bị thật)

| Kịch bản | APK | Kết quả | Bằng chứng |
| --- | --- | --- | --- |
| E2E e4: G1, G2, G3, **G6**, G4, S1, S2, **G7**, **G8**, **S3**, A1–A4 | 19B30320 | PASS 14/15 · G5 FAIL (runner thăm dò sớm sau khi khởi động lại app) | `D:\DLU-LMS\RealData\e2e\e4-24-11\` |
| E2E e5 (chạy lại G1→G3, G6, G5) | 19B30320 | PASS 5/5 | `…\e2e\e5-g5-24-11\` |
| E2E e2 (trước khi sửa lỗi 18) | EE497C68 | 12/15: G6 FAIL = **lỗi app thật** (màn đỏ), G5 hỏng theo, G7 FAIL = cách mô phỏng mất mạng chưa cắt kết nối (sửa runner) | `…\e2e\e2-24-11\` |
| E2E final trên B4B98CBC (lần 1) | B4B98CBC | không hoàn tất — hệ thống dừng ở G1 vì máy thiếu bộ nhớ | `D:\DLU-LMS\Logs\e2e-final-24-11.log` |
| **E2E final2 trên APK cuối (chạy lại theo yêu cầu, 24/11 02:39–02:54)** | **B4B98CBC** | **PASS 15/15**: G1, G2, G3, G6, G4, G5, S1, S2, G7, G8, S3, A1–A4 | `D:\DLU-LMS\RealData\e2e\final2-24-11\`, `D:\DLU-LMS\Logs\e2e-final2-24-11.log` |
| SV: kế hoạch cá nhân trọn vòng, chống trùng, bấm đúp, mất mạng, lịch → kế hoạch | 9537CF20 → C9A364B1 → EE497C68 | PASS (thủ công, có ảnh và đối chiếu API) | `screens\23-11b`, `24-11-plan` |
| SV: học tập trung Back / nền / bị hủy tiến trình / tạm dừng / lưu không trùng | C9A364B1 | PASS (1 phiên trên máy chủ) | `screens\24-11-upgrade` |
| SV: nhắc nhở — cấp quyền, thông báo thử, đặt lịch, **còn sau khởi động lại** | 19B30320 | PASS | `screens\24-11-reminder`, `dumpsys alarm` |
| SV: rà 9 lối vào Công cụ học tập | 19B30320 | PASS (mở được, không màn lỗi) | `screens\24-11-sweep` |
| Cập nhật bản cài giữ dữ liệu (trước–sau) | 9537CF20 → C9A364B1 | PASS: 13/13 khóa dữ liệu, phiên đang chạy, giao diện tối | `screens\24-11-upgrade\prefs-keys-*.txt` |
| Mục tiêu: lỗi tải môn học, Thử lại, giữ nội dung | — | NOT_RUN trên UI (khó tạo lỗi chọn lọc một API trên emulator); PASS widget test C3 | |
| GPA: tải lại lỗi giữ giả định | — | NOT_RUN trên UI (Portal tắt ở hồ sơ real; SV A dùng tệp bảng điểm); PASS widget test C2 | |
| Nhắc: lỗi một nguồn giữ nhắc; đổi tài khoản | — | NOT_RUN trên UI; PASS test C1 (24 test) | |
| Ảnh nhiều cỡ màn trên emulator (đổi density) | — | NOT_RUN: ảnh chụp lúc đổi mật độ không hợp lệ (đã xóa), chỉ giữ ảnh đăng nhập 360 dp chữ 1,3 | `screens\24-11-sizes` |
| Khung hình khi cuộn | — | NOT_RUN (xem mục 6) | |
| Hai phiên điểm danh | 19B30320 | PASS **app + API** (không phải hai thiết bị thật) | E2E G7 |

### 7c. Thiết bị thật

| Hạng mục | Kết quả |
| --- | --- |
| Cài/cập nhật/chạy trên điện thoại thật | **NOT_RUN** — không có thiết bị kết nối trong đợt này |
| Bản release ký khóa phát hành | **NOT_RUN** — chưa có khóa (việc của owner, `BAN_CAI_VA_KET_NOI.md`) |

## 8. Vấn đề còn tồn tại và bước tiếp theo

| Vấn đề | Ảnh hưởng | Bước tiếp theo cụ thể |
| --- | --- | --- |
| Runner E2E thỉnh thoảng thăm dò sớm sau khi khởi động lại app (G1/G5) | chỉ ảnh hưởng độ ổn định kiểm thử | đã thêm chờ màn đăng nhập/Ensure-App; nếu còn, tăng thời gian chờ sau `Restart-App` |
| Một lần ANR khi máy đầy tải, bản debug | chưa rõ trên bản release | build `--release` (AOT) và đo lại thời gian khởi động trên điện thoại thật |
| Khung hình khi cuộn chưa đo được | chưa có số | build `--profile`, DevTools Performance cho GV 109 lớp |
| Thiết bị thật, khóa phát hành, HTTPS, đăng nhập chính thức | chưa vận hành thực tế được | `BAN_CAI_VA_KET_NOI.md` mục 2–4 |
| Dữ liệu: MSSV 1.018 tài khoản, khóa/ngành, điểm danh Moodle, completion/log | chức năng nhóm theo khóa/ngành chỉ ghi "chưa xác định" | danh mục xin cô `KIEM_TOAN_DU_LIEU_21-11.md` mục 4 |
| Màu/cỡ chữ cố định ở các màn phân tích **bản đầy đủ** | không thấy lỗi đọc/tràn trong test; chưa xem bằng ảnh | rà bằng ảnh khi chạy bản đầy đủ trên emulator |

## 9. Hướng dẫn tự kiểm tra nhanh

1. `tools\Start-Demo.ps1 -Database real_v3 -AttendanceTestData` (PostgreSQL 55499 chạy tách rời; tắt bằng `tools\Stop-Demo.ps1`).
2. Cài APK cuối: `adb install -r -t D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3h-B4B98CBC.apk`, so `adb shell sha256sum` với SHA ở mục 7.
3. Đi theo `KICH_BAN_PHAN_BIEN_23-11.md`. Kiểm câu chữ: Tổng quan → "Cảnh báo cao nhất" → *Vì sao* (chỉ số cần chú ý, ảnh
   hưởng nhiều/vừa/ít, không còn "+30").
4. Sau khi thử: `tools\Remove-AttendanceTestData.ps1 -Apply`.

**Kết luận:** đã kiểm qua giao diện trên emulator trong môi trường cục bộ cho các hành trình chính của SV và GV (mục 5, 7b), với
các giới hạn đã nêu. **Chưa** nghiệm thu trên điện thoại thật và **chưa** đủ điều kiện vận hành thực tế.

Dữ liệu thử sau lượt final2: buổi điểm danh thử đã xóa (đếm lại 0/0, buổi thật không bị chạm); mục kế hoạch thử còn 0.
