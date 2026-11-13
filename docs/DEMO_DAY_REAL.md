# Ngày báo cáo 13/11 — chạy trên dữ liệu thật (`lms_mobile_group_real`)

Không có dữ liệu cá nhân trong tài liệu này. Dữ liệu, bảng điểm tự nhập, ảnh và video nằm ở `D:\DLU-LMS\RealData\`
(ngoài repo). Mật khẩu do người dùng tự gõ; không ghi ở đâu.

## 1. Sáng 13/11 — khởi động (Windows PowerShell mở từ Start, bàn phím ENG)

1. Khởi động lại máy (Windows đang chờ cập nhật), tạm dừng Windows Update 1 tuần. Cắm sạc.
2. Mở PowerShell, chạy:
   ```
   cd D:\DLU-LMS-Group
   .\tools\Start-Demo.ps1
   ```
   Mặc định `-Target real`. Script mở cửa sổ **DLU Demo - PostgreSQL** và **DLU Demo - Backend**, bật emulator, cài
   APK real nếu máy đang có bản khác, mở app. Backend tự làm nóng cache cho các tài khoản đăng nhập (khoảng
   1–2 phút); chạy lại `Start-Demo.ps1` sau đó, bảng SẴN SÀNG phải ghi `làm nóng 55/0 done` (số đầu = lời gọi OK).
3. **Không đóng** hai cửa sổ PostgreSQL và Backend trong suốt buổi. Đóng cửa sổ PostgreSQL làm CSDL dừng ngay
   (Windows gửi Ctrl+C, đã xảy ra 12/11 21:59). Thu nhỏ chúng xuống thanh tác vụ.

APK real đang dùng: `D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk`, SHA-256
`2c808aa34af339481e39f271dc289c3d31e3d8e652f9a48e5a9a3d80c9ac796c` (commit 50f372a, bản debug real; cũng ghi trong `SHA256.txt`).
Bản trước 5033cc1d… (CHI TIẾT, commit 8e08cf1) ở `prev-5033cc1d\`.
Bản an toàn d33fc668… (commit 9b33858, trước khi thêm bảng chi tiết) giữ ở `D:\DLU-LMS\Artifacts\real\prev-d33fc668\`;
nếu bản mới lỗi: `adb -s R5CYA2GFBPA install -r D:\DLU-LMS\Artifacts\real\prev-d33fc668\dlu-lms-group-real-debug.apk`.
Bản cũ hơn 80e646fc… ở `prev-80e646fc\`.

Kết quả đúng ở cuối Start-Demo: `DB lms_mobile_group_real`, `Backend /health UP, database CONNECTED`,
`Portal TẮT, làm nóng N/0 done` (hoặc `running` trong 1–2 phút đầu), `APK … (= bản real)`, `Kết luận SẴN SÀNG`.

## 1b. Điện thoại của Vương (máy demo chính, chiếu bằng scrcpy)

- Máy: Samsung SM-S936B (Android 17), serial `R5CYA2GFBPA`, 1080x2340 / 450 dpi, cỡ chữ mặc định, chế độ sáng.
- APK đang cài: bản real ở trên, SHA-256 `2c808aa34af339481e39f271dc289c3d31e3d8e652f9a48e5a9a3d80c9ac796c`. Máy ảo (dự phòng) đang TẮT để trả RAM; trên máy ảo vẫn là bản d33fc668….
- Chiếu màn hình: `D:\DLU-LMS\tools\Chieu-Dien-Thoai.cmd` (adb reverse 8081 rồi mở scrcpy 5.0.1, cửa sổ **Demo**,
  bấm được bằng chuột; scrcpy ở `D:\DLU-LMS\tools\scrcpy\`, không cài gì lên điện thoại).
- Thứ tự lúc 13:30:
  1. Cắm cáp USB, mở khóa điện thoại.
  2. `.\tools\Start-Demo.ps1 -PhysicalDevice` → `Kết luận SẴN SÀNG`.
  3. Chạy `D:\DLU-LMS\tools\Chieu-Dien-Thoai.cmd` → cửa sổ Demo hiện màn hình điện thoại.
  4. Vương bật **Không làm phiền** trên điện thoại (tự bật trong Cài đặt nhanh; agent không đổi cài đặt máy).
  5. Người demo đăng nhập 2212472 (trong vòng 1 giờ trước giờ trình bày), để ở Trang chủ.
- Nút Back hệ thống và ← ở màn gốc các tab không còn làm đăng xuất (về Trang chủ; ở Trang chủ thì không làm gì).
- Hội đồng hỏi Tiến độ / Điểm chuyên cần từ đâu ra: chạm ô đó trên Trang chủ (bảng công thức và từng khóa).
- Hội đồng hỏi vì sao khóa X cao nhất trên biểu đồ GV: chạm cột hoặc nhãn của khóa đó.
- Bộ nhớ đệm máy chủ (real): đăng nhập/đăng xuất không xóa; "Lập lại" kế hoạch chỉ xóa phần của chính sinh viên đó,
  nên màn Phân tích GV (đã làm nóng: Mẫu Thiết kế CTK47, Nhập môn CNTT CTK49A, OOPCTK49A, DATN-K46) vẫn mở ngay.
  Ghi chú/nhắc nhở của GV vẫn xóa toàn bộ (không bấm Gửi khi demo). Thời gian lưu 6 giờ: làm nóng lại bằng Start-Demo
  nếu máy chủ chạy từ sáng.

## 2. Kiểm tra 5 phút trước giờ

| Kiểm | Cách | Đúng khi |
| --- | --- | --- |
| Cache đã nóng | chạy lại `.\tools\Start-Demo.ps1` | dòng Portal ghi `làm nóng N/0 done` |
| Đăng nhập SV | trên emulator gõ MSSV + mật khẩu, **trong vòng 1 giờ trước khi trình bày** (phiên hết hạn sau 1 giờ) | Trang chủ "Xin chào, <MSSV>", thẻ "Học vụ · GPA" |
| Không có Chế độ demo | màn đăng nhập | chỉ có nút Đăng nhập (dữ liệu thật luôn cần mật khẩu) |
| Học vụ | bấm thẻ Học vụ · GPA | dòng "Bảng điểm: sinh viên nhập từ Portal đào tạo · đến HK2 2025-2026" |
| Đăng nhập GV | đăng xuất, gõ tài khoản giảng viên | Trang chủ ghi "Được tổng hợp từ các khóa học · Học kỳ hiện tại"; danh sách khóa có "Bắt đầu MM/YYYY", sinh viên hiện "SV nn" |
| Ẩn danh | mở một khóa › Sinh viên cần theo dõi | không có MSSV nào, nút xuất CSV có khóa |
| Chuyển cổng 8081 | `adb -s R5CYA2GFBPA reverse --list` (Chieu-Dien-Thoai.cmd in ra) | có dòng `tcp:8081 tcp:8081` |
| Cửa sổ Demo | nhìn màn chiếu | cửa sổ "Demo" hiện màn hình điện thoại, bấm chuột được |
| Điện thoại đã đăng nhập | nhìn cửa sổ Demo | Trang chủ "Xin chào, 2212472" |

## 3. Cứu hộ

| Lỗi | Xử lý |
| --- | --- |
| App báo không kết nối / Backend không trả lời | `.\tools\Start-Demo.ps1` lần nữa (dùng lại phần đang chạy, mở lại phần đã tắt). |
| CSDL dừng (backend log "Connection refused") | như trên; script mở lại cửa sổ PostgreSQL. |
| Màn đầu tiên chậm (2–6 s) | cache chưa nóng: đợi 1–2 phút sau khi backend UP, hoặc mở lại màn đó lần nữa. |
| Màn báo "Không thể tải dữ liệu" sau thời gian dài | phiên đã hết hạn (1 giờ): đăng xuất, đăng nhập lại. |
| Emulator treo | đóng cửa sổ Emulator, `.\tools\Start-Demo.ps1`. |
| Máy hỏng / dữ liệu thật lỗi | `.\tools\Stop-Demo.ps1` rồi `.\tools\Start-Demo.ps1 -Target demo` (dữ liệu minh họa, APK final cũ chạy được; nói rõ với hội đồng đây là bản dự phòng). |
| Điện thoại mất kết nối / cửa sổ Demo đóng | cắm lại cáp, mở khóa máy, chạy lại `Chieu-Dien-Thoai.cmd`. |
| Điện thoại vẫn không được | chuyển sang máy ảo: `.\tools\Start-Demo.ps1` (bật máy ảo; nếu báo chưa khởi động xong thì khởi động nguội theo hướng dẫn), đăng nhập 2212472. |
| Hết mọi cách | trình bày bằng ảnh trên slide: phía sinh viên slide 11, phía giảng viên slide 14 (ảnh trong `D:\DLU-LMS\RealData\screens\slides\`). Không có video dự phòng. |

Tắt sau buổi: `.\tools\Stop-Demo.ps1`.

## 4. Những gì dữ liệu thật không có (và app hiện gì)

- Tiến độ CTĐT, quyết định học vụ: "Chưa có dữ liệu Portal cho MSSV này" (Portal API mô phỏng bị tắt trên real).
- GPA dự kiến từ LMS: các khóa học kỳ này chưa có điểm trên LMS nên không có; Mô phỏng GPA vẫn cho chọn điểm từng môn.
- Chi tiết từng buổi điểm danh, lượt xem tài liệu: không có; chuyên cần = điểm mục điểm danh, "hoạt động" = nộp bài
  hoặc làm bài kiểm tra.
- Chi tiết: docs/REAL_DATA_IMPORT.md.

---

## Cập nhật 13/11 tối: bản gọn (TINH GỌN, nhánh tinh-gon-sau-bao-ve)

- APK mặc định nay là **bản gọn**: `D:\DLU-LMS\Artifacts\real\dlu-lms-group-real-debug.apk`, SHA-256
  `e665e1bbfdd6a16238a3f7a241575c2d869f39dbeb5b3b0cb83197ce3bc99c26`. Bản 13/11 (2c808aa3…) ở `prev-2c808aa3\`.
- Sinh viên có 4 tab: Tổng quan, Điểm cần đạt, GPA dự kiến, Cá nhân. Giảng viên có 3 tab: Cần hỗ trợ, Dự báo qua môn, Lớp cố vấn (chỉ cố vấn).
- Giảng viên thấy MSSV. Khi trình chiếu: **Tài khoản › Chế độ trình chiếu**, hoặc `Start-Demo.ps1 -PhysicalDevice -ForceAnonymize`.
- Kịch bản: `docs\KICH_BAN_DEMO_90_GIAY.md`; bản có số liệu thật: `D:\DLU-LMS\RealData\kich-ban-demo-gon.txt`.
- An toàn và tài khoản thử: `docs\HUONG_DAN_DEMO_AN_TOAN.md`.
- **Chưa kiểm trên điện thoại.** Cụm PostgreSQL chính cần khởi động lại trước (xem `docs\RESUME_STATE.md`).
