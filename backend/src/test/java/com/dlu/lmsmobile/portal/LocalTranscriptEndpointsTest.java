package com.dlu.lmsmobile.portal;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.repository.StudentRepository;
import com.dlu.lmsmobile.service.GradeForecastService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.jdbc.core.JdbcTemplate;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

/**
 * Owner 13/11 (mục 5): các màn Portal trên dữ liệu thật đọc từ tệp bảng điểm của chính sinh viên.
 * Mọi tệp ở đây là dữ liệu bịa trong thư mục tạm của test (mã 1234567 không phải của ai).
 */
class LocalTranscriptEndpointsTest {
    static final String HEADER = "hoc_ky,ma_hp,ten_hp,so_tc,diem_10,diem_4,diem_chu,tinh_gpa";
    static final long USER = 77L;

    @TempDir
    Path dir;

    JdbcTemplate jdbc = mock(JdbcTemplate.class);
    StudentRepository students = mock(StudentRepository.class);
    GradeForecastService forecasts = mock(GradeForecastService.class);

    LocalTranscriptService service(String code, String profile) {
        when(jdbc.queryForList(anyString(), eq(String.class), eq(USER))).thenReturn(code == null ? List.of() : List.of(code));
        return new LocalTranscriptService(new DataProfile(profile), dir.toString(), jdbc, students, forecasts, new PortalProperties());
    }

    LocalTranscriptService service() {
        return service("1234567", "real");
    }

    void write(String name, String... lines) throws Exception {
        Files.write(dir.resolve(name), List.of(lines), StandardCharsets.UTF_8);
    }

    /** Học lại sau F, học cải thiện, học kỳ hè HK3, vắng thi, môn không tính GPA, học kỳ đang học. */
    void transcript() throws Exception {
        write("1234567_bangdiem.csv", HEADER,
            "HK1 2023-2024,A1,Toán A,3,3.0,0,F,1",
            "HK1 2023-2024,B1,Lập trình B,4,8.5,4,A,1",
            "HK1 2023-2024,GDTC1,Giáo dục thể chất 1,1,9.0,4,A,0",
            "HK2 2023-2024,C1,Cơ sở dữ liệu C,3,4.5,1,D,1",
            "HK2 2023-2024,D1,Mạng D,2,0,0,VT,1",
            "HK3 2023-2024,A1,Toán A,3,7.0,3,B,1",
            "HK1 2024-2025,C1,Cơ sở dữ liệu C,3,,,,1",
            "HK1 2024-2025,E1,Đồ án E,5,,,,1");
    }

    @Test
    void summaryCountsOnlyPassedBestAttemptsAndSkipsNonGpaCourses() throws Exception {
        transcript();
        Map<String, Object> s = service().summary(USER);
        // Đạt: B1 4 tc A(4), C1 3 tc D(1), A1 học lại ở HK3 3 tc B(3). F và VT không vào; GDTC bị loại.
        // (16 + 3 + 9) / 10 = 2.80
        assertEquals(0, new BigDecimal("2.80").compareTo(new BigDecimal(String.valueOf(s.get("cumulativeGpa4")))));
        assertEquals(LocalTranscriptService.SOURCE, s.get("source"));
        assertNotNull(s.get("dataUntil"));
    }

    @SuppressWarnings("unchecked")
    @Test
    void transcriptKeepsEveryTermIncludingSummerAndMarksEachCourse() throws Exception {
        transcript();
        Map<String, Object> t = service().transcript(USER);
        List<Map<String, Object>> terms = (List<Map<String, Object>>) t.get("terms");
        assertEquals(List.of("HK1", "HK2", "HK3", "HK1"), terms.stream().map(m -> m.get("termId")).toList());
        Map<String, Object> hk1 = terms.get(0);
        List<Map<String, Object>> courses = (List<Map<String, Object>>) hk1.get("courses");
        assertEquals(false, courses.get(0).get("passed"));          // F
        assertEquals(false, courses.get(2).get("countsForGpa"));    // giáo dục thể chất
        assertEquals(false, terms.get(3).get("hasScores"));         // học kỳ đang học
    }

    @SuppressWarnings("unchecked")
    @Test
    void gpaSimulationListsInProgressCoursesWithImprovementAndLmsForecast() throws Exception {
        transcript();
        write("1234567_anhxa.csv", "ma_hp,lms_course_id", "E1,900", "xau,khong-phai-so");
        when(students.findCoursesByUserId(USER)).thenReturn(List.of(
            Map.of("courseid", 900L, "course_name", "Đồ án E (LMS)", "startdate", 1L),
            Map.of("courseid", 901L, "course_name", "Cơ sở dữ liệu C", "startdate", 2L)));
        when(forecasts.studentForecast(USER, 900L)).thenReturn(Map.of("current", 82.0));
        when(forecasts.studentForecast(USER, 901L)).thenThrow(new RuntimeException("không ghi danh"));
        Map<String, Object> sim = service().gpaSimulation(USER);
        assertEquals(10, sim.get("credits"));
        assertEquals(5, sim.get("remainingCredits"), "học cải thiện không cộng vào phần còn lại");
        List<Map<String, Object>> courses = (List<Map<String, Object>>) sim.get("courses");
        Map<String, Object> c1 = courses.stream().filter(m -> "C1".equals(m.get("code"))).findFirst().orElseThrow();
        assertEquals(true, c1.get("improvement"));
        assertEquals(0, new BigDecimal("1.00").compareTo((BigDecimal) c1.get("previousScore4")));
        Map<String, Object> e1 = courses.stream().filter(m -> "E1".equals(m.get("code"))).findFirst().orElseThrow();
        assertEquals("IN_LMS", e1.get("status"));
        assertEquals(900L, e1.get("lmsCourseId"));
        assertNotNull(e1.get("forecastLetter"));
        Map<String, Object> projection = (Map<String, Object>) sim.get("projection");
        assertNotNull(projection);
        assertEquals(1, projection.get("lmsCourses"));
        assertFalse(((List<?>) sim.get("targets")).isEmpty());
    }

    @Test
    void conductFileIsServedAndAMissingOneIsNotLinked() throws Exception {
        write("1234567_renluyen.csv", "hoc_ky,diem_ren_luyen", "HK1 2023-2024,80", "HK2 2023-2024,72.5");
        assertEquals(2, ((List<?>) service().conduct(USER).get("terms")).size());
        Files.delete(dir.resolve("1234567_renluyen.csv"));
        assertThrows(PortalNotLinkedException.class, () -> service().conduct(USER));
        write("1234567_renluyen.csv", "hoc_ky,diem_ren_luyen");
        assertThrows(PortalNotLinkedException.class, () -> service().conduct(USER), "chỉ có tiêu đề");
    }

    @Test
    void noFileNoValidCodeOrDemoProfileMeansNotLinked() throws Exception {
        assertThrows(PortalNotLinkedException.class, () -> service().summary(USER), "chưa có tệp");
        transcript();
        assertThrows(PortalNotLinkedException.class, () -> service("abc", "real").summary(USER), "mã không phải 7 chữ số");
        assertThrows(PortalNotLinkedException.class, () -> service(null, "real").transcript(USER), "không có tài khoản");
        assertThrows(PortalNotLinkedException.class, () -> service("1234567", "demo").gpaSimulation(USER), "không phải dữ liệu thật");
        assertFalse(service("1234567", "demo").active());
        write("1234567_bangdiem.csv", HEADER);
        assertThrows(PortalNotLinkedException.class, () -> service().summary(USER), "chỉ có tiêu đề");
    }

    @Test
    void malformedFilesAreReportedWithoutGuessing() throws Exception {
        write("1234567_bangdiem.csv", "hoc_ky,ma_hp,ten_hp,so_tc", "HK1,A1,Toán,3");
        var missing = assertThrows(LocalTranscriptService.FormatException.class, () -> service().summary(USER));
        assertTrue(missing.getMessage().contains("thiếu cột"));
        write("1234567_bangdiem.csv", HEADER, "HK1 2023-2024,A1,Toán,ba,7,3,B,1");
        assertThrows(LocalTranscriptService.FormatException.class, () -> service().transcript(USER));
        write("1234567_bangdiem.csv", HEADER, ",A1,Toán,3,7,3,B,1");
        var noTerm = assertThrows(LocalTranscriptService.FormatException.class, () -> service().transcript(USER));
        assertTrue(noTerm.getMessage().contains("hoc_ky"));
        write("1234567_renluyen.csv", "hoc_ky,diem", "HK1,80");
        assertThrows(LocalTranscriptService.FormatException.class, () -> service().conduct(USER));
        write("1234567_renluyen.csv", "hoc_ky,diem_ren_luyen", "HK1 2023-2024,tam");
        assertThrows(LocalTranscriptService.FormatException.class, () -> service().conduct(USER));
    }
}
