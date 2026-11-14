# Báo cáo kiểm thử theo ba điểm nổi bật

Thay cho `KIEM_THU_TRONG_TAM.md`. Không chứa dữ liệu cá nhân.

## Thuật ngữ

- **Trường hợp kiểm thử (test case):** một trường hợp có đầu vào và kết quả mong đợi. Một phương thức `@Test` của JUnit
  hoặc một `test()`/`testWidgets()` của Flutter là một trường hợp; vòng lặp tạo nhiều trường hợp thì mỗi lần là một trường hợp.
- **Lượt chạy (test execution):** một lần chạy một trường hợp. Chạy lại cả bộ là thêm lượt chạy, không thêm trường hợp.
- **Kết quả:** đạt, không đạt, bỏ qua, lỗi.

## Số lượt chạy (lấy từ log thật, 14/11/2026 11:30–12:35, nhánh `tinh-gon-sau-bao-ve`; backend commit cb59fca, ứng dụng commit abc0aed)

| Bộ | Lệnh | Nguồn số | Lượt chạy | Đạt | Không đạt | Lỗi | Bỏ qua |
|---|---|---|---:|---:|---:|---:|---:|
| Backend | `.\tools\Test-Backend.ps1` (`mvn clean test`) | dòng tổng của Maven Surefire trong log | 387 | 386 | 0 | 0 | 1 |
| Ứng dụng, bản gọn (mặc định) | `flutter test --machine --coverage` | sự kiện `testDone` không ẩn | 426 | 426 | 0 | 0 | 0 |
| Ứng dụng, bản đầy đủ | `flutter test --dart-define=APP_MODE=day_du` | dòng tổng của trình chạy | 426 | 426 | 0 | 0 | 0 |
| Ứng dụng | `flutter analyze` | | — | không có vấn đề | | | |
| E2E máy ảo (7 tình huống) | `.\tools\Run-E2E.ps1` | `D:\DLU-LMS\RealData\e2e\bc1..3-14-11\result.json` | 3 lượt cuối × 7 = 21 | 21 | 0 | 0 | 0 |

Thay đổi so với lần ghi 14/11 đêm: backend 384 → 387 (+3: `JdbcUserAccountStoreTest` 2, chính sách mật khẩu thử 1; test dự báo sửa
theo nhóm "Chưa có điểm"); ứng dụng 416 → 426 (+10: đăng nhập 1, dự báo chưa có điểm 1, mục tiêu GPA 1, `teacher_gon_test.dart` 7; test cũ được sửa cho bố cục mới).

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

## 9. Kiểm thử đầu-cuối trên máy ảo (14/11)

Công cụ: `tools\Run-E2E.ps1` + `tools\e2e\AdbUi.ps1` (ADB và `uiautomator dump`; **không phải** Flutter `integration_test`).
Đăng nhập thật qua giao diện: runner gõ MSSV/tên đăng nhập và mật khẩu thử (đọc từ `DLU_TEST_PASSWORD` lúc chạy, không lưu, không
biên dịch vào APK). Máy chủ local trên `lms_mobile_group_real` (cụm 55432), máy ảo `emulator-5554` (Pixel, Android x86_64).
Không ghi gì vào dữ liệu LMS; tình huống 7 kiểm số dòng `app.notifications` và `app.teacher_notes` không đổi sau khi bấm Hủy.

| # | Tình huống | Kiểm tra (assertion) |
|---|---|---|
| E2E-1 | Đăng nhập đúng vai trò | không có nút "Chế độ demo" trên dữ liệu thật; vào Tổng quan, 4 tab, không có tab giảng viên |
| E2E-2 | Sinh viên thấy học phần nguy cơ | "Cảnh báo cao nhất · mức Đỏ/Vàng" có nguyên nhân cụ thể; mở "Vì sao ở mức này" có "Tổng: n/100 điểm" |
| E2E-3 | Xem điểm cần đạt | câu hỏi của màn, dòng Khác LMS, câu kết luận "Bạn cần trung bình …" |
| E2E-4 | GPA nếu được B rồi xóa giả định | ban đầu +0,00; chọn B → GPA dự kiến đổi, cùng thang 4; Xóa giả định → về +0,00, nút xóa biến mất |
| E2E-5 | Xem học kỳ | chip "HKn YYYY-YYYY (hiện tại)", dòng tổng "n học phần · n tín chỉ", nhãn nguồn; Cá nhân; đăng xuất về màn đăng nhập |
| E2E-6 | Giảng viên xem sinh viên cần hỗ trợ | đăng nhập GV; bật Chế độ trình chiếu (công tắc ở trạng thái bật); dòng "SV nn"; không có số 7 chữ số trên màn |
| E2E-7 | Nhắc riêng rồi Hủy | chi tiết vẫn ẩn danh; hộp "Nhắc riêng SV nn"; Hủy đóng hộp; số dòng nhắc và ghi chú không đổi; Dự báo qua môn mở được, vẫn ẩn danh; đăng xuất |

Lịch sử mọi lượt (không xóa lượt hỏng):

| Lượt | APK | Kết quả | Ghi chú |
|---|---|---|---|
| run0-14-11-loi-runner | 41c29561 | 4 PASS, 3 FAIL | lỗi runner: nhãn nhiều dòng không khớp regex; ứng dụng đúng (xem UI dump) |
| luot1-14-11 | 41c29561 | 7/7 PASS | ảnh hỏng: màn máy ảo không vẽ lại, 10 ảnh giống nhau → thêm kiểm `SCREENSHOT_STALE` |
| luot2-14-11 | 41c29561 | 7/7 PASS | ảnh tốt; còn chip "Trung bình" khó hiểu → sửa |
| chot1-14-11 | 63afdceb | 7/7 PASS | ảnh báo cáo; lượt đầu sau khi bật máy chủ |
| chot2-14-11 | 63afdceb | 7/7 PASS | |
| chot3-14-11 | 63afdceb | 3 PASS, 4 FAIL | một lần chạm tab GPA không được nhận, các tình huống sau hỏng theo → runner chạm lại tối đa 3 lần (đếm "retries"), tình huống 6 tự mở lại ứng dụng |
| chot4-14-11 | 63afdceb | 7/7 PASS, 0 chạm lại | |
| chot5-14-11 | 63afdceb | 7/7 PASS, 0 chạm lại | |
| chot6-14-11 | 63afdceb | 7/7 PASS, 0 chạm lại | sau đó sửa lỗi `setState` → APK mới dfbfe8a3 |
| final1-14-11 | dfbfe8a3 | 2 PASS, 5 FAIL | mã đăng nhập cũ còn trong ô (Ghi nhớ mã số), MSSV gõ không ăn → ứng dụng đăng nhập tài khoản giảng viên; runner phát hiện đúng. Sửa runner: đọc lại ô đăng nhập, gõ lại tối đa 3 lần |
| final2-14-11 | dfbfe8a3 | 7/7 PASS | |
| final3-14-11 | dfbfe8a3 | 7/7 PASS | |
| **bc1-14-11** | dfbfe8a3 | **7/7 PASS**, 0 chạm lại | 3 lượt cuối sau khi runner ổn định; ảnh báo cáo |
| **bc2-14-11** | dfbfe8a3 | **7/7 PASS**, 0 chạm lại | |
| **bc3-14-11** | dfbfe8a3 | **7/7 PASS**, 0 chạm lại | |

Thời gian mở màn: `docs/BAO_CAO_TIEN_DO_LAN_2.md` mục 6.2 (cận trên, độ phân giải khoảng 2,3 giây do mỗi lần dump mất 2,2–2,4 giây).

## 10. Trường hợp kiểm thử mới ngày 14/11 (sau khi chạy máy ảo)

| Mã | Mô tả | Mong đợi | Thực tế | Tệp và test |
|---|---|---|---|---|
| DB-08 | Sinh viên chưa có bài nào được chấm | NO_DATA ("Chưa có điểm"), không phải SAFE; điểm cần vẫn là ngưỡng qua | Đạt | `GradeForecastServiceTest`, `TeacherForecastTest.studentWithoutAnyGradeNeedsThePassMarkEverywhere` |
| DB-09 | Ứng dụng: lớp chưa chấm bài nào | "Chưa có điểm (n)", câu giới hạn, không có "An toàn", 384 dp | Đạt | `test/class_forecast_test.dart` |
| GPA-10 | Mục tiêu xếp loại | "cần x / 4" chỉ khi khả thi, x ≤ 4; không khả thi thì không ghi số; có "Xếp loại dự kiến: …" | Đạt | `test/portal_test.dart` "14/11: target rows…" |
| GN-01 | Tổng quan tối đa 3 thẻ (việc ưu tiên gộp một thẻ) | ≤ 3 thẻ ngoài cùng | Đạt | `test/gon_mode_test.dart` "cảnh báo cao nhất…" |
| GN-02 | Cần hỗ trợ ghi tên học phần đầy đủ | không có tên ngắn LMS | Đạt | `test/gon_mode_test.dart` "danh sách MSSV…" |
| DN-01 | "Chế độ demo" chỉ hiện khi máy chủ xác nhận dữ liệu demo | ẩn khi /health không trả lời hoặc trả real | Đạt | `test/login_test.dart` |
| TK-12 | Chính sách mật khẩu thử local (`DEMO_PASSWORD_POLICY=local-test`) | chỉ khi DEMO_MODE bật; vẫn 8–128 ký tự, vẫn BCrypt | Đạt | `DemoAccountsAdminTest.localTestPolicy…` |
| TK-13 | DEMO_MODE bật nhưng chưa có bảng `app.user_accounts` | không khớp tài khoản nào, không lỗi; hai dòng trùng thì từ chối | Đạt | `JdbcUserAccountStoreTest` (2) |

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

Ứng dụng: `flutter test --coverage`, `frontend\coverage\lcov.info` (không vào repo). Đo lại 14/11 (426/426, commit abc0aed);
số trong ngoặc là lần đo 13/11. Không loại dòng nào khỏi mẫu số.

| Tệp | Dòng | Tỉ lệ |
|---|---:|---:|
| screens/gon/student_gon.dart | 358/443 | 80,8% (76,8%) |
| screens/gon/teacher_gon.dart | 422/438 | 96,3% (59,5%) — thêm `test/teacher_gon_test.dart` (7 test hành vi); lộ ra và sửa lỗi `setState` trả Future |
| screens/gon/term_section.dart | 115/117 | 98,3% |
| screens/gon/notification_bell.dart | 15/25 | 60,0% (60,0%) |
| widgets/why_level.dart | 76/79 | 96,2% |
| screens/student/grade_forecast_screen.dart | 172/206 | 83,5% |
| screens/student/portal/gpa_simulation_tab.dart | 186/195 | 95,4% |
| screens/teacher/class_forecast_section.dart | 110/112 | 98,2% |
| core/gpa_simulator.dart | 45/45 | 100,0% |
| models/learning_health.dart, teacher_support.dart, grade_forecast.dart, class_forecast.dart | 233/237 | 98,3% |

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
