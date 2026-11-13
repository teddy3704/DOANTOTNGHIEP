package com.dlu.lmsmobile.portal;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

/**
 * TINH-GON giai đoạn 1: GPA tính lại bằng chính {@link LocalTranscriptService#parse} khớp số Portal in trên
 * bảng điểm thật. Chỉ chạy khi GPA_CHECK_FILE trỏ tới tệp mong đợi NGOÀI repo
 * (cột file,credits,gpa10,gpa4; bảng điểm cùng thư mục với REAL_TRANSCRIPT_DIR). Không in dòng dữ liệu nào,
 * chỉ in "khớp k/n".
 */
@EnabledIfEnvironmentVariable(named = "GPA_CHECK_FILE", matches = ".+")
class GpaPortalCheckIT {
    @Test
    void recomputedCumulativeGpaMatchesThePortalFigures() throws Exception {
        Path expected = Path.of(System.getenv("GPA_CHECK_FILE"));
        Path dir = Path.of(System.getenv("REAL_TRANSCRIPT_DIR"));
        List<String> lines = Files.readAllLines(expected, StandardCharsets.UTF_8);
        int ok = 0, n = 0;
        for (String line : lines.subList(1, lines.size())) {
            if (line.isBlank()) continue;
            String[] c = line.split(",");
            n++;
            var cum = LocalTranscriptService.parse(Files.readAllLines(dir.resolve(c[0]), StandardCharsets.UTF_8)).cumulative();
            boolean match = cum.credits() == Integer.parseInt(c[1])
                && cum.gpa10().setScale(2, RoundingMode.HALF_UP).compareTo(new BigDecimal(c[2])) == 0
                && cum.gpa4().setScale(2, RoundingMode.HALF_UP).compareTo(new BigDecimal(c[3])) == 0;
            if (match) ok++;
        }
        System.out.println("GPA_PORTAL_CHECK khop " + ok + "/" + n);
        assertTrue(n > 0);
        assertEquals(n, ok);
    }
}
