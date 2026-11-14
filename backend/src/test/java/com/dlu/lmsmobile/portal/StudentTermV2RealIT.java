package com.dlu.lmsmobile.portal;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.repository.LearningHealthRepository;
import com.dlu.lmsmobile.repository.StudentRepository;
import com.dlu.lmsmobile.service.LearningHealthService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.*;

import static org.junit.jupiter.api.Assertions.*;

/**
 * 14/11: màn Học kỳ trên lms_mobile_group_real_v2 (có khóa của khoa khác, chỉ thông tin khóa + ghi danh), cụm sao chép
 * dùng một lần (không phải 55432). Với bảng điểm thật của hai thành viên (tệp ngoài repo): mọi học kỳ vẫn khớp số học phần
 * và tín chỉ; đếm thêm bao nhiêu học phần Portal nay có lớp trên LMS. Không mở Điểm cần đạt cho lớp khoa khác. Chỉ in số tổng.
 */
// Read-only (SELECT only). On the group cluster 55432 it must run as the runtime role: REAL_V2_TEST_DB_USER/_PASSWORD
// (tools\Test-RealV2.ps1 copies them from .local\backend.json into the process, never printed). Elsewhere: postgres + SET ROLE.
@EnabledIfEnvironmentVariable(named = "REAL_V2_TEST_DB_URL", matches = "jdbc:postgresql://127\\.0\\.0\\.1:\\d+/lms_mobile_group_real_v2")
class StudentTermV2RealIT {
    static final Map<String, Long> MEMBERS = new TreeMap<>(Map.of("2212472", 21721L, "2212496", 21740L));

    @Test
    @SuppressWarnings("unchecked")
    void termsStillMatchTheTranscriptAndOtherFacultyClassesAppear() throws Exception {
        String dir = System.getenv("REAL_TRANSCRIPT_DIR");
        assertNotNull(dir);
        String user = System.getenv("REAL_V2_TEST_DB_USER");
        String url = System.getenv("REAL_V2_TEST_DB_URL");
        if (url.contains(":55432/")) assertEquals("lms_group_app", user, "on 55432 only the runtime role, never postgres");
        SingleConnectionDataSource ds = user == null
            ? new SingleConnectionDataSource(url, "postgres", "", true)
            : new SingleConnectionDataSource(url, user, System.getenv("REAL_V2_TEST_DB_PASSWORD"), true);
        try {
            JdbcTemplate jdbc = new JdbcTemplate(ds);
            if (user == null) jdbc.execute("SET ROLE lms_group_app");
            LocalTranscriptService local = new LocalTranscriptService(DataProfile.real(), dir, jdbc, new StudentRepository(jdbc),
                null, new PortalProperties());
            StudentTermService service = new StudentTermService(local, jdbc,
                new LearningHealthService(new LearningHealthRepository(jdbc), DataProfile.real()));
            assertTrue(service.otherFacultyView());
            int allTerms = 0, allOk = 0;
            for (var e : MEMBERS.entrySet()) {
                var parsed = LocalTranscriptService.parse(Files.readAllLines(Path.of(dir, e.getKey() + "_bangdiem.csv"), StandardCharsets.UTF_8));
                Map<String, Object> out = service.terms(e.getValue());
                Map<String, Map<String, Object>> byKey = new HashMap<>();
                for (Map<String, Object> t : (List<Map<String, Object>>) out.get("terms")) byKey.put((String) t.get("key"), t);
                int terms = 0, ok = 0, portalRows = 0, bothCntt = 0, bothOther = 0, otherOnly = 0, otherOnlyOtherTerm = 0, unknown = 0;
                for (PortalModels.Term t : parsed.terms()) {
                    terms++;
                    portalRows += t.courses().size();
                    Map<String, Object> app = byKey.get(StudentTermService.portalKey(t));
                    if (app == null) continue;
                    List<Map<String, Object>> rows = (List<Map<String, Object>>) app.get("courses");
                    List<Map<String, Object>> portal = rows.stream().filter(r -> !"LMS_ONLY".equals(r.get("source"))).toList();
                    int credits = portal.stream().mapToInt(r -> r.get("credits") instanceof Integer i ? i : 0).sum();
                    int fileCredits = t.courses().stream().mapToInt(c -> c.credits() == null ? 0 : c.credits()).sum();
                    if (portal.size() == t.courses().size() && credits == fileCredits) ok++;
                }
                int otherFacultyEnrolled = service.otherFacultyCourses(e.getValue()).size();
                for (Map<String, Object> t : (List<Map<String, Object>>) out.get("terms")) {
                    for (Map<String, Object> r : (List<Map<String, Object>>) t.get("courses")) {
                        boolean noGrades = Boolean.TRUE.equals(r.get("lmsNoGrades"));
                        if (noGrades) assertNull(r.get("lmsCourseId"), "lớp khoa khác không mở Điểm cần đạt");
                        if ("BOTH".equals(r.get("source"))) { if (noGrades) bothOther++; else bothCntt++; }
                        if ("LMS_ONLY".equals(r.get("source")) && noGrades) {
                            otherOnly++;
                            // Why not merged: same code or name in ANOTHER Portal term (term guessed from the start date
                            // differs), or not in the transcript at all.
                            String code = (String) r.get("code");
                            String name = StudentTermService.nameKey((String) r.get("name"));
                            boolean elsewhere = parsed.terms().stream().flatMap(x -> x.courses().stream()).anyMatch(c ->
                                (code != null && code.equalsIgnoreCase(c.courseId())) || (!name.isEmpty() && name.equals(StudentTermService.nameKey(c.name()))));
                            if (elsewhere) otherOnlyOtherTerm++;
                        }
                    }
                    if (StudentTermService.UNKNOWN.equals(t.get("key"))) unknown++;
                }
                System.out.printf("V2_TERM_CHECK thanh_vien_%d: hoc ky khop %d/%d; hoc phan Portal %d; co lop LMS: CNTT %d + khoa khac %d;"
                        + " lop khoa khac ghi danh %d, chi tren LMS %d (trong do co trong bang diem o hoc ky khac %d); nhom chua xac dinh hoc ky %d%n",
                    allTerms == 0 ? 1 : 2, ok, terms, portalRows, bothCntt, bothOther, otherFacultyEnrolled, otherOnly, otherOnlyOtherTerm, unknown);
                allTerms += terms;
                allOk += ok;
            }
            assertEquals(allTerms, allOk);
        } finally {
            ds.destroy();
        }
    }
}
