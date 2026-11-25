# Đợt c (21/11): đủ chức năng, rõ từng công việc, gọn trên điện thoại

Nối tiếp [`BAO_CAO_NANG_CAP_21-11_B.md`](BAO_CAO_NANG_CAP_21-11_B.md). Kiểm kê: [`KIEM_KE_CHUC_NANG_21-11.md`](KIEM_KE_CHUC_NANG_21-11.md).
Kiểm toán dữ liệu + danh mục xin cô: [`KIEM_TOAN_DU_LIEU_21-11.md`](KIEM_TOAN_DU_LIEU_21-11.md). **Đã commit trong eccbaeb** (đính chính 23/11: dòng "Chưa commit" cũ không còn đúng).

## Tổ chức ba tầng

| Tầng | Sinh viên | Giảng viên |
| --- | --- | --- |
| 1 — việc hằng ngày (thanh điều hướng + Tổng quan) | Tổng quan (cảnh báo, việc ưu tiên, **tiếp tục học**, **kế hoạch hôm nay**, **lối tắt 4 công cụ**, GPA), Học phần, Việc cần làm, Điểm cần đạt, Học vụ; 🔍 Tìm kiếm, 🔔 Thông báo | Lớp tôi dạy (🔍 **Tìm kiếm**), Cần hỗ trợ, Dự báo, Phân tích, Lớp cố vấn |
| 2 — nhóm theo nghiệp vụ | **Công cụ học tập** (Lập kế hoạch · Ôn tập và tập trung · Tiến bộ của bạn); chi tiết học phần (5 tab); Học vụ (4 mục) | **Chi tiết lớp = nơi làm việc**: Sinh viên · Cần hỗ trợ (lớp này) · Dự báo (lớp này) · Điểm danh · Tổng quan lớp · Bài tập/kiểm tra · Phân tích |
| 3 — chi tiết, tùy chọn | hồ sơ việc, buổi điểm danh, cách tính; **Cá nhân = tài khoản, cài đặt, trợ giúp** | hồ sơ học tập SV, buổi điểm danh, lịch sử, ghi chú |

Một chức năng nhiều lối tắt nhưng **một màn và một nguồn dữ liệu** (`StudyToolsScreen.page`, `TodayPlanCard` dùng lại của Kế hoạch tuần,
tab Cần hỗ trợ/Dự báo của shell với lớp chung).

## 1. Chức năng khôi phục

| Chức năng | Trước đợt c | Bây giờ |
| --- | --- | --- |
| Tìm kiếm (SV) | có màn, không có lối vào ở bản gọn | Tổng quan › 🔍 |
| Tìm kiếm (GV) | như trên | Lớp tôi dạy › 🔍 |
| Tiếp tục học | chỉ ở Trang chủ bản đầy đủ | Tổng quan › Tiếp tục học (2 hoạt động gần nhất, mở LMS) |
| Kế hoạch hôm nay | chỉ ở Trang chủ bản đầy đủ | Tổng quan (cùng thẻ, mở Kế hoạch tuần) |
| Tổng quan lớp (tiến độ, điểm) | phải vuốt từ tab khác | Chi tiết lớp › Tổng quan lớp |
| Bộ nhóm Khóa tuyển/Ngành | ẩn ở đợt b | hiện lại; mỗi tiêu chí kiểm riêng, thiếu dữ liệu thì ghi lý do; có dữ liệu thì nhóm theo **từng SV** |

## 2. Chức năng hoàn thiện

- **Danh sách SV của lớp → hồ sơ học tập** (lý do theo dõi, tiến độ, việc, nhắc riêng): trước đợt c chạm không làm gì. Lớp chỉ có ghi danh
  không mở hồ sơ (không có dữ liệu học tập).
- **Dự báo qua môn theo lớp đang chọn chung** (trước luôn mở học phần đầu, phải chọn lại); đổi lớp ở Dự báo cũng cập nhật lớp chung.
- **Lịch**: chạm sự kiện mở **đúng học phần, đúng tab** (Việc cần làm cho hạn nộp, Chuyên cần cho buổi điểm danh). `courseId` máy chủ
  đã gửi nhưng app bỏ qua — đã đọc vào model.
- **Đếm SV khi đang tải**: "Đang tải danh sách sinh viên…" thay "Đang hiện 0/0".
- **Câu chữ đúng nguồn** ở hồ sơ SV (dữ liệu thật): "ngày chưa nộp bài hoặc làm bài kiểm tra", "Tiến độ (theo hoạt động có chấm điểm)",
  "Lần nộp bài… gần nhất" — vì nhật ký hoạt động thật không có, chỉ có sự kiện nộp bài.
- Trình đọc màn hình không đọc mức hai lần ở danh sách SV.

## 3. Chức năng bổ sung (có dữ liệu, làm trọn)

- Màn **Công cụ học tập** (tầng 2) + lối tắt trên Tổng quan.
- Chi tiết lớp → **Cần hỗ trợ / Dự báo của lớp này** (mở tab của shell với đúng lớp, không chọn lại).
- Liên kết **lịch → học phần/việc**.

Không bổ sung: "từ bài cần làm thêm vào kế hoạch" — API kế hoạch chỉ sinh kế hoạch tự động (`generateStudyPlan`), không có thao tác thêm
một việc cụ thể; làm phần giao diện mà không lưu được là trái yêu cầu. Ghi vào việc còn lại.

## 4. Đổi vị trí và đường dẫn mới

| Chức năng | Cũ (đợt b) | Mới |
| --- | --- | --- |
| Lịch hạn nộp và kế hoạch (trước tên "Lịch học") | Cá nhân › Kế hoạch và nhắc nhở | Tổng quan › Công cụ học tập (lối tắt) · Công cụ học tập › Lập kế hoạch |
| Kế hoạch tuần, Mục tiêu | Cá nhân | Công cụ học tập › Lập kế hoạch (Kế hoạch tuần cũng ở lối tắt + thẻ hôm nay) |
| Học tập trung, Thẻ ôn tập | Cá nhân | Công cụ học tập › Ôn tập và tập trung (cả hai có lối tắt Tổng quan) |
| Phân tích, Thành tích, Điểm danh | Cá nhân | Công cụ học tập › Tiến bộ của bạn (Điểm danh còn ở Học phần › nút Điểm danh) |
| Nhắc nhở | Cá nhân | Cá nhân › Cài đặt và Công cụ học tập |
| Rèn luyện | Cá nhân + Học vụ | Học vụ |
| Nguồn dữ liệu | Cá nhân | Cá nhân › Trợ giúp |

## 5. Dữ liệu đã có nhưng sửa ánh xạ

- `courseId` của sự kiện lịch (máy chủ có, app bỏ) → dùng để mở học phần.
- (Đợt b) MSSV trên danh sách lớp: +9 người có tên đăng nhập `MSSV@dlu.edu.vn`.
- Không còn dữ liệu nhóm B khác: khóa/ngành đã truy từ CSV gốc → staging → `lms.user` → view → API → UI: **không có ở nguồn**
  (`dlu_user.csv` 5 cột; cột hồ sơ của `lms.user` rỗng; view gán NULL vì không có nguồn).

## 6. Dữ liệu thực sự cần xin cô

Xem `KIEM_TOAN_DU_LIEU_21-11.md` mục 4 (ưu tiên): (1) userid → MSSV chính thức cho 1.018 tài khoản (187 là tài khoản giảng dạy — đính chính 23/11, xem KIEM_TOAN mục 3);
(2) khóa tuyển, ngành, lớp sinh hoạt theo SV (cohort/cohort_members, user_info_data, hoặc bảng của phòng đào tạo theo MSSV);
(3) danh mục khóa học đầy đủ; (4) hoạt động của 501 lớp ngoài CNTT; (5) completion + log rút gọn; (6) điểm danh Moodle theo buổi;
(7) Portal thật; (8) thời khóa biểu chính thức.

## 7. Kiểm thử và giới hạn

| Kiểm tra | Kết quả |
| --- | --- |
| `flutter analyze` | sạch |
| `flutter test` mặc định / `APP_MODE=day_du` | 483/483 · 483/483 (thêm `class_workspace_test.dart`: chi tiết lớp đủ lối, mở tab không lùi về màn đăng nhập, danh sách SV → hồ sơ, nhóm khóa/ngành có/không dữ liệu, `courseId` của lịch) |
| `mvn test` / IT v3 | không đổi backend ở đợt c (lần chạy đợt b: 408/0/1, IT 6/6) |
| Kiểm tay trên emulator (APK 3D19D60B) | GV-1: chi tiết lớp 7 lối; Cần hỗ trợ mở đúng lớp (30 SV, "mức của riêng học phần này"); Dự báo tự chọn đúng lớp; danh sách SV → hồ sơ; ghi chú khóa tuyển. SV-1: Tổng quan có Tiếp tục học, Kế hoạch học tuần, 4 lối tắt, 🔍; Lịch tuần → chạm hạn nộp → học phần ở tab Việc cần làm |
| E2E 3 lượt cùng APK 3D19D60B | c-final-e1 11/11 (+ GV-1..GV-4 đăng nhập UI, số tổng = API = CSV), c-final-e2 7/7, c-final-e3 7/7; exit 0. Kịch bản SV đi Tổng quan › Công cụ học tập › Tất cả › Điểm danh và kiểm Cá nhân có lối vào Công cụ học tập |

Lượt hỏng trước đó (c-final-1..3, c-final-d1..d2, giữ trong `RealData\e2e`): runner chưa ẩn bàn phím trước khi tìm ô mật khẩu, `Nav` không thử lại khi một lần dump UI rỗng, chờ nút hộp thoại Chốt quá ngắn — đã sửa runner; không có lỗi app nào xuất hiện ở các lượt này (ảnh lúc lỗi: màn đăng nhập có đủ ô, tab Học vụ, màn ghi nhận còn Nháp).

APK: `D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3c-3D19D60B.apk`, SHA-256 `3D19D60B75A521EE853D4CFC2042EE2D47D9E74FF1BDA03C44F6B16617D7470D`, cài emulator-5554, SHA trên máy = bản build.

Lỗi tìm thấy khi kiểm tay và đã sửa: **mở Cần hỗ trợ từ chi tiết lớp đưa về màn đăng nhập** (popUntil route đầu) — sửa: chỉ lùi về
route của Lớp tôi dạy; có test hồi quy dựng màn đăng nhập giả bên dưới.

Giới hạn: khóa/ngành, MSSV còn thiếu, thời khóa biểu, điểm danh Moodle theo buổi, Portal thật — chờ dữ liệu (mục 6). Biểu đồ so sánh tiến
độ giữa các lớp (Trang chủ bản đầy đủ) chưa đưa vào bản gọn. Thiết bị thật 390/430 dp: chưa chạy (đã có widget test 360/390/430 × sáng/tối
× chữ 1,3).
