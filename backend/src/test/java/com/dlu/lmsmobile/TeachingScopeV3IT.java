package com.dlu.lmsmobile;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.exception.ConflictException;
import com.dlu.lmsmobile.exception.ForbiddenException;
import com.dlu.lmsmobile.exception.InvalidRequestException;
import com.dlu.lmsmobile.repository.AttendanceRepository;
import com.dlu.lmsmobile.repository.SchemaFeatures;
import com.dlu.lmsmobile.repository.TeacherRepository;
import com.dlu.lmsmobile.repository.TeachingRepository;
import com.dlu.lmsmobile.service.AttendanceService;
import com.dlu.lmsmobile.service.TeacherSupportService;
import com.dlu.lmsmobile.service.TeachingClassService;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.*;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;

import java.io.File;
import java.time.Clock;
import java.time.LocalDate;
import java.util.*;

import static org.junit.jupiter.api.Assertions.*;

/**
 * 21/11 — SQL thật của "Lớp tôi dạy", "Cần hỗ trợ" theo lớp và điểm danh trên lms_mobile_group_real_v3 (cụm thử
 * 55499, KHÔNG phải 55432), dưới quyền runtime lms_group_app. Đáp án phân công lấy từ thư mục V3_EXPECTED_DIR
 * (ngoài Git): gv-*-courses.json do script Python độc lập đọc thẳng CSV gốc tạo ra. Chỉ kiểm số và tập id, không in
 * dòng dữ liệu. Buổi điểm danh do test tạo có is_test = true (dọn bằng tools\Remove-AttendanceTestData.ps1).
 */
@EnabledIfEnvironmentVariable(named = "V3_TEST_DB_URL", matches = "jdbc:postgresql://127\\.0\\.0\\.1:(?!55432)\\d+/lms_mobile_group_real_v3")
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
class TeachingScopeV3IT {
    static SingleConnectionDataSource ds;
    static JdbcTemplate jdbc;
    static TeachingRepository teaching;
    static TeachingClassService classes;
    static AttendanceService attendance;
    static AttendanceRepository attendanceRepo;
    static List<Map<String, Object>> expected = new ArrayList<>();

    @BeforeAll
    @SuppressWarnings("unchecked")
    static void load() throws Exception {
        ds = new SingleConnectionDataSource(System.getenv("V3_TEST_DB_URL"), "postgres", "", true);
        jdbc = new JdbcTemplate(ds);
        jdbc.execute("SET ROLE lms_group_app");
        SchemaFeatures f = new SchemaFeatures(jdbc);
        teaching = new TeachingRepository(jdbc, f);
        classes = new TeachingClassService(teaching, DataProfile.real());
        attendanceRepo = new AttendanceRepository(jdbc, f);
        attendance = new AttendanceService(attendanceRepo, teaching, true, Clock.system(java.time.ZoneId.of("Asia/Ho_Chi_Minh")));
        String dir = System.getenv("V3_EXPECTED_DIR");
        if (dir != null) {
            File[] files = new File(dir).listFiles((d, n) -> n.matches("gv-.+-courses\\.json"));
            if (files != null) {
                Arrays.sort(files);
                for (File file : files) expected.add(new ObjectMapper().readValue(file, Map.class));
            }
        }
    }

    @AfterAll
    static void close() {
        if (ds != null) ds.destroy();
    }

    @SuppressWarnings("unchecked")
    static List<Map<String, Object>> allClasses(long teacher, String term, String groupBy, String group) {
        List<Map<String, Object>> out = new ArrayList<>();
        for (int offset = 0; ; offset += 37) {
            Map<String, Object> page = classes.classes(teacher, term, null, groupBy, group, offset, 37);
            List<Map<String, Object>> items = (List<Map<String, Object>>) page.get("items");
            out.addAll(items);
            if (offset + 37 >= ((Number) page.get("total")).intValue()) return out;
        }
    }

    /** 21/11 (b): MSSV của roster theo đúng một quy tắc; không đoán từ mẫu khác. */
    @Test
    @Order(0)
    void rosterStudentCodeFollowsTheVerifiedRuleOnly() {
        assertEquals("9990001", jdbc.queryForObject("SELECT derived.student_code_of(NULL, '9990001')", String.class));
        assertEquals("9990001",
            jdbc.queryForObject("SELECT derived.student_code_of('', '9990001@dlu.edu.vn')", String.class));
        assertEquals("9990002", jdbc.queryForObject("SELECT derived.student_code_of(' 9990002 ', 'x')", String.class));
        assertNull(jdbc.queryForObject("SELECT derived.student_code_of(NULL, 'sv9990001')", String.class));
        assertNull(jdbc.queryForObject("SELECT derived.student_code_of(NULL, 'nguyenvana')", String.class));
        // Không còn ai có tên đăng nhập là MSSV (hoặc MSSV@dlu.edu.vn) mà bị thiếu MSSV trên danh sách lớp.
        Integer missed = jdbc.queryForObject("""
            SELECT count(*) FROM derived.class_roster
            WHERE student_code IS NULL AND (username ~ '^\\d{7}$' OR lower(username) ~ '^\\d{7}@dlu\\.edu\\.vn$')""",
            Integer.class);
        assertEquals(0, missed);
    }

    @Test
    @Order(1)
    @SuppressWarnings("unchecked")
    void apiClassSetEqualsTheIndependentCsvAnswerForEveryAcceptanceTeacher() {
        Assumptions.assumeFalse(expected.isEmpty(), "V3_EXPECTED_DIR không có gv-*-courses.json");
        for (Map<String, Object> e : expected) {
            long teacher = ((Number) e.get("user_id")).longValue();
            Set<Long> want = new TreeSet<>();
            for (Object o : (List<Object>) e.get("course_ids")) want.add(((Number) o).longValue());
            // 01/12: "Lớp tôi dạy" chỉ gồm lớp có trong CSDL LMS (DAY_DU) → đáp án = CSV ∩ lớp có trong CSDL.
            want.retainAll(jdbc.queryForList(
                "SELECT courseid FROM derived.teaching_courses WHERE data_scope = 'DAY_DU'", Long.class));
            List<Map<String, Object>> got = allClasses(teacher, null, "term", null);
            Set<Long> ids = new TreeSet<>();
            for (Map<String, Object> c : got) ids.add(((Number) c.get("courseId")).longValue());
            assertEquals(got.size(), ids.size(), "phân trang không được trùng lớp");
            assertEquals(want, ids, "tập lớp API = tập lớp từ CSV gốc có trong CSDL");
            Map<String, Object> summary = classes.summary(teacher, null, null, "term");
            Map<String, Object> totals = (Map<String, Object>) summary.get("totals");
            assertEquals(want.size(), ((Number) totals.get("classes")).intValue());
            List<Map<String, Object>> groups = (List<Map<String, Object>>) summary.get("groups");
            assertEquals(want.size(), groups.stream().mapToInt(g -> ((Number) g.get("classes")).intValue()).sum());
            long enrol = got.stream().mapToLong(c -> ((Number) c.get("studentCount")).longValue()).sum();
            assertEquals(enrol, ((Number) totals.get("enrolments")).longValue(), "tổng lượt ghi danh = tổng của mọi lớp");
            assertTrue(((Number) totals.get("uniqueStudents")).longValue() <= enrol);
            // Lọc học kỳ: tổng các học kỳ = tổng lớp; mỗi lớp trong đúng một nhóm.
            int byTerms = 0;
            for (Map<String, Object> t : (List<Map<String, Object>>) summary.get("terms")) {
                int n = allClasses(teacher, (String) t.get("key"), "term", null).size();
                assertEquals(((Number) t.get("classes")).intValue(), n);
                byTerms += n;
            }
            assertEquals(want.size(), byTerms);
            // Nhóm theo môn: cùng tổng.
            Map<String, Object> bySubject = classes.summary(teacher, null, null, "subject");
            assertEquals(want.size(), ((List<Map<String, Object>>) bySubject.get("groups")).stream()
                .mapToInt(g -> ((Number) g.get("classes")).intValue()).sum());
        }
    }

    @Test
    @Order(2)
    void aClassOfAnotherTeacherIsDeniedAndCoTeachingIsKept() {
        Long teacher = jdbc.queryForObject("SELECT teacherid FROM derived.teaching_assignments GROUP BY 1 ORDER BY count(*) DESC, 1 LIMIT 1", Long.class);
        Long other = jdbc.queryForObject("""
            SELECT courseid FROM derived.teaching_courses WHERE courseid NOT IN
              (SELECT courseid FROM derived.teaching_assignments WHERE teacherid = ?) ORDER BY courseid LIMIT 1""", Long.class, teacher);
        assertFalse(teaching.teaches(teacher, other));
        assertThrows(ForbiddenException.class, () -> classes.students(teacher, other, null, null, null, 0, 10, false));
        assertThrows(ForbiddenException.class, () -> attendance.classAttendance(teacher, other));
        List<Map<String, Object>> co = jdbc.queryForList("""
            SELECT courseid, min(teacherid) AS a, max(teacherid) AS b FROM derived.teaching_assignments
            WHERE courseid IN (SELECT courseid FROM derived.teaching_courses WHERE data_scope = 'DAY_DU')
            GROUP BY courseid HAVING count(*) >= 2 ORDER BY courseid LIMIT 1""");
        assertFalse(co.isEmpty(), "bản xuất có lớp đồng giảng");
        long c = ((Number) co.get(0).get("courseid")).longValue();
        assertTrue(teaching.teaches(((Number) co.get(0).get("a")).longValue(), c));
        assertTrue(teaching.teaches(((Number) co.get(0).get("b")).longValue(), c));
        assertTrue(((Number) teaching.oneClass(((Number) co.get(0).get("a")).longValue(), c).get("co_teachers")).longValue() >= 1);
    }

    @Test
    @Order(3)
    @SuppressWarnings("unchecked")
    void rosterPagesAreCompleteWithoutDuplicatesAndGroupsAddUp() {
        // Lớp có sinh viên ghi danh bằng nhiều phương thức (nếu có), nếu không thì lớp lớn nhất.
        List<Map<String, Object>> pick = jdbc.queryForList("""
            SELECT a.teacherid, r.courseid FROM realimport.scope_roster r JOIN derived.teaching_assignments a ON a.courseid = r.courseid
            WHERE r.courseid IN (SELECT courseid FROM derived.teaching_courses WHERE data_scope = 'DAY_DU')
            ORDER BY (r.enrolment_rows > 1) DESC, r.courseid LIMIT 1""");
        long teacher = ((Number) pick.get(0).get("teacherid")).longValue();
        long course = ((Number) pick.get(0).get("courseid")).longValue();
        long distinct = jdbc.queryForObject("SELECT count(DISTINCT userid) FROM derived.class_roster WHERE courseid = ?", Long.class, course);
        long rows = jdbc.queryForObject("SELECT count(*) FROM derived.class_roster WHERE courseid = ?", Long.class, course);
        assertEquals(distinct, rows, "mỗi sinh viên một dòng dù có nhiều phương thức ghi danh");
        Set<Long> seen = new HashSet<>();
        long classTotal = -1;
        for (int offset = 0; ; offset += 13) {
            Map<String, Object> page = classes.students(teacher, course, null, "cohort", null, offset, 13, false);
            classTotal = ((Number) page.get("classTotal")).longValue();
            for (Map<String, Object> s : (List<Map<String, Object>>) page.get("items")) {
                assertTrue(seen.add(((Number) s.get("userId")).longValue()), "trùng sinh viên giữa các trang");
            }
            List<Map<String, Object>> groups = (List<Map<String, Object>>) page.get("groups");
            assertEquals(classTotal, groups.stream().mapToLong(g -> ((Number) g.get("students")).longValue()).sum());
            if (offset + 13 >= ((Number) page.get("total")).longValue()) break;
        }
        assertEquals(distinct, seen.size());
        assertEquals(distinct, classTotal);
        Map<String, Object> cls = teaching.oneClass(teacher, course);
        assertEquals(distinct, ((Number) cls.get("student_count")).longValue(), "số trên danh sách lớp = số trong roster");
    }

    @Test
    @Order(4)
    @SuppressWarnings("unchecked")
    void supportFilteredByACourseUsesThatCoursesLevelOnRealData() {
        TeacherSupportService support = new TeacherSupportService(new TeacherRepository(jdbc), DataProfile.real(), Clock.systemUTC());
        List<Long> teachers = jdbc.queryForList("""
            SELECT DISTINCT m.teacherid FROM derived.teacher_student_monitoring m
            WHERE m.courseid IN (SELECT courseid FROM derived.real_courses_in_progress) ORDER BY 1 LIMIT 8""", Long.class);
        boolean mixed = false;
        for (Long t : teachers) {
            Map<String, Object> all = support.support(t, null, null, null, false, 0, null);
            for (Map<String, Object> s : (List<Map<String, Object>>) all.get("students")) {
                List<Map<String, Object>> per = (List<Map<String, Object>>) s.get("courseDetails");
                if (per.size() < 2) continue;
                for (Map<String, Object> d : per) {
                    long c = ((Number) d.get("courseId")).longValue();
                    Map<String, Object> one = support.support(t, c, null, null, false, 0, null);
                    Map<String, Object> row = ((List<Map<String, Object>>) one.get("students")).stream()
                        .filter(x -> x.get("userid").equals(s.get("userid"))).findFirst().orElseThrow();
                    assertEquals(d.get("level"), row.get("level"));
                    assertEquals(d.get("score"), row.get("score"));
                    assertEquals(c, ((Number) row.get("courseId")).longValue());
                    if (!Objects.equals(d.get("level"), s.get("level"))) mixed = true;
                }
            }
        }
        System.out.println("[V3IT] real data has a student with different levels in two classes: " + mixed);
    }

    @Test
    @Order(5)
    @SuppressWarnings("unchecked")
    void appAttendanceLifecycleUnderTheRuntimeRole() {
        List<Map<String, Object>> pick = jdbc.queryForList("""
            SELECT a.teacherid, a.courseid FROM derived.teaching_assignments a
            JOIN derived.teaching_courses c ON c.courseid = a.courseid AND c.data_scope = 'DAY_DU'
            WHERE (SELECT count(*) FROM derived.class_roster r WHERE r.courseid = a.courseid) BETWEEN 5 AND 200
            ORDER BY a.courseid LIMIT 1""");
        long teacher = ((Number) pick.get(0).get("teacherid")).longValue();
        long course = ((Number) pick.get(0).get("courseid")).longValue();
        long roster = jdbc.queryForObject("SELECT count(*) FROM derived.class_roster WHERE courseid = ?", Long.class, course);
        String rid = UUID.randomUUID().toString();
        String today = LocalDate.now(java.time.ZoneId.of("Asia/Ho_Chi_Minh")).toString();
        Map<String, Object> created = attendance.create(teacher, course, new AttendanceService.Create(rid, "IT", today, "07:30"));
        long session = ((Number) created.get("sessionId")).longValue();
        assertEquals(roster, ((Number) created.get("roster")).longValue());
        assertEquals(true, created.get("isTest"));
        // Retry cùng requestId: không tạo buổi thứ hai.
        Map<String, Object> again = attendance.create(teacher, course, new AttendanceService.Create(rid, "IT", today, "07:30"));
        assertEquals(session, ((Number) again.get("sessionId")).longValue());
        assertEquals(true, again.get("replayed"));
        // Mặc định Chưa ghi nhận.
        Map<String, Object> view = attendance.session(teacher, session, null, null, 0, 100, false);
        assertEquals(roster, ((Number) ((Map<String, Object>) view.get("counts")).get("unmarked")).longValue());
        List<Map<String, Object>> items = (List<Map<String, Object>>) view.get("items");
        List<AttendanceService.Mark> marks = new ArrayList<>();
        String[] st = {"PRESENT", "LATE", "EXCUSED", "ABSENT"};
        for (int i = 0; i < 4; i++) marks.add(new AttendanceService.Mark(((Number) items.get(i).get("userId")).longValue(), st[i]));
        String saveId = UUID.randomUUID().toString();
        Map<String, Object> saved = attendance.save(teacher, session, new AttendanceService.Save(saveId, 1, marks, null));
        assertEquals(4, saved.get("changed"));
        assertEquals(2, ((Map<String, Object>) saved.get("session")).get("version"));
        // Retry đúng lệnh vừa lưu: trả lại kết quả, không tăng version.
        Map<String, Object> replay = attendance.save(teacher, session, new AttendanceService.Save(saveId, 1, marks, null));
        assertEquals(true, replay.get("replayed"));
        assertEquals(2, ((Map<String, Object>) replay.get("session")).get("version"));
        // Thiết bị khác còn giữ version 1: xung đột.
        ConflictException conflict = assertThrows(ConflictException.class, () -> attendance.save(teacher, session,
            new AttendanceService.Save(UUID.randomUUID().toString(), 1, marks.subList(0, 1), null)));
        assertEquals("VERSION_CONFLICT", conflict.code());
        // Sinh viên ngoài buổi.
        assertThrows(InvalidRequestException.class, () -> attendance.save(teacher, session,
            new AttendanceService.Save(UUID.randomUUID().toString(), 2, List.of(new AttendanceService.Mark(-1L, "PRESENT")), null)));
        // Chốt khi còn chưa ghi nhận: phải xác nhận có chủ ý.
        ConflictException unmarked = assertThrows(ConflictException.class, () -> attendance.finalizeSession(teacher, session,
            new AttendanceService.Finalize(UUID.randomUUID().toString(), 2, false)));
        assertEquals("UNMARKED_REMAINING", unmarked.code());
        assertEquals(roster - 4, ((Number) unmarked.details().get("unmarked")).longValue());
        attendance.finalizeSession(teacher, session, new AttendanceService.Finalize(UUID.randomUUID().toString(), 2, true));
        // Chưa ghi nhận KHÔNG thành vắng.
        Map<String, Object> after = attendance.session(teacher, session, null, "UNMARKED", 0, 10, false);
        assertEquals(roster - 4, ((Number) after.get("total")).longValue());
        // Sửa sau chốt: cần lý do, có nhật ký trước/sau.
        AttendanceService.Mark fix = new AttendanceService.Mark(marks.get(3).userId(), "EXCUSED");
        assertThrows(InvalidRequestException.class, () -> attendance.save(teacher, session,
            new AttendanceService.Save(UUID.randomUUID().toString(), 3, List.of(fix), null)));
        attendance.save(teacher, session, new AttendanceService.Save(UUID.randomUUID().toString(), 3, List.of(fix), "Có giấy phép"));
        List<Map<String, Object>> audit = attendance.audit(teacher, session);
        assertEquals("EDIT_FINAL", audit.get(0).get("action"));
        assertEquals("Có giấy phép", audit.get(0).get("reason"));
        Map<String, Object> change = ((List<Map<String, Object>>) audit.get(0).get("changes")).get(0);
        assertEquals("ABSENT", change.get("before"));
        assertEquals("EXCUSED", change.get("after"));
        // Thống kê lớp: 1 buổi tính, P1 L1 E2 A0 → tỷ lệ 100% trên mẫu 2.
        Map<String, Object> overview = attendance.classAttendance(teacher, course);
        Map<String, Object> stats = (Map<String, Object>) ((Map<String, Object>) overview.get("app")).get("stats");
        assertTrue(((Number) stats.get("countedSessions")).longValue() >= 1);
        // Sinh viên: chỉ thấy buổi đã chốt của mình.
        Map<String, Object> mine = attendance.student(marks.get(0).userId());
        assertTrue(((List<Map<String, Object>>) mine.get("courses")).stream().anyMatch(c ->
            ((Number) c.get("courseId")).longValue() == course));
        // Hủy: không tính thống kê nữa.
        long before = ((Number) stats.get("countedSessions")).longValue();
        attendance.cancel(teacher, session, new AttendanceService.Cancel(UUID.randomUUID().toString(), 4, "Nghiệm thu"));
        Map<String, Object> s2 = (Map<String, Object>) ((Map<String, Object>) attendance.classAttendance(teacher, course).get("app")).get("stats");
        assertEquals(before - 1, ((Number) s2.get("countedSessions")).longValue());
        // Một giảng viên khác không đọc/ghi được buổi này.
        Long stranger = jdbc.queryForObject("""
            SELECT teacherid FROM derived.teaching_assignments WHERE teacherid NOT IN
              (SELECT teacherid FROM derived.teaching_assignments WHERE courseid = ?) ORDER BY 1 LIMIT 1""", Long.class, course);
        assertThrows(ForbiddenException.class, () -> attendance.session(stranger, session, null, null, 0, 10, false));
        assertThrows(ForbiddenException.class, () -> attendance.save(stranger, session,
            new AttendanceService.Save(UUID.randomUUID().toString(), 5, List.of(fix), "x")));
        // Dữ liệu thử không lộ sang chế độ thật.
        AttendanceService real = new AttendanceService(attendanceRepo, teaching, false, Clock.systemUTC());
        Map<String, Object> realView = real.classAttendance(teacher, course);
        assertTrue(((List<?>) ((Map<String, Object>) realView.get("app")).get("sessions")).stream()
            .noneMatch(x -> ((Number) ((Map<?, ?>) x).get("sessionId")).longValue() == session));
    }

    /**
     * 23/11 (C6): two devices of the same teacher. A changes student X at version 1 (not saved); B saves X
     * (version 2); A then loads a page and sees version 2; A saves its old change. The server must not
     * overwrite B: a merge save checks each student against what A saw.
     */
    @Test
    @Order(6)
    @SuppressWarnings("unchecked")
    void twoDevicesNeverOverwriteEachOtherSilently() {
        List<Map<String, Object>> pick = jdbc.queryForList("""
            SELECT a.teacherid, a.courseid FROM derived.teaching_assignments a
            JOIN derived.teaching_courses c ON c.courseid = a.courseid AND c.data_scope = 'DAY_DU'
            WHERE (SELECT count(*) FROM derived.class_roster r WHERE r.courseid = a.courseid) BETWEEN 5 AND 200
            ORDER BY a.courseid LIMIT 1""");
        long teacher = ((Number) pick.get(0).get("teacherid")).longValue();
        long course = ((Number) pick.get(0).get("courseid")).longValue();
        String today = LocalDate.now(java.time.ZoneId.of("Asia/Ho_Chi_Minh")).toString();
        long session = ((Number) attendance.create(teacher, course,
            new AttendanceService.Create(UUID.randomUUID().toString(), "IT hai thiết bị", today, "09:30"))
            .get("sessionId")).longValue();
        List<Map<String, Object>> items = (List<Map<String, Object>>)
            attendance.session(teacher, session, null, null, 0, 10, false).get("items");
        long x = ((Number) items.get(0).get("userId")).longValue();
        long y = ((Number) items.get(1).get("userId")).longValue();

        // B saves X = ABSENT at version 1 → version 2.
        attendance.save(teacher, session, new AttendanceService.Save(UUID.randomUUID().toString(), 1,
            List.of(new AttendanceService.Mark(x, "ABSENT", "UNMARKED")), null, true));
        // A still holds version 1 with X = PRESENT (saw UNMARKED) and Y = LATE.
        List<AttendanceService.Mark> aMarks = List.of(
            new AttendanceService.Mark(x, "PRESENT", "UNMARKED"),
            new AttendanceService.Mark(y, "LATE", "UNMARKED"));
        // Plain save with the old version: whole-session conflict (as before).
        assertEquals("VERSION_CONFLICT", assertThrows(ConflictException.class, () -> attendance.save(teacher, session,
            new AttendanceService.Save(UUID.randomUUID().toString(), 1, aMarks, null))).code());
        // Merge save: X was changed elsewhere → MARK_CONFLICT naming X only; nothing written.
        ConflictException c = assertThrows(ConflictException.class, () -> attendance.save(teacher, session,
            new AttendanceService.Save(UUID.randomUUID().toString(), 1, aMarks, null, true)));
        assertEquals("MARK_CONFLICT", c.code());
        List<Map<String, Object>> conflicts = (List<Map<String, Object>>) c.details().get("conflicts");
        assertEquals(1, conflicts.size());
        assertEquals(x, ((Number) conflicts.get(0).get("userId")).longValue());
        assertEquals("ABSENT", conflicts.get(0).get("current"));
        assertEquals("PRESENT", conflicts.get(0).get("mine"));
        Map<Long, String> now = attendanceRepo.statuses(session, List.of(x, y));
        assertEquals("ABSENT", now.get(x), "B's value kept");
        assertNull(now.get(y), "nothing of A written while unresolved");

        // A decides: keep B's X, save only Y → merged without touching X.
        Map<String, Object> merged = attendance.save(teacher, session, new AttendanceService.Save(
            UUID.randomUUID().toString(), 1, List.of(aMarks.get(1)), null, true));
        assertEquals(1, merged.get("changed"));
        assertEquals(3, ((Map<String, Object>) merged.get("session")).get("version"));
        now = attendanceRepo.statuses(session, List.of(x, y));
        assertEquals("ABSENT", now.get(x));
        assertEquals("LATE", now.get(y));

        // Or A decides to use its own value for X, knowing B's (expected = what B saved): applied.
        attendance.save(teacher, session, new AttendanceService.Save(UUID.randomUUID().toString(), 3,
            List.of(new AttendanceService.Mark(x, "PRESENT", "ABSENT")), null, true));
        assertEquals("PRESENT", attendanceRepo.statuses(session, List.of(x)).get(x));
        // Audit keeps every step with before/after.
        assertTrue(attendance.audit(teacher, session).size() >= 4);
        attendance.cancel(teacher, session, new AttendanceService.Cancel(UUID.randomUUID().toString(), 4, "Nghiệm thu IT"));
    }

    /** 23/11 (E): on real data every class of a teacher lands in exactly one group; denominators are consistent. */
    @Test
    @Order(8)
    @SuppressWarnings("unchecked")
    void classComparisonCoversEveryClassOnceWithConsistentDenominators() {
        Long teacher = jdbc.queryForObject("""
            SELECT teacherid FROM derived.teaching_assignments GROUP BY teacherid ORDER BY count(*) DESC LIMIT 1""", Long.class);
        Map<String, Object> out = classes.comparison(teacher, "all", null);
        List<Map<String, Object>> rows = new ArrayList<>();
        for (String k : List.of("comparable", "lowCoverage", "noData")) rows.addAll((List<Map<String, Object>>) out.get(k));
        long assigned = jdbc.queryForObject("""
            SELECT count(DISTINCT a.courseid) FROM derived.teaching_assignments a
            JOIN derived.teaching_courses c ON c.courseid = a.courseid AND c.data_scope = 'DAY_DU' WHERE a.teacherid = ?""",
            Long.class, teacher);
        assertEquals(assigned, rows.size());
        assertEquals(assigned, rows.stream().map(r -> r.get("courseId")).distinct().count());
        for (Map<String, Object> r : rows) {
            assertTrue(((Number) r.get("withProgress")).longValue() <= ((Number) r.get("roster")).longValue(), "numerator ≤ roster");
        }
        for (Map<String, Object> r : (List<Map<String, Object>>) out.get("comparable")) {
            assertTrue(((Number) r.get("coverage")).doubleValue() >= 50.0);
            double avg = ((Number) r.get("averageProgress")).doubleValue();
            assertTrue(avg >= 0 && avg <= 100);
        }
        assertNotNull(out.get("dataAsOf"), "the export date is known");
    }

    /**
     * 23/11 (D3, C5) under the runtime role: a personal item survives "generate" (replacePlanned), the same
     * task twice on one day is refused by the unique index, and a focus session with the same start is one row.
     * Rows written here are removed at the end (owner-scoped deletes the app role is granted).
     */
    @Test
    @Order(7)
    void personalPlanItemsAndFocusSessionsUnderTheRuntimeRole() {
        com.dlu.lmsmobile.repository.StudyPlanRepository plans =
            new com.dlu.lmsmobile.repository.StudyPlanRepository(jdbc, new SchemaFeatures(jdbc));
        com.dlu.lmsmobile.repository.StudySessionRepository sessions =
            new com.dlu.lmsmobile.repository.StudySessionRepository(jdbc);
        assertTrue(plans.supportsPersonalItems(), "migration 2026-11-23 applied on v3");
        long user = jdbc.queryForObject("SELECT min(userid) FROM derived.class_roster", Long.class);
        LocalDate day = LocalDate.now(java.time.ZoneId.of("Asia/Ho_Chi_Minh")).plusDays(1);
        List<Long> made = new ArrayList<>();
        java.time.Instant start = java.time.Instant.now().minusSeconds(3600).truncatedTo(java.time.temporal.ChronoUnit.SECONDS);
        try {
            long mine = plans.insertManual(user,
                new com.dlu.lmsmobile.repository.StudyPlanRepository.NewItem(null, day, "assign", 987654321L, "IT việc", 30), "ghi chú");
            made.add(mine);
            assertThrows(org.springframework.dao.DuplicateKeyException.class, () -> plans.insertManual(user,
                new com.dlu.lmsmobile.repository.StudyPlanRepository.NewItem(null, day, "assign", 987654321L, "IT việc", 30), null));
            // Generate replaces open automatic items only.
            plans.replacePlanned(user, day, List.of(
                new com.dlu.lmsmobile.repository.StudyPlanRepository.NewItem(null, day, "quiz", 1L, "IT tự động", 20)));
            List<Map<String, Object>> rows = plans.findRange(user, day, day);
            rows.forEach(r -> made.add(((Number) r.get("id")).longValue()));
            assertTrue(rows.stream().anyMatch(r -> ((Number) r.get("id")).longValue() == mine && "manual".equals(r.get("origin"))));
            plans.replacePlanned(user, day, List.of());
            assertEquals(1, plans.findRange(user, day, day).size(), "second generate removed only the automatic item");
            assertEquals(1, plans.updateManual(user, mine, day.plusDays(1), 45, "IT việc", null));
            assertEquals(1, plans.deleteManual(user, mine));

            long first = sessions.insert(user, null, null, start, start.plusSeconds(1500), 25);
            assertThrows(org.springframework.dao.DuplicateKeyException.class,
                () -> sessions.insert(user, null, null, start, start.plusSeconds(1500), 25));
            assertEquals(first, ((Number) sessions.findByStart(user, start).orElseThrow().get("id")).longValue());
        } finally {
            for (Long id : made) jdbc.update("DELETE FROM app.study_plan_items WHERE id = ? AND user_id = ?", id, user);
            jdbc.execute("RESET ROLE");
            jdbc.update("DELETE FROM app.study_sessions WHERE user_id = ? AND started_at = ?", user, java.sql.Timestamp.from(start));
            jdbc.execute("SET ROLE lms_group_app");
        }
    }
}
