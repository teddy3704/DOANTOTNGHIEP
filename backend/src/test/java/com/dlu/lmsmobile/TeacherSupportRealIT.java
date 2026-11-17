package com.dlu.lmsmobile;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.repository.TeacherRepository;
import com.dlu.lmsmobile.security.TeacherAnonymizer;
import com.dlu.lmsmobile.service.TeacherSupportService;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;

import java.time.Clock;
import java.util.*;
import java.util.regex.Pattern;

import static org.junit.jupiter.api.Assertions.*;

/**
 * TINH-GON C5 trên dữ liệu thật (cụm sao chép dùng một lần, trust, KHÔNG phải 55432), dưới quyền
 * lms_group_app. Chỉ kiểm số đếm và hình dạng, không in dòng dữ liệu nào.
 */
@EnabledIfEnvironmentVariable(named = "REAL_TEST_DB_URL", matches = "jdbc:postgresql://127\\.0\\.0\\.1:(?!55432)\\d+/lms_mobile_group_real")
class TeacherSupportRealIT {
    static SingleConnectionDataSource ds;
    static JdbcTemplate jdbc;
    static long teacher;
    static Map<String, Object> support;
    static final Pattern MSSV = Pattern.compile("^[0-9]{7}$");

    @BeforeAll
    @SuppressWarnings("unchecked")
    static void load() {
        ds = new SingleConnectionDataSource(System.getenv("REAL_TEST_DB_URL"), "postgres", "", true);
        jdbc = new JdbcTemplate(ds);
        jdbc.execute("SET ROLE lms_group_app");
        // Giảng viên có nhiều sinh viên cần theo dõi nhất ở khóa học kỳ hiện tại.
        teacher = jdbc.queryForObject("""
            SELECT m.teacherid FROM derived.teacher_student_monitoring m
            WHERE m.courseid IN (SELECT courseid FROM derived.real_courses_in_progress) AND m.risk_score >= 30
            GROUP BY m.teacherid ORDER BY count(*) DESC, m.teacherid LIMIT 1""", Long.class);
        support = new TeacherSupportService(new TeacherRepository(jdbc), DataProfile.real(), Clock.systemUTC())
            .support(teacher);
    }

    @AfterAll
    static void close() {
        if (ds != null) ds.destroy();
    }

    @SuppressWarnings("unchecked")
    static List<Map<String, Object>> students() {
        return (List<Map<String, Object>>) support.get("students");
    }

    @Test
    void everyRowIsAStudentEnrolledInACurrentTermCourseThisTeacherTeaches() {
        assertFalse(students().isEmpty());
        for (Map<String, Object> s : students()) {
            long user = ((Number) s.get("userid")).longValue(), course = ((Number) s.get("courseId")).longValue();
            assertEquals(1, jdbc.queryForObject("""
                SELECT count(*) FROM derived.teacher_course_overview o
                JOIN derived.real_courses_in_progress p ON p.courseid = o.courseid
                JOIN derived.real_student_enrolments e ON e.courseid = o.courseid AND e.userid = ?
                WHERE o.teacherid = ? AND o.courseid = ?""", Integer.class, user, teacher, course));
        }
        Set<Long> ids = new HashSet<>();
        for (Map<String, Object> s : students()) assertTrue(ids.add(((Number) s.get("userid")).longValue()), "one row per student");
    }

    @Test
    void anotherTeacherSeesNoneOfTheseStudentsInCoursesTheyDoNotTeach() {
        Long other = jdbc.queryForObject("""
            SELECT teacherid FROM derived.teacher_course_overview WHERE teacherid <> ?
              AND courseid NOT IN (SELECT courseid FROM derived.teacher_course_overview WHERE teacherid = ?)
            ORDER BY teacherid LIMIT 1""", Long.class, teacher, teacher);
        @SuppressWarnings("unchecked") List<Map<String, Object>> theirs = (List<Map<String, Object>>)
            new TeacherSupportService(new TeacherRepository(jdbc), DataProfile.real(), Clock.systemUTC()).support(other).get("students");
        Set<Long> mineCourses = new HashSet<>(jdbc.queryForList(
            "SELECT courseid FROM derived.teacher_course_overview WHERE teacherid = ?", Long.class, teacher));
        for (Map<String, Object> s : theirs) assertFalse(mineCourses.contains(((Number) s.get("courseId")).longValue()));
    }

    @Test
    void oldYearAndOtherGroupWorkNeverRaisesTheWatchScore() {
        // Rủi ro chỉ tính ở khóa học kỳ hiện tại.
        assertEquals(0, jdbc.queryForObject("""
            SELECT count(*) FROM derived.student_risk_indicator
            WHERE courseid NOT IN (SELECT courseid FROM derived.real_courses_in_progress)""", Integer.class));
        assertEquals(0, jdbc.queryForObject("""
            SELECT count(*) FROM derived.unified_tasks
            WHERE courseid NOT IN (SELECT courseid FROM derived.real_courses_in_progress)""", Integer.class));
        // Bài giới hạn cho nhóm lớp: không thành "quá hạn" với sinh viên không có bằng chứng tiếp cận.
        assertEquals(0, jdbc.queryForObject("""
            SELECT count(*) FROM derived.unified_tasks ut
            JOIN lms.course_modules cm ON cm.instance = ut.source_id AND cm.course = ut.courseid
            JOIN lms.modules m ON m.id = cm.module AND m.name = 'assign'
            WHERE ut.task_type = 'assignment' AND ut.task_status = 'overdue'
              AND cm.availability ~ '"type":"(group|grouping)"'
              AND NOT EXISTS (SELECT 1 FROM lms.assign_submission s WHERE s.assignment = ut.source_id AND s.userid = ut.userid)
            """, Integer.class));
    }

    @Test
    void responsesShowMssvOrMissingNeverNamesAndPresentationModeShowsNoMssv() {
        TeacherAnonymizer anon = new TeacherAnonymizer(DataProfile.real());
        String codes = String.valueOf(anon.codesOnly(support));
        for (Map<String, Object> s : students()) {
            @SuppressWarnings("unchecked") Map<String, Object> shown = (Map<String, Object>) anon.codesOnly(s);
            String label = String.valueOf(shown.get("fullname"));
            assertTrue(MSSV.matcher(label).matches() || TeacherAnonymizer.MISSING_CODE.equals(label), "MSSV or missing");
        }
        assertFalse(codes.contains("@"), "no e-mail");
        String aliases = String.valueOf(anon.anonymise(support));
        assertFalse(Pattern.compile("(?<![0-9])[0-9]{7}(?![0-9])").matcher(aliases).find(), "no MSSV in presentation mode");
    }
}
