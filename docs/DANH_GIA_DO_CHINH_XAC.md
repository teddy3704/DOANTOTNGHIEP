# Đánh giá độ chính xác trên dữ liệu thật

Tài liệu này chỉ có phương pháp và tỉ lệ tổng: không tên khóa, không số liệu theo từng khóa, không mã sinh viên.
Báo cáo đầy đủ (bảng chéo, khóa bị loại, bảng xét ngưỡng) nằm ngoài repo: `D:\DLU-LMS\RealData\danh-gia\danh-gia-do-chinh-xac.md`.

## Cách chạy lại (một lệnh, chỉ đọc)

```
.\tools\Run-Backtest.ps1                              # cụm nhóm 55432: owner gõ mật khẩu postgres vào ô ẩn
.\tools\Run-Backtest.ps1 -Port 55499 -NoPasswordPrompt # cụm sao chép dùng một lần (D:\DLU-LMS\RealData\pgtest)
```

- Code: `backend/src/test/java/com/dlu/lmsmobile/service/AccuracyBacktestIT.java` (đọc dữ liệu, dựng tín hiệu tại T),
  `AccuracyBacktest.java` (phần thuần), `AccuracyBacktestTest.java` (7 trường hợp kiểm thử của phần thuần, chạy trong `mvn test`).
- Kết nối `setReadOnly(true)` + `SET TRANSACTION READ ONLY`, một giao dịch, rollback khi xong. Không tạo bảng, không ghi CSDL.
- Số liệu dưới đây: lần chạy 13/11/2026 trên cụm sao chép 55499 (cùng bản xuất 11/2026, cùng script import).

## Phương pháp

1. **Chọn khóa.** Khóa có sinh viên, có mục điểm `itemtype = 'course'` có `finalgrade`, đã kết thúc trước ngày xuất dữ liệu,
   thời lượng 2–30 tuần, từ một nửa số sinh viên có điểm tổng khóa. Khóa không có ngày kết thúc lấy hạn nộp muộn nhất.
   - **Tập CHÍNH:** khóa có mục thi cuối kỳ trên LMS (tên mục điểm có "thi", "cuối kỳ", "final", "kết thúc") có điểm cho
     từ một nửa số sinh viên. Chỉ ở tập này điểm tổng khóa trên LMS được coi là điểm học phần đầy đủ.
   - **Tập MỞ RỘNG:** mọi khóa đã giữ (điểm tổng khóa có thể chỉ là phần quá trình).
2. **Nhãn kết quả.** Tỉ lệ điểm tổng khóa = `finalgrade / rawgrademax` (thang Moodle dùng khi tính dòng đó; `grademax` của mục
   tổng khóa trong bản xuất không cùng thang với `finalgrade`). Ngưỡng đạt: `gradepass` nếu có (0 khóa có), nếu không 40% (4,0/10).
   **Không đạt** = dưới ngưỡng, hoặc ghi danh mà không có điểm tổng khóa.
3. **Mốc T:** 1/3 và 1/2 thời lượng khóa. Tại T chỉ dùng bài nộp, lượt làm bài, điểm và hoạt động có thời gian trước T;
   bài quá hạn = hạn trước T mà chưa nộp hoặc chưa có điểm trước T; số ngày chưa nộp tính đến T.
4. **Đúng logic ứng dụng.** Tín hiệu đưa vào chính `RiskScore.breakdown(..., handInsOnly = true)`, `LearningHealthService.level`,
   `GradeForecastService.forecast` và `passBand`. Bản SQL dựng tín hiệu được kiểm tự động: chạy với T = thời điểm chạy trên
   39 khóa học kỳ hiện tại và so từng cột với view `derived.student_risk_indicator`: **2.288 lượt, lệch 0** ở số bài quá hạn,
   số lượt nộp 7 ngày, số ngày chưa nộp và điểm theo dõi (test thất bại nếu lệch).

## Kết quả cảnh báo sớm

| Tập, mốc | Số mẫu | Không đạt chung | Đỏ: tỉ lệ không đạt | Em không đạt được cảnh báo (Vàng hoặc Đỏ) | Em đạt bị cảnh báo nhầm |
|---|---|---:|---:|---:|---:|
| CHÍNH, 1/3 | 8 khóa, 280 lượt | 18,9% | 65,2% (15/23) | 43,4% | 19,8% |
| CHÍNH, 1/2 | 8 khóa, 280 lượt | 18,9% | 27,6% | 45,3% | 38,3% |
| MỞ RỘNG, 1/3 | 91 khóa, 5.331 lượt | 23,3% | 31,2% | 44,7% | 40,2% |
| MỞ RỘNG, 1/2 | 91 khóa, 5.331 lượt | 23,3% | 29,1% | 54,4% | 48,3% |

- Tập CHÍNH, mốc 1/3: em ở mức Đỏ không đạt 65,2%, gấp 3,4 lần tỉ lệ chung 18,9%. Mức Xanh: 14,2%.
  Mốc này cách ngày kết thúc trung vị 7,1 tuần; em không đạt được cảnh báo sớm trung vị 10,7 tuần.
- Điểm yếu: chỉ bắt được khoảng 4–5 trên 10 em không đạt. Những em còn lại ở mức Xanh vì trên dữ liệu thật, khi
  chưa có bài quá hạn thì "lâu chưa nộp" không được cộng điểm. Đến mốc 1/2, nhiều em đạt cũng có bài quá hạn nên báo nhầm tăng.
- Tập MỞ RỘNG: mức Đỏ chỉ cao hơn tỉ lệ chung một ít (31% so với 23%). Ở tập này điểm tổng khóa thường thiếu điểm thi,
  nên nhãn kết quả kém tin cậy hơn.
- Xét ngưỡng khác (tập CHÍNH, 1/3): Đỏ ≥ 50 bắt thêm 4/53 em không đạt (28,3% → 35,8%) nhưng báo nhầm thêm 5/227 em đạt
  (3,5% → 5,7%). Chưa có ngưỡng nào tốt hơn rõ rệt ở cả hai mốc và hai tập: **không đề xuất đổi ngưỡng**.

## Kết quả dự báo qua môn

| Tập, mốc | Chắc qua: không đạt | An toàn: không đạt | Cần cố gắng hoặc Nguy cơ cao: không đạt | Không còn khả thi: không đạt |
|---|---:|---:|---:|---:|
| CHÍNH, 1/3 | 0/34 | 18,4% | 2/2 | (không có) |
| CHÍNH, 1/2 | 0/8 | 15,4% | 2/2 | (không có) |
| MỞ RỘNG, 1/3 | 34,3% | 21,1% | 71,0% (66/93) | 82,4% (28/34) |
| MỞ RỘNG, 1/2 | 1,4% | 23,5% | 83,7% (72/86) | 33,3% (3/9) |

- Ở tập CHÍNH, nhóm Chắc qua đúng 100%; mọi em ở Cần cố gắng đều không đạt.
- Hạn chế: dự báo chỉ thấy các mục điểm đã có trên sổ điểm tại T. Ở mốc 1/3 nhiều khóa mới có một vài mục, nên
  "Chắc qua" ở tập MỞ RỘNG sai 34%; đến mốc 1/2 chỉ còn sai 1,4%. Nhóm "Chưa có điểm" (chưa có điểm nào tại T) không dự báo.

## Trọng số và GPA

- **Trọng số:** `aggregationcoef2` (chuẩn hóa trên các mục sinh viên đã có điểm) khớp `aggregationweight` của Moodle
  29.972 / 30.027 dòng = **99,82%**, sai số ≤ 0,001 (kiểm lại, đúng con số cũ).
- **Phát hiện:** dự báo trong ứng dụng hiện **không dùng** trọng số này. `ForecastRepository` không đọc `aggregationcoef2`,
  nên mọi mục được chia đều. Đo trên điểm cuối khóa của tập CHÍNH (249 lượt): điểm hiện có của ứng dụng lệch ≤ 5 điểm %
  so với điểm tổng Moodle ở **64,3%** số lượt (chia đều). Nếu dùng `aggregationcoef2` thì con số này là **92,8%**.
  Đây là **đề xuất chờ owner duyệt**: đổi `ForecastRepository` để đọc trọng số. Ứng dụng chưa đổi.
- **GPA:** `LocalTranscriptService.parse` tính lại từ bảng điểm thật cho ra đúng số tín chỉ tích lũy, điểm trung bình
  tích lũy hệ 10 và hệ 4 như Portal: **khớp 2/2 bảng điểm**
  (`GpaPortalCheckIT`, chạy với `GPA_CHECK_FILE` và `REAL_TRANSCRIPT_DIR` trỏ vào thư mục ngoài repo).

## Ví dụ tính tay (số giả định)

**Điểm cần đạt.** Khóa có 4 bài, chưa đặt trọng số, nên mỗi bài 1/4. Đã chấm bài 1: 6/10 (60%) và bài 2: 8/10 (80%).
Ngưỡng qua 50%.
1. Điểm đã có nhân trọng số: 0,25 × 60 + 0,25 × 80 = 35.
2. Phần còn lại: 0,25 + 0,25 = 0,5.
3. Điểm cần ở mỗi bài còn lại để qua: (50 − 35) ÷ 0,5 = 30%. Nhóm "An toàn" (từ 60% trở xuống).
4. Để đạt 80%: (80 − 35) ÷ 0,5 = 90%, vẫn khả thi. Để đạt 90%: (90 − 35) ÷ 0,5 = 110%, **không còn khả thi**.
   Điểm cao nhất có thể đạt: 35 + 0,5 × 100 = 85%.

**GPA dự kiến.** Đã tích lũy 120 tín chỉ, GPA 2,50, tức 300 điểm tín chỉ. Đang học ba học phần:
- học phần mới 3 tín chỉ, dự kiến B (3,0): +9;
- học phần mới 4 tín chỉ, dự kiến C (2,0): +8;
- học cải thiện 2 tín chỉ, điểm cũ D (1,0), dự kiến B (3,0): thay điểm cũ vì cao hơn, +2 × (3,0 − 1,0) = +4,
  không cộng thêm tín chỉ.

GPA dự kiến = (300 + 9 + 8 + 4) ÷ (120 + 3 + 4) = 321 ÷ 127 = **2,53**. Học phần không tính GPA (giáo dục thể chất,
quốc phòng) không vào cả tử số lẫn mẫu số.
