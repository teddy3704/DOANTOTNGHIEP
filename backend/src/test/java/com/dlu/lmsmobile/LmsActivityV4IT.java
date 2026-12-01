package com.dlu.lmsmobile;

import com.dlu.lmsmobile.exception.ForbiddenException;
import com.dlu.lmsmobile.exception.ResourceNotFoundException;
import com.dlu.lmsmobile.repository.InsightsRepository;
import com.dlu.lmsmobile.repository.LmsActivityRepository;
import com.dlu.lmsmobile.repository.SchemaFeatures;
import com.dlu.lmsmobile.repository.TeachingRepository;
import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.service.LmsActivityService;
import com.dlu.lmsmobile.service.TeachingClassService;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

/**
 * 27/11 — hoạt động LMS (C3), nhóm (C5) và danh sách loại trừ (C2) trên lms_mobile_group_real_v4 (cụm thử 55499), dưới
 * quyền runtime lms_group_app. Chỉ kiểm số, quyền và hình dạng; không in dòng dữ liệu.
 */
@EnabledIfEnvironmentVariable(named = "V4_TEST_DB_URL", matches = "jdbc:postgresql://127\\.0\\.0\\.1:(?!55432)\\d+/lms_mobile_group_real_v4")
class LmsActivityV4IT {
    static SingleConnectionDataSource ds;
    static JdbcTemplate jdbc;
    static LmsActivityService service;
    static TeachingClassService classes;

    @BeforeAll
    static void load() {
        ds = new SingleConnectionDataSource(System.getenv("V4_TEST_DB_URL"), "postgres", "", true);
        jdbc = new JdbcTemplate(ds);
        jdbc.execute("SET ROLE lms_group_app");
        SchemaFeatures f = new SchemaFeatures(jdbc);
        TeachingRepository teaching = new TeachingRepository(jdbc, f);
        classes = new TeachingClassService(teaching, DataProfile.real());
        service = new LmsActivityService(new LmsActivityRepository(jdbc), f, new InsightsRepository(jdbc), classes);
        assertTrue(f.moodleExt(), "real_v4 phải có moodle_ext");
    }

    @AfterAll
    static void close() {
        if (ds != null) ds.destroy();
    }

    /** (giảng viên, lớp đang học có nhật ký, sinh viên có hoạt động trong lớp đó). */
    static Map<String, Object> teacherCourseStudent() {
        return jdbc.queryForMap("""
            SELECT t.teacherid, t.courseid, a.userid
            FROM derived.teaching_assignments t
            JOIN derived.class_roster r ON r.courseid = t.courseid
            JOIN moodle_ext.student_course_activity a ON a.courseid = t.courseid AND a.userid = r.userid
            WHERE t.courseid IN (SELECT courseid FROM derived.real_courses_in_progress)
            ORDER BY t.teacherid, t.courseid, a.userid LIMIT 1
            """);
    }

    static long l(Object o) {
        return ((Number) o).longValue();
    }

    @Test
    void teacherSeesActivityAndGroupsOfOwnStudentWithAsOfAndNote() {
        Map<String, Object> k = teacherCourseStudent();
        Map<String, Object> out = service.forTeacher(l(k.get("teacherid")), l(k.get("courseid")), l(k.get("userid")));
        assertEquals(true, out.get("available"));
        assertEquals(true, out.get("hasData"));
        assertEquals("2026-11-12", out.get("asOf"), "mốc = ngày xuất dữ liệu, không phải hôm nay");
        assertEquals("Chỉ số tham khảo, không tính vào mức cảnh báo", out.get("note"));
        assertTrue(((Number) out.get("daysSinceLastAccess")).longValue() >= 0);
        assertNotNull(out.get("weekly"));
        assertNotNull(out.get("groups"));
        // 01/12: chi tiết theo ngày cùng nguồn với biểu đồ tuần → tổng sự kiện theo ngày = tổng theo tuần.
        @SuppressWarnings("unchecked") List<Map<String, Object>> daily = (List<Map<String, Object>>) out.get("daily");
        @SuppressWarnings("unchecked") List<Map<String, Object>> weekly = (List<Map<String, Object>>) out.get("weekly");
        assertFalse(daily.isEmpty(), "sinh viên có dữ liệu thì có ít nhất một ngày");
        assertEquals(weekly.stream().mapToLong(w -> l(w.get("events"))).sum(),
            daily.stream().mapToLong(d -> l(d.get("events"))).sum(), "tổng theo ngày = tổng theo tuần");
        for (Map<String, Object> d : daily) {
            assertTrue(String.valueOf(d.get("date")).compareTo("2026-11-12") <= 0, "không có ngày sau mốc dữ liệu");
            assertTrue(String.valueOf(d.get("firstAt")).compareTo(String.valueOf(d.get("lastAt"))) <= 0);
        }
    }

    @Test
    void teacherCannotReadAStudentOutsideTheClassOrAClassNotTaught() {
        Map<String, Object> k = teacherCourseStudent();
        long teacher = l(k.get("teacherid")), course = l(k.get("courseid"));
        Long outsider = jdbc.queryForObject("""
            SELECT min(a.userid) FROM moodle_ext.student_course_activity a
            WHERE NOT EXISTS (SELECT 1 FROM derived.class_roster r WHERE r.courseid = ? AND r.userid = a.userid)
            """, Long.class, course);
        assertThrows(ForbiddenException.class, () -> service.forTeacher(teacher, course, outsider));
        Long other = jdbc.queryForObject("""
            SELECT min(courseid) FROM moodle_ext.log WHERE courseid > 1
              AND courseid NOT IN (SELECT courseid FROM derived.teaching_assignments WHERE teacherid = ?)
            """, Long.class, teacher);
        assertThrows(ForbiddenException.class, () -> service.classSummary(teacher, other));
    }

    @Test
    void studentOnlyOwnEnrolledCourse() {
        Map<String, Object> k = jdbc.queryForMap("""
            SELECT a.userid, a.courseid FROM moodle_ext.student_course_activity a
            JOIN derived.student_course_progress p ON p.userid = a.userid AND p.courseid = a.courseid
            ORDER BY 1, 2 LIMIT 1
            """);
        Map<String, Object> mine = service.forStudent(l(k.get("userid")), l(k.get("courseid")));
        assertEquals(true, mine.get("hasData"));
        assertNull(mine.get("weekly"), "sinh viên không cần biểu đồ tuần");
        assertNull(mine.get("daily"), "chi tiết theo ngày chỉ cho giảng viên");
        Long notMine = jdbc.queryForObject("""
            SELECT min(courseid) FROM moodle_ext.log WHERE courseid > 1 AND courseid NOT IN
              (SELECT courseid FROM derived.student_course_progress WHERE userid = ?)
            """, Long.class, l(k.get("userid")));
        assertThrows(ResourceNotFoundException.class, () -> service.forStudent(l(k.get("userid")), notMine));
    }

    @Test
    void classSummaryCountsAddUpOnTheExclusionAwareRoster() {
        Map<String, Object> k = teacherCourseStudent();
        Map<String, Object> s = service.classSummary(l(k.get("teacherid")), l(k.get("courseid")));
        long students = l(s.get("students")), noData = l(s.get("noData")), inactive = l(s.get("inactive"));
        assertTrue(students > 0 && noData + inactive <= students);
        assertEquals(14L, l(s.get("inactiveDays")));
    }

    @Test
    void excludedAccountsAreNotInAnyRosterOrRiskView() {
        assertEquals(0L, jdbc.queryForObject("""
            SELECT count(*) FROM moodle_ext.excluded_users x JOIN derived.class_roster r ON r.userid = x.userid
            """, Long.class));
        assertEquals(0L, jdbc.queryForObject("""
            SELECT count(*) FROM moodle_ext.excluded_users x JOIN derived.student_risk_indicator s ON s.userid = x.userid
            """, Long.class));
        assertTrue(jdbc.queryForObject("SELECT count(*) FROM moodle_ext.excluded_users", Long.class) > 0);
    }

    @Test
    @SuppressWarnings("unchecked")
    void rosterCanBeGroupedByLmsGroupWhenTheCourseHasGroups() {
        Map<String, Object> k = jdbc.queryForMap("""
            SELECT t.teacherid, t.courseid FROM derived.teaching_assignments t
            WHERE t.courseid IN (SELECT courseid FROM moodle_ext.groups)
            ORDER BY 1, 2 LIMIT 1
            """);
        Map<String, Object> page = classes.students(l(k.get("teacherid")), l(k.get("courseid")), null, "lmsgroup", null, 0, 50, false);
        assertEquals("lmsgroup", page.get("groupBy"));
        assertEquals(true, page.get("lmsGroups"));
        List<Map<String, Object>> groups = (List<Map<String, Object>>) page.get("groups");
        long sum = groups.stream().mapToLong(g -> ((Number) g.get("students")).longValue()).sum();
        assertEquals(l(page.get("classTotal")), sum, "mỗi sinh viên đúng một mục (một nhóm / nhiều nhóm / chưa vào nhóm)");
    }
}
