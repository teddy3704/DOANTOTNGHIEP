package com.dlu.lmsmobile.tools;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;

import java.io.ByteArrayOutputStream;
import java.io.PrintStream;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

/** tools\Demo-Accounts.ps1 logic with a mocked database. Fake test-only passwords. */
class DemoAccountsAdminTest {
    static final String PW = "Hoidong-thu-2026x";
    JdbcTemplate jdbc;
    ByteArrayOutputStream buffer;
    DemoAccountsAdmin admin;

    @BeforeEach
    void setUp() {
        jdbc = mock(JdbcTemplate.class);
        buffer = new ByteArrayOutputStream();
        admin = new DemoAccountsAdmin(jdbc, new PrintStream(buffer, true, StandardCharsets.UTF_8), 4);
        when(jdbc.queryForObject("SELECT current_database()", String.class)).thenReturn("lms_mobile_group_real");
        when(jdbc.queryForObject("SELECT to_regclass('app.user_accounts') IS NOT NULL", Boolean.class)).thenReturn(true);
        when(jdbc.queryForList(DemoAccountsAdmin.ELIGIBLE_SQL)).thenReturn(List.of(
            Map.of("id", 205L, "login", "2312005", "role", "STUDENT"),
            Map.of("id", 201L, "login", "2212001", "role", "STUDENT"),
            Map.of("id", 102L, "login", "teacher02", "role", "TEACHER")));
    }

    String out() { return buffer.toString(StandardCharsets.UTF_8); }

    @Test
    void initRefusesWhenDemoModeIsOffAndTouchesNothing() {
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init(null, PW, List.of()));
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("off", PW, List.of()));
        assertTrue(out().contains("DEMO_MODE đang tắt"));
        verifyNoInteractions(jdbc);
    }

    @Test
    void initRefusesMissingOrWeakPasswords() {
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("on", null, List.of()));
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("on", "", List.of()));
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("on", "Ab1", List.of()));            // too short
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("on", "2312005999", List.of()));     // digits only
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("on", "chi-co-chu-thoi", List.of())); // letters only
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("on", " Khoang-trang-1", List.of()));
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("on", "a1".repeat(65), List.of()));  // 130 chars
        verifyNoInteractions(jdbc);
    }

    @Test
    void localTestPolicyAcceptsADigitsOnlyPasswordOnlyWithDemoModeOn() {
        String digits = "87654321";   // fake, test-only
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("on", digits, List.of(), false), "normal rule: letters needed");
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("off", digits, List.of(), true), "policy never bypasses DEMO_MODE");
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("on", "1234567", List.of(), true), "still 8–128 characters");
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("on", " 87654321", List.of(), true));
        verify(jdbc, never()).batchUpdate(anyString(), anyList());
        assertEquals(DemoAccountsAdmin.EXIT_OK, admin.init("on", digits, List.of("2312005"), true));
        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<Object[]>> rows = ArgumentCaptor.forClass(List.class);
        verify(jdbc).batchUpdate(eq(DemoAccountsAdmin.UPSERT_SQL), rows.capture());
        String hash = (String) rows.getValue().get(0)[2];
        assertTrue(hash.startsWith("$2") && new BCryptPasswordEncoder().matches(digits, hash), "still stored as BCrypt");
        assertFalse(out().contains(digits));
    }

    @Test
    void initRefusesDemoDevAndMissingTable() {
        when(jdbc.queryForObject("SELECT current_database()", String.class)).thenReturn("lms_mobile_group_demo");
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("on", PW, List.of()));
        when(jdbc.queryForObject("SELECT current_database()", String.class)).thenReturn("lms_mobile_group_real_v2");
        when(jdbc.queryForObject("SELECT to_regclass('app.user_accounts') IS NOT NULL", Boolean.class)).thenReturn(false);
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("on", PW, List.of()));
        assertTrue(out().contains("Apply-UserAccounts.ps1"));
        verify(jdbc, never()).batchUpdate(anyString(), anyList());
    }

    @Test
    void initAcceptsRealV4() {
        when(jdbc.queryForObject("SELECT current_database()", String.class)).thenReturn("lms_mobile_group_real_v4");
        assertEquals(DemoAccountsAdmin.EXIT_OK, admin.init("on", PW, List.of()));
    }

    @Test
    @SuppressWarnings("unchecked")
    void initStoresOneBcryptHashPerUserAndPrintsOnlyCounts() {
        assertEquals(DemoAccountsAdmin.EXIT_OK, admin.init("on", PW, List.of()));
        ArgumentCaptor<List<Object[]>> rows = ArgumentCaptor.forClass(List.class);
        verify(jdbc).batchUpdate(eq(DemoAccountsAdmin.UPSERT_SQL), rows.capture());
        assertEquals(3, rows.getValue().size());
        BCryptPasswordEncoder enc = new BCryptPasswordEncoder();
        for (Object[] r : rows.getValue()) {
            String hash = (String) r[2];
            assertTrue(hash.startsWith("$2"));
            assertNotEquals(PW, hash);
            assertTrue(enc.matches(PW, hash));
        }
        assertNotEquals(rows.getValue().get(0)[2], rows.getValue().get(1)[2], "one salt per row");
        assertTrue(out().contains("ĐÃ MỞ 3 tài khoản thử (sinh viên 2, giảng viên 1)"));
        assertFalse(out().contains(PW));
        assertFalse(out().contains("2312005"));
        assertFalse(out().contains("teacher02"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void initCanBeNarrowedToAListAndRefusesUnknownCodes() {
        assertEquals(DemoAccountsAdmin.EXIT_OK, admin.init("on", PW, List.of("2312005", "TEACHER02")));
        ArgumentCaptor<List<Object[]>> rows = ArgumentCaptor.forClass(List.class);
        verify(jdbc).batchUpdate(eq(DemoAccountsAdmin.UPSERT_SQL), rows.capture());
        assertEquals(2, rows.getValue().size());
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.init("on", PW, List.of("2312005", "9999999")));
        verify(jdbc, times(1)).batchUpdate(anyString(), anyList());
    }

    @Test
    void eligibleUsersAreActiveStudentsByUniqueMssvAndTeachersByUsername() {
        String sql = DemoAccountsAdmin.ELIGIBLE_SQL;
        assertTrue(sql.contains("u.deleted = 0 AND u.suspended = 0"));
        assertTrue(sql.contains("'^[0-9]{7}$'"));
        assertTrue(sql.contains("HAVING count(*) = 1"));
        assertTrue(sql.contains("derived.real_student_enrolments"));
        assertTrue(sql.contains("derived.teacher_course_overview"));
        assertFalse(sql.toLowerCase().contains("insert into lms"));
    }

    @Test
    void fileStoreCoversEveryEligibleUserKeepsGoodHashesAndCountsMissing(@org.junit.jupiter.api.io.TempDir java.nio.file.Path dir)
            throws Exception {
        java.nio.file.Path file = dir.resolve("demo-accounts-lms_mobile_group_real.json");
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.initFile("off", PW, List.of(), false, file));
        assertFalse(java.nio.file.Files.exists(file), "DEMO_MODE off: nothing written");
        assertEquals(DemoAccountsAdmin.EXIT_OK, admin.initFile("on", PW, List.of(), false, file));
        var first = DemoAccountsAdmin.readFile(file);
        assertEquals(3, first.size(), "every eligible user");
        BCryptPasswordEncoder enc = new BCryptPasswordEncoder();
        assertTrue(first.stream().allMatch(a -> a.hash().startsWith("$2") && enc.matches(PW, a.hash())));
        assertTrue(out().contains("tạo mới 3"));
        assertFalse(java.nio.file.Files.readString(file).contains(PW), "no plain password in the file");
        // Second run: same hashes kept (no mass re-hash); a user who is no longer eligible is dropped.
        when(jdbc.queryForList(DemoAccountsAdmin.ELIGIBLE_SQL)).thenReturn(List.of(
            Map.of("id", 205L, "login", "2312005", "role", "STUDENT"),
            Map.of("id", 102L, "login", "teacher02", "role", "TEACHER")));
        assertEquals(DemoAccountsAdmin.EXIT_OK, admin.initFile("on", PW, List.of(), false, file));
        var second = DemoAccountsAdmin.readFile(file);
        assertEquals(2, second.size());
        assertTrue(second.stream().allMatch(a -> first.stream().anyMatch(f -> f.hash().equals(a.hash()))), "hashes kept");
        assertTrue(out().contains("giữ nguyên 2, tạo mới 0, bỏ 1"));
        // Check: eligible grows by one -> one missing; password verified against every hash.
        when(jdbc.queryForList(DemoAccountsAdmin.ELIGIBLE_SQL)).thenReturn(List.of(
            Map.of("id", 205L, "login", "2312005", "role", "STUDENT"),
            Map.of("id", 201L, "login", "2212001", "role", "STUDENT"),
            Map.of("id", 102L, "login", "teacher02", "role", "TEACHER")));
        assertEquals(DemoAccountsAdmin.EXIT_OK, admin.checkFile(file, PW));
        assertTrue(out().contains("Người dùng hợp lệ trong dữ liệu: 3 (sinh viên 2, giảng viên 1)."));
        assertTrue(out().contains("Đã cấu hình tài khoản (tệp): 2 (sinh viên 1, giảng viên 1); còn thiếu 1; thừa/không còn hợp lệ 0."));
        assertTrue(out().contains("Hash khớp mật khẩu thử: 2/2."));
        assertFalse(out().contains("2312005") || out().contains("teacher02") || out().contains(PW));
        assertEquals(DemoAccountsAdmin.EXIT_OK, admin.revokeFile(file));
        assertFalse(java.nio.file.Files.exists(file));
        verify(jdbc, never()).batchUpdate(anyString(), anyList());
    }

    @Test
    void fileStoreRefusesDemoAndDevDatabases(@org.junit.jupiter.api.io.TempDir java.nio.file.Path dir) {
        when(jdbc.queryForObject("SELECT current_database()", String.class)).thenReturn("lms_mobile_group_dev");
        java.nio.file.Path file = dir.resolve("demo-accounts-x.json");
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.initFile("on", PW, List.of(), false, file));
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.checkFile(file, null));
        assertFalse(java.nio.file.Files.exists(file));
    }

    @Test
    void checkPrintsTotalsOnly() {
        when(jdbc.queryForList(DemoAccountsAdmin.CHECK_SQL)).thenReturn(List.of(
            Map.of("role", "STUDENT", "total", 2L, "active", 2L), Map.of("role", "TEACHER", "total", 1L, "active", 0L)));
        assertEquals(DemoAccountsAdmin.EXIT_OK, admin.check());
        assertTrue(out().contains("Tài khoản thử trong app.user_accounts: 3 (sinh viên 2, giảng viên 1); còn đăng nhập được: 2."));
    }

    @Test
    void revokeDeletesEveryRow() {
        when(jdbc.update("DELETE FROM app.user_accounts")).thenReturn(3);
        assertEquals(DemoAccountsAdmin.EXIT_OK, admin.revoke());
        assertTrue(out().contains("xóa 3 dòng"));
        when(jdbc.queryForObject("SELECT current_database()", String.class)).thenReturn("lms_mobile_group_dev");
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin.revoke());
        verify(jdbc, times(1)).update("DELETE FROM app.user_accounts");
    }
}
