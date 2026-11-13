# Báo cáo kiểm thử theo ba điểm nổi bật

Thay cho `KIEM_THU_TRONG_TAM.md`. Không chứa dữ liệu cá nhân.

## Thuật ngữ

- **Trường hợp kiểm thử (test case):** một trường hợp có đầu vào và kết quả mong đợi. Một phương thức `@Test` của JUnit
  hoặc một `test()`/`testWidgets()` của Flutter là một trường hợp; vòng lặp tạo nhiều trường hợp thì mỗi lần là một trường hợp.
- **Lượt chạy (test execution):** một lần chạy một trường hợp. Chạy lại cả bộ là thêm lượt chạy, không thêm trường hợp.
- **Kết quả:** đạt, không đạt, bỏ qua, lỗi.

## Số lượt chạy (lấy từ log thật, 14/11/2026 02:30–02:45, nhánh `tinh-gon-sau-bao-ve`)

| Bộ | Lệnh | Nguồn số | Lượt chạy | Đạt | Không đạt | Lỗi | Bỏ qua |
|---|---|---|---:|---:|---:|---:|---:|
| Backend | `.\tools\Test-Backend.ps1` (`mvn clean test`) | dòng tổng của Maven Surefire trong log | 384 | 383 | 0 | 0 | 1 |
| Ứng dụng, bản gọn (mặc định) | `flutter test --machine` | sự kiện `testDone` không ẩn | 416 | 416 | 0 | 0 | 0 |
| Ứng dụng, bản đầy đủ | `flutter test --dart-define=APP_MODE=day_du` | dòng tổng của trình chạy | 416 | 416 | 0 | 0 | 0 |
| Ứng dụng | `flutter analyze` | | — | không có vấn đề | | | |

Thay đổi so với 13/11: backend 367 → 384 (+17: tài khoản thử 16, học kỳ khoa khác 1); ứng dụng 392 → 416
(+24: đăng nhập 4, khoa khác 1, thuật ngữ 15, Lớp cố vấn 4). Trước 14/11, lần chạy bản đầy đủ có 1 test hỏng sẵn
(test công tắc luôn đòi `gon`); đã sửa để kiểm theo cờ build.

- Một lượt bỏ qua của backend là kiểm thử cần cơ sở dữ liệu riêng (bật bằng biến môi trường), không phải lỗi.
- **Không cộng thêm** số trường hợp bảo mật: chúng đã nằm trong tổng. Đếm lại 14/11 theo tên lớp (Security, Anonymizer,
  PathIdentity, Login, SignIn) trên báo cáo Surefire của lần chạy trên: 12 lớp, 61 lượt chạy (gồm `DemoModeLoginApiTest` 7).
  Số "13 lớp, 64 lượt" ngày 13/11 không tái tạo được bằng đúng mẫu này; dùng số mới.
- Các con số cũ được đếm hoặc đo lại:
  - "327 ca" → nay 367 lượt chạy backend.
  - "348" → nay 392 lượt chạy ứng dụng.
  - "50 bảo mật" → nay đếm 64, theo cách đếm nêu trên.
  - "99,82%" → kiểm lại, đúng.
  - "9 API, 95% dưới 0,2 giây" → **bỏ**: chưa đo lại đúng bộ đó. Thay bằng số đo mới của bản gọn ở mục Hiệu năng.
- `flutter test` và `flutter test --dart-define=APP_MODE=day_du` chạy cùng các kiểm tra. Lý do: test cũ ghim bản đầy đủ,
  `gon_mode_test.dart` ghim bản gọn (`test/flutter_test_config.dart`). Hai bản đều được biên dịch và kiểm.

Kiểm thử chạy trên **cụm sao chép dữ liệu thật** (cổng 55499, dùng một lần, quyền `lms_group_app`), bật bằng biến môi trường.
Lần chạy 14/11 02:34 (`-Dtest=*RealIT,RealDatabaseQueriesIT,GpaPortalCheckIT,AccuracyBacktestIT`): 16 lượt, 13 đạt, 0 không đạt, 3 bỏ qua.

| Lớp | Lượt chạy 14/11 | Kết quả |
|---|---:|---|
| `TeacherSupportRealIT` | 4 | 4 đạt |
| `RealDatabaseQueriesIT` | 6 | 6 đạt (bài kiểm tra có hạn đóng quá hạn giống bài tập, dữ liệu 12/11) |
| `StudentTermRealIT` | 1 | đạt: 19/19 học kỳ của hai bảng điểm thật khớp số học phần và số tín chỉ |
| `StudentTermV2RealIT` (mới) | 1 | đạt trên `lms_mobile_group_real_v2` của bản sao: vẫn 19/19; lớp khoa khác không mở Điểm cần đạt |
| `UserAccountsRealIT` (mới) | 1 | đạt: -Init/-Check/-Revoke và đăng nhập bằng SQL thật; 2.930 tài khoản hợp lệ, thu hồi về 0 |
| `GpaPortalCheckIT` | 2 | bỏ qua lần này (cần thêm biến môi trường riêng); lần 13/11: đạt 2/2 |
| `AccuracyBacktestIT` | 1 | bỏ qua lần này (cần biến môi trường riêng); lần 13/11: đạt, lệch 0 trên 2.288 lượt |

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

## 6. Tài khoản thử cho hội đồng (DEMO_MODE, 14/11)

| Mã | Mô tả | Đầu vào | Mong đợi | Thực tế | Tệp và test |
|---|---|---|---|---|---|
| TK-01 | Sinh viên đăng nhập bằng MSSV, giảng viên bằng tên đăng nhập LMS; vai trò lấy từ máy chủ | `app.user_accounts` (giả lập) | STUDENT 205 / TEACHER 102 | Đạt | `DemoModeLoginApiTest.studentByMssvAndTeacherByUsernameGetTheirRoleFromTheTable` |
| TK-02 | Người không có trong dữ liệu, bị xóa, bị khóa; hash không phải BCrypt; vai trò lạ | | cùng một câu trả lời 401 | Đạt | `DemoModeLoginApiTest.unknownDeletedOrSuspendedUser…` |
| TK-03 | Khóa tạm sau 5 lần sai, mở lại sau 15 phút | 5 lần sai | 429, rồi 200 | Đạt | `DemoModeLoginApiTest.fiveFailuresStillLockTheAccount` |
| TK-04 | JSON Web Token 1 giờ | | hết hạn sau 3.600 giây | Đạt | `DemoModeLoginApiTest.tokenLastsOneHour` |
| TK-05 | 403 khi xem dữ liệu người khác; giảng viên khác đường dẫn | | 403 / 403 / 403 | Đạt | `DemoModeLoginApiTest.anotherStudentsDataIs403…` |
| TK-06 | Log không có mã đăng nhập, mật khẩu, hash | | | Đạt | `DemoModeLoginApiTest.logsNeverContainTheLoginOrThePassword` |
| TK-07 | DEMO_MODE tắt: màn đăng nhập không có nhãn, chỉ tài khoản backend.json | | `demoMode=false` | Đạt | `LoginApiTest.demoModeIsOffByDefaultAndTheTableIsNotUsed` |
| TK-08 | -Init từ chối khi DEMO_MODE tắt, thiếu hoặc yếu mật khẩu, CSDL demo/dev, chưa có bảng | | không ghi gì | Đạt | `tools/DemoAccountsAdminTest` (3) |
| TK-09 | -Init: một hash BCrypt mỗi dòng, chỉ in số tổng; -Logins; -Check; -Revoke | | | Đạt | `DemoAccountsAdminTest` (5) |
| TK-10 | Trên SQL thật (bản sao): người dùng hợp lệ, đăng nhập, đổi MSSV thì không vào được, thu hồi | | 2.930 dòng → 0 | Đạt | `tools/UserAccountsRealIT` |
| TK-11 | Ứng dụng: nhãn "Chế độ thử nghiệm cho hội đồng" khi bật; ẩn khi tắt hoặc máy chủ cũ; 384 dp chữ 1,0 và 1,3 | | | Đạt | `test/login_test.dart` nhóm "Chế độ thử nghiệm cho hội đồng" (4) |

## 7. Lớp của khoa khác (lms_mobile_group_real_v2, 14/11)

| Mã | Mô tả | Đầu vào | Mong đợi | Thực tế | Tệp và test |
|---|---|---|---|---|---|
| HK-08 | Lớp khoa khác ghép như mọi lớp nhưng không có `lmsCourseId` | 2 dòng Portal, 1 lớp CNTT, 2 lớp khoa khác | BOTH có `lmsNoGrades`; LMS_NO_GRADES | Đạt | `StudentTermServiceTest.otherFacultyClassesAreListedButNeverOpenTheTargetScreen` |
| HK-09 | Đối chiếu trên v2 của bản sao | 2 bảng điểm thật | 19/19 học kỳ vẫn khớp | Đạt | `portal/StudentTermV2RealIT` |
| HK-10 | Ứng dụng: "Có lớp trên LMS, chưa có điểm trong dữ liệu", không mở Điểm cần đạt, 384 dp chữ 1,0 và 1,3 | | | Đạt | `test/gon_mode_test.dart` "lớp của khoa khác…" |

## 8. Rà thuật ngữ (14/11)

| Mã | Mô tả | Mong đợi | Thực tế | Tệp và test |
|---|---|---|---|---|
| TN-01 | Chuỗi hiển thị của 12 tệp màn chính bản gọn không có "khóa", "ĐTB", "TB", "TL", "TC", "GV", "môn" (ngoài "qua môn"), "Moodle" | 0 chỗ | Đạt (12 trường hợp) | `test/thuat_ngu_test.dart` |
| TN-02 | Lời nhắc soạn sẵn, nhãn dữ liệu thật, cờ "GPA < 2,0" | đúng câu mới | Đạt (3) | `test/thuat_ngu_test.dart` nhóm "chuỗi đã sửa ngày 14/11" |
| TN-03 | Lớp cố vấn: nhãn GPA không viết tắt, không tràn ở 384 dp | | Đạt (2) | `test/portal_test.dart` "14/11: nhãn GPA…" |
| TN-04 | Tab Lớp cố vấn có câu hỏi của màn và dòng "Khác LMS" | | Đạt (2) | `test/gon_mode_test.dart` "Lớp cố vấn: có câu hỏi…" |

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
