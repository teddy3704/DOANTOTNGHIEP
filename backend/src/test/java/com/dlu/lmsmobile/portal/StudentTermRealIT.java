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
 * HỌC KỲ: đối chiếu bằng máy trên bảng điểm thật của hai thành viên nhóm (tệp ngoài repo) và cụm sao chép dùng một lần.
 * Mỗi học kỳ: số học phần và tổng tín chỉ nguồn Portal trong API phải bằng tệp bảng điểm. Chỉ in số tổng.
 * Bật khi có REAL_TEST_DB_URL (không phải 55432) và REAL_TRANSCRIPT_DIR.
 */
@EnabledIfEnvironmentVariable(named = "REAL_TEST_DB_URL", matches = "jdbc:postgresql://127\\.0\\.0\\.1:(?!55432)\\d+/lms_mobile_group_real")
class StudentTermRealIT {
    /** userid của tài khoản nhóm, như tools/Set-DemoPasswords.ps1. */
    static final Map<String, Long> MEMBERS = Map.of("2212472", 21721L, "2212496", 21740L);

    @Test
    @SuppressWarnings("unchecked")
    void everyTermMatchesTheTranscriptFileInCoursesAndCredits() throws Exception {
        String dir = System.getenv("REAL_TRANSCRIPT_DIR");
        assertNotNull(dir);
        SingleConnectionDataSource ds = new SingleConnectionDataSource(System.getenv("REAL_TEST_DB_URL"), "postgres", "", true);
        try {
            JdbcTemplate jdbc = new JdbcTemplate(ds);
            jdbc.execute("SET ROLE lms_group_app");
            LocalTranscriptService local = new LocalTranscriptService(DataProfile.real(), dir, jdbc, new StudentRepository(jdbc),
                null, new PortalProperties());
            StudentTermService service = new StudentTermService(local, jdbc,
                new LearningHealthService(new LearningHealthRepository(jdbc), DataProfile.real()));
            int terms = 0, ok = 0, both = 0, lmsOnly = 0, unknown = 0;
            for (var e : MEMBERS.entrySet()) {
                var parsed = LocalTranscriptService.parse(Files.readAllLines(Path.of(dir, e.getKey() + "_bangdiem.csv"), StandardCharsets.UTF_8));
                Map<String, Object> out = service.terms(e.getValue());
                assertEquals(true, out.get("complete"));
                Map<String, Map<String, Object>> byKey = new HashMap<>();
                for (Map<String, Object> t : (List<Map<String, Object>>) out.get("terms")) byKey.put((String) t.get("key"), t);
                for (PortalModels.Term t : parsed.terms()) {
                    terms++;
                    Map<String, Object> app = byKey.get(StudentTermService.portalKey(t));
                    if (app == null) continue;
                    List<Map<String, Object>> rows = (List<Map<String, Object>>) app.get("courses");
                    List<Map<String, Object>> portal = rows.stream().filter(r -> !"LMS_ONLY".equals(r.get("source"))).toList();
                    int credits = portal.stream().mapToInt(r -> r.get("credits") instanceof Integer i ? i : 0).sum();
                    int fileCredits = t.courses().stream().mapToInt(c -> c.credits() == null ? 0 : c.credits()).sum();
                    if (portal.size() == t.courses().size() && credits == fileCredits) ok++;
                }
                for (Map<String, Object> t : (List<Map<String, Object>>) out.get("terms")) {
                    for (Map<String, Object> r : (List<Map<String, Object>>) t.get("courses")) {
                        if ("BOTH".equals(r.get("source"))) both++;
                        if ("LMS_ONLY".equals(r.get("source"))) lmsOnly++;
                    }
                    if (StudentTermService.UNKNOWN.equals(t.get("key"))) unknown++;
                }
            }
            System.out.println("TERM_CHECK hoc ky khop " + ok + "/" + terms + "; dong co lop LMS " + both
                + "; chi co tren LMS " + lmsOnly + "; nhom chua xac dinh hoc ky " + unknown);
            assertEquals(terms, ok);
        } finally {
            ds.destroy();
        }
    }
}
