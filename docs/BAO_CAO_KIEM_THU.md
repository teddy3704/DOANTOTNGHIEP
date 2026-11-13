# Báo cáo kiểm thử theo ba điểm nổi bật

Thay cho `KIEM_THU_TRONG_TAM.md`. Không chứa dữ liệu cá nhân.

## Thuật ngữ

- **Trường hợp kiểm thử (test case):** một trường hợp có đầu vào và kết quả mong đợi. Một phương thức `@Test` của JUnit
  hoặc một `test()`/`testWidgets()` của Flutter là một trường hợp; vòng lặp tạo nhiều trường hợp thì mỗi lần là một trường hợp.
- **Lượt chạy (test execution):** một lần chạy một trường hợp. Chạy lại cả bộ là thêm lượt chạy, không thêm trường hợp.
- **Kết quả:** đạt, không đạt, bỏ qua, lỗi.

## Số lượt chạy (lấy từ log thật, 13/11/2026, nhánh `tinh-gon-sau-bao-ve`)

| Bộ | Lệnh | Nguồn số | Lượt chạy | Đạt | Không đạt | Lỗi | Bỏ qua |
|---|---|---|---:|---:|---:|---:|---:|
| Backend | `mvn test` (tools\Use-LocalToolchain.ps1 rồi `$groupMaven $groupMavenCache test`) | `backend\target\surefire-reports\TEST-*.xml` của lần chạy (56 tệp) | 353 | 352 | 0 | 0 | 1 |
| Ứng dụng | `flutter test --machine` | sự kiện `testDone` không ẩn | 392 | 392 | 0 | 0 | 0 |
| Ứng dụng | `flutter analyze` | | — | không có vấn đề | | | |

- Một lượt bỏ qua của backend là kiểm thử cần cơ sở dữ liệu riêng (bật bằng biến môi trường), không phải lỗi.
- **Không cộng thêm** số trường hợp bảo mật: chúng đã nằm trong 353. Đếm theo tên lớp (Security, Anonymizer, PathIdentity,
  Login, SignIn): 13 lớp, 64 lượt chạy trong lần chạy trên.
- Các con số cũ được đếm hoặc đo lại:
  - "327 ca" → nay 367 lượt chạy backend.
  - "348" → nay 392 lượt chạy ứng dụng.
  - "50 bảo mật" → nay đếm 64, theo cách đếm nêu trên.
  - "99,82%" → kiểm lại, đúng.
  - "9 API, 95% dưới 0,2 giây" → **bỏ**: chưa đo lại đúng bộ đó. Thay bằng số đo mới của bản gọn ở mục Hiệu năng.
- `flutter test` và `flutter test --dart-define=APP_MODE=day_du` chạy cùng các kiểm tra. Lý do: test cũ ghim bản đầy đủ,
  `gon_mode_test.dart` ghim bản gọn (`test/flutter_test_config.dart`). Hai bản đều được biên dịch và kiểm.

Kiểm thử chạy trên **cụm sao chép dữ liệu thật** (cổng 55499, dùng một lần, quyền `lms_group_app`), bật bằng biến môi trường:

| Lớp | Lượt chạy | Kết quả |
|---|---:|---|
| `TeacherSupportRealIT` | 4 | 4 đạt |
| `AccuracyBacktestIT` | 1 | đạt (SQL dựng lại khớp view: lệch 0 trên 2.288 lượt) |
| `GpaPortalCheckIT` | 1 | đạt (khớp 2/2 bảng điểm) |
| `RealDatabaseQueriesIT` | 6 | 6 đạt (test bài kiểm tra đã sửa theo dữ liệu ngày 12/11: bài có hạn đóng quá hạn giống bài tập) |
| `StudentTermRealIT` | 1 | đạt: 19/19 học kỳ của hai bảng điểm thật khớp số học phần và số tín chỉ |
| `GpaPortalCheckIT` (kịch bản GPA dự kiến) | 1 | đạt: khớp số tính tay (1/1) |



## 1. Cảnh báo sớm kèm lý do

| Mã | Mô tả | Đầu vào | Mong đợi | Thực tế | Tệp và test |
|---|---|---|---|---|---|
| CB-01 | Không nộp bài từ 14 ngày được cộng 40 | 14 / 13 / 6 ngày, có 1 bài quá hạn | +40 / +25 / 0 | Đạt | `service/RiskScoreTest.fourteenDaysWithoutHandInAdds40ThirteenAdds25` |
| CB-02 | 3 bài quá hạn ra mức Đỏ khi đã im lặng một tuần | 3 quá hạn, 7 ngày không nộp, 0 lượt nộp trong 7 ngày | 65 điểm, Đỏ; riêng 3 bài quá hạn là 30 điểm, Vàng | Đạt | `RiskScoreTest.threeOverdueIsThirtyPointsAndWithTheUsualSilenceItIsRed` |
| CB-03 | Không có bài quá hạn thì không phạt "lâu không nộp" | 30 ngày, 0 quá hạn | 0 điểm, không có chữ "đăng nhập" | Đạt | `RiskScoreTest.withoutOverdueWorkSilenceIsNotAReasonOnRealData` |
| CB-04 | Ngưỡng tính cả biên, tối đa 100 | 29, 30, 59, 60; mọi dấu hiệu | Xanh, Vàng, Vàng, Đỏ; 100 | Đạt | `RiskScoreTest.cutOffsAreInclusiveAndScoreIsCappedAt100` |
| CB-05 | Sinh viên thấy đúng điểm và lý do giảng viên thấy | một dòng rủi ro | cùng điểm, cùng lý do | Đạt | `service/LearningHealthServiceTest.studentSeesExactlyTheTeachersScoreAndReasons` |
| CB-06 | "Làm gì để lên mức tốt hơn" tính bằng RiskScore | 3 quá hạn, 20 ngày, tiến độ 50% | "Nộp 1 trong 3 bài… từ 90 xuống 15, lên mức Xanh" | Đạt | `service/RiskImprovementTest.submittingOverdueWorkStepsDownLevelByLevelWithRiskScoreNumbers` |
| CB-07 | Cần hỗ trợ: mỗi sinh viên một dòng, khóa nặng nhất, sắp đúng thứ tự | 2 khóa, 1 sinh viên ở cả hai | 1 dòng, khóa Đỏ, 2 khóa; bằng điểm thì nhiều bài quá hạn hơn trước | Đạt | `service/TeacherSupportServiceTest` (3 trường hợp) |
| CB-08 | Bài năm học cũ và bài của nhóm lớp khác không làm tăng cảnh báo | dữ liệu thật | 0 dòng rủi ro hoặc việc ngoài học kỳ hiện tại; 0 bài nhóm lớp "quá hạn" khi không có bằng chứng tiếp cận | Đạt | `TeacherSupportRealIT.oldYearAndOtherGroupWorkNeverRaisesTheWatchScore` |
| CB-09 | Người dùng khác không xem được dữ liệu của nhau | không token / giảng viên khác / sinh viên | 401 / 403 / 403; đúng giảng viên: 200 | Đạt | `TeacherSupportSecurityTest`, `V2SecurityTest` (17), `TeacherSupportRealIT.anotherTeacherSeesNoneOf…` |
| CB-10 | Giảng viên thấy MSSV, không bao giờ thấy họ tên hay email; trình chiếu và ẩn danh bắt buộc thì không còn MSSV | phản hồi giảng viên | MSSV hoặc "Thiếu MSSV"; "SV nn" | Đạt | `security/TeacherAnonymizerTest` (3), `TeacherSupportRealIT.responsesShowMssv…` |
| CB-11 | Bản gọn: Tổng quan có nguyên nhân cụ thể, không tràn ở 384 dp, dài tối đa 1,5 màn | dữ liệu giả lập, chữ 1,0 và 1,3 | "Phát triển ứng dụng Desktop: 3 bài quá hạn…"; không lỗi bố cục | Đạt | `test/gon_mode_test.dart` "cảnh báo cao nhất…" (2) |

## 2. Điểm cần đạt và GPA dự kiến

| Mã | Mô tả | Đầu vào | Mong đợi | Thực tế | Tệp và test |
|---|---|---|---|---|---|
| GPA-01 | Điểm 0 khác chưa có điểm | bài 1 = 0 so với bài 1 chưa chấm | đã chấm 1, hiện tại 0, cần 100% / chưa chấm 0, hiện tại rỗng | Đạt | `service/GradeForecastEdgeTest.zeroIsAGradeButMissingIsStillToCome` |
| GPA-02 | Mục tiêu không còn khả thi | điểm đã có quá thấp | NOT_FEASIBLE | Đạt | `service/GradeForecastServiceTest.unreachableTargetIsNotFeasible` |
| GPA-03 | Đã chấm hết bài | mọi bài có điểm | không còn phần còn lại; hiện tại = điểm cuối | Đạt | `GradeForecastServiceTest.allGradedHasNoRemainingAndCurrentIsTheFinalGrade` |
| GPA-04 | Học cải thiện lấy điểm cao hơn, không cộng tín chỉ | D cũ, đang học lại | chỉ thay khi cao hơn | Đạt | `portal/LocalTranscriptServiceTest.anImprovementRetakeReplacesTheOldScoreWithoutAddingCredits`, `…theBestPassedAttemptCountsEvenIfALaterOneIsLower` |
| GPA-05 | Học phần không tính GPA bị loại | `tinh_gpa = 0` | không vào tử và mẫu | Đạt | `LocalTranscriptServiceTest.gpaUsesCreditsAndSkipsCoursesThatDoNotCount` |
| GPA-06 | Vắng thi tính trong học kỳ, không tính tích lũy | dòng VT | đúng như Portal | Đạt | `LocalTranscriptServiceTest.absentFromExamCountsInTheTermButNotInTheCumulative` |
| GPA-07 | GPA tính lại khớp Portal trên bảng điểm thật | 2 bảng điểm | khớp tín chỉ, hệ 10, hệ 4 | Đạt (2/2) | `portal/GpaPortalCheckIT` |
| GPA-08 | "Cách tính" nêu "không còn khả thi" và điểm cao nhất có thể đạt; trường hợp đã chấm hết | dữ liệu giả lập | đúng các câu | Đạt | `test/gon_mode_test.dart` "Cách tính…" |
| GPA-09 | Mục tiêu xếp loại ở đúng biên | GPA bằng đúng ngưỡng | cần đúng mức trung bình của xếp loại | Đạt | `portal/AcademicEngineTest.gpaExactlyOnTheBandStillNeedsTheBandAverage` |

## 3. Dự báo qua môn

| Mã | Mô tả | Đầu vào | Mong đợi | Thực tế | Tệp và test |
|---|---|---|---|---|---|
| DB-01 | Đúng nhóm ở các giá trị biên | cần 60 / 60,1 / 85 / 85,1 / 100 / 0 / 140 | An toàn / Cần cố gắng / Cần cố gắng / Nguy cơ cao / Nguy cơ cao / Chắc qua / Không còn khả thi | Đạt | `service/GradeForecastEdgeTest.bandsAtTheExactBoundaries` |
| DB-02 | Ngưỡng nhóm theo tài liệu | | | Đạt | `GradeForecastServiceTest.bandsFollowTheDocumentedThresholds` |
| DB-03 | Mọi sinh viên có nhóm, gấp nhất trước | danh sách lớp | | Đạt | `service/TeacherForecastTest.everyRosterStudentGetsABandAndTheListIsMostUrgentFirst` |
| DB-04 | Khóa của giảng viên khác: không tìm thấy, không đọc gì | | 404 | Đạt | `TeacherForecastTest.anotherTeachersCourseIsNotFoundAndLoadsNothing` |
| DB-05 | Chưa có điểm nào: cần đúng ngưỡng qua ở mọi bài | | | Đạt | `TeacherForecastTest.studentWithoutAnyGradeNeedsThePassMarkEverywhere` |
| DB-06 | Trọng số từng bài cộng lại bằng 1 | cây hai cấp | | Đạt | `GradeForecastServiceTest.twoLevelTreeWeightsSumToOneAndFollowEachLevel` |
| DB-07 | Dùng đúng hàm của ứng dụng khi chạy lại giữa khóa | tín hiệu tại T | khớp `passBand` | Đạt | `service/AccuracyBacktestTest.forecastBandUsesTheAppEngine` |

## 4. Học kỳ và học phần

| Mã | Mô tả | Đầu vào | Mong đợi | Thực tế | Tệp và test |
|---|---|---|---|---|---|
| HK-01 | Ghép theo mã hoặc tên trùng khớp trong cùng học kỳ, một dòng mỗi học phần | 4 dòng Portal, 3 lớp LMS | 5 dòng; nhãn BOTH, PORTAL_ONLY, LMS_ONLY | Đạt | `portal/StudentTermServiceTest.portalAndLmsMergeByCodeOrExactName…` |
| HK-02 | Học lại ở hai học kỳ; có HK3; học kỳ hiện tại; GPA học kỳ chỉ khi đủ điểm | F ở HK1, B ở HK3 | mỗi học kỳ đúng lần học của nó | Đạt | `StudentTermServiceTest.retakeInTwoTerms…` |
| HK-03 | Không có bảng điểm Portal: chỉ lớp LMS và cờ chưa đầy đủ; khóa không rõ học kỳ được gom riêng | | `complete=false`, nhóm "Chưa xác định học kỳ" | Đạt | `StudentTermServiceTest.withoutPortal…` |
| HK-04 | Bảng ghép tay ưu tiên; hai lớp cùng tên thì không đoán | | | Đạt | `StudentTermServiceTest.manualMapWinsAndAmbiguousNamesNeverMatch` |
| HK-05 | Sinh viên A không lấy được của sinh viên B | | 401 / 403 / 403 / 200 | Đạt | `StudentTermSecurityTest` |
| HK-06 | Ứng dụng: chọn học kỳ, dòng tổng, nhãn nguồn, chạm sang Điểm cần đạt, chưa đầy đủ, trống, lỗi, 384 dp chữ 1,0 và 1,3 | | | Đạt | `test/gon_mode_test.dart` nhóm "Học kỳ" |
| HK-07 | Đối chiếu bảng điểm thật | 2 bảng điểm | khớp từng học kỳ | Đạt (19/19) | `portal/StudentTermRealIT` |

## 5. Gọn và dễ hiểu: số lần bấm

Nhóm "Số lần bấm (GỌN 5)" trong `test/gon_mode_test.dart` đi đúng số bước:
- sinh viên: 0 / 2 / 3 / 1;
- giảng viên: 0 / 2.

Kèm kiểm chế độ tối ở 384 dp (chữ 1,0 và 1,3), 3 trang giới thiệu, và dòng "Khác LMS" ẩn được.

## Độ bao phủ mã (chỉ phần ba điểm nổi bật, tỉ lệ dòng)

Backend: JaCoCo (`backend/pom.xml`, chạy cùng `mvn test`), `backend\target\site\jacoco\jacoco.csv`.

| Lớp | Dòng được chạy | Tỉ lệ |
|---|---:|---:|
| RiskScore | 28/28 | 100,0% |
| RiskImprovement | 43/43 | 100,0% |
| LearningHealthService | 100/104 | 96,2% |
| GradeForecastService | 183/188 | 97,3% |
| ClassInsightsService (cả lớp) | 597/615 | 97,1% |
| TeacherSupportService | 109/110 | 99,1% |
| AcademicEngine | 102/103 | 99,0% |
| LocalTranscriptService | 367/374 | 98,1% (trước 47,3%; thêm `LocalTranscriptEndpointsTest`) |

Ứng dụng: `flutter test --coverage`, `frontend\coverage\lcov.info` (không vào repo).

| Tệp | Dòng | Tỉ lệ |
|---|---:|---:|
| screens/gon/student_gon.dart | 308/401 | 76,8% |
| screens/gon/teacher_gon.dart | 251/422 | 59,5% |
| screens/gon/notification_bell.dart | 15/25 | 60,0% |
| widgets/why_level.dart | 72/75 | 96,0% |
| screens/student/grade_forecast_screen.dart | 172/206 | 83,5% |
| screens/student/portal/gpa_simulation_tab.dart | 152/169 | 89,9% |
| screens/teacher/class_forecast_section.dart | 98/110 | 89,1% |
| core/gpa_simulator.dart | 44/44 | 100,0% |
| models/learning_health.dart, teacher_support.dart, grade_forecast.dart, class_forecast.dart | 231/234 | 98,7% |

## Hiệu năng (API mà bản gọn dùng)

Lệnh: backend chạy với `-NoCacheWarm`, rồi `.\tools\Measure-Gon.ps1 -CopyConfig <tệp cấu hình tạm của cụm sao chép>`.
Đo trên cụm sao chép dữ liệu thật, quyền `lms_group_app`, một người dùng, tuần tự, 127.0.0.1.
"Lần đầu" là lần gọi đầu tiên khi bộ nhớ đệm còn trống. Trung vị và mức 95% tính trên 30 lần gọi tiếp theo.
Kết quả CSV: `D:\DLU-LMS\RealData\perf\gon-perf-20261113-194742.csv`.

| Màn: API | Lần đầu (ms) | Trung vị (ms) | Mức 95% (ms) |
|---|---:|---:|---:|
| Tổng quan: learning-health | 289 | 1,4 | 2,5 |
| Tổng quan: tasks (không đệm) | 107 | 101 | 174 |
| Tổng quan: portal/summary | 13 | 4,4 | 6,9 |
| Chuông: notifications | 11 | 4,3 | 6,7 |
| Điểm cần đạt: courses (không đệm) | 85 | 89 | 134 |
| Điểm cần đạt: grade-forecast | 214 | 0,6 | 1,0 |
| GPA dự kiến: gpa-simulation (không đệm) | 421 | 547 | 606 |
| Cần hỗ trợ: support | 1.623 | 2,0 | 7,2 |
| Dự báo: teacher courses | 305 | 0,7 | 2,9 |
| Dự báo: teacher grade-forecast | 716 | 0,6 | 0,8 |

Khi khởi động, bộ làm nóng tự gọi trước `support` và `grade-forecast`, nên người dùng thường gặp số đã có bộ nhớ đệm.
