package com.dlu.lmsmobile.tools;

import com.dlu.lmsmobile.security.auth.AuthProvider;
import com.dlu.lmsmobile.security.auth.JdbcUserAccountStore;
import com.dlu.lmsmobile.security.auth.UserAccountProvider;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;

import java.io.ByteArrayOutputStream;
import java.io.PrintStream;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Locale;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

/**
 * app.user_accounts end to end on the THROWAWAY trust-auth copy (never 55432): migration applied by hand
 * (database\migrations\2026-11-14_user_accounts.sql), runtime role lms_group_app, real SQL of
 * DemoAccountsAdmin and JdbcUserAccountStore. Logins are picked by SQL at run time and never printed;
 * the fake password is test-only. Every row is removed at the end (revoke).
 */
@EnabledIfEnvironmentVariable(named = "REAL_TEST_DB_URL", matches = "jdbc:postgresql://127\\.0\\.0\\.1:(?!55432)\\d+/lms_mobile_group_real")
class UserAccountsRealIT {
    static final String PW = "Thu-nghiem-IT-77q";
    static SingleConnectionDataSource ds;
    static JdbcTemplate jdbc;

    @BeforeAll
    static void connect() {
        ds = new SingleConnectionDataSource(System.getenv("REAL_TEST_DB_URL"), "postgres", "", true);
        jdbc = new JdbcTemplate(ds);
        jdbc.execute("SET ROLE lms_group_app");
        assertEquals(Boolean.TRUE, jdbc.queryForObject("SELECT to_regclass('app.user_accounts') IS NOT NULL", Boolean.class),
            "apply database\\migrations\\2026-11-14_user_accounts.sql on the copy first");
    }

    @AfterAll
    static void close() {
        jdbc.update("DELETE FROM app.user_accounts");
        ds.destroy();
    }

    static DemoAccountsAdmin admin(ByteArrayOutputStream buf) {
        return new DemoAccountsAdmin(jdbc, new PrintStream(buf, true, StandardCharsets.UTF_8), 4);
    }

    @Test
    void initSignInCheckRevokeOnRealRows() {
        List<Map<String, Object>> eligible = jdbc.queryForList(DemoAccountsAdmin.ELIGIBLE_SQL);
        Map<String, Object> student = eligible.stream().filter(r -> "STUDENT".equals(r.get("role"))).findFirst().orElseThrow();
        Map<String, Object> teacher = eligible.stream().filter(r -> "TEACHER".equals(r.get("role"))).findFirst().orElseThrow();
        String sv = (String) student.get("login");
        String gv = (String) teacher.get("login");

        // Off: refused, nothing written.
        ByteArrayOutputStream buf = new ByteArrayOutputStream();
        assertEquals(DemoAccountsAdmin.EXIT_REFUSED, admin(buf).init("off", PW, List.of()));
        assertEquals(0, jdbc.queryForObject("SELECT count(*) FROM app.user_accounts", Long.class));

        // On, every eligible user; run twice (idempotent upsert).
        assertEquals(DemoAccountsAdmin.EXIT_OK, admin(buf).init("on", PW, List.of()));
        assertEquals(DemoAccountsAdmin.EXIT_OK, admin(buf).init("on", PW, List.of(sv, gv)));
        long rows = jdbc.queryForObject("SELECT count(*) FROM app.user_accounts", Long.class);
        assertEquals(eligible.size(), rows);
        assertEquals(0L, jdbc.queryForObject("SELECT count(*) FROM app.user_accounts WHERE password_hash NOT LIKE '$2%'", Long.class));
        System.out.printf(Locale.ROOT, "user_accounts after init: %d rows (students %d, teachers %d)%n", rows,
            eligible.stream().filter(r -> "STUDENT".equals(r.get("role"))).count(),
            eligible.stream().filter(r -> "TEACHER".equals(r.get("role"))).count());

        AuthProvider provider = new UserAccountProvider(new JdbcUserAccountStore(jdbc));
        assertEquals(((Number) student.get("id")).longValue(), provider.authenticate(sv, PW).orElseThrow().userId());
        AuthProvider.AuthenticatedUser t = provider.authenticate(gv.toUpperCase(Locale.ROOT), PW).orElseThrow();
        assertEquals("TEACHER", t.role());
        assertTrue(provider.authenticate(sv, "Sai-mat-khau-9").isEmpty());
        assertTrue(provider.authenticate("0000000", PW).isEmpty());

        // A row whose login is no longer that user's MSSV does not sign in.
        jdbc.update("UPDATE app.user_accounts SET login = '0000001' WHERE user_id = ?", ((Number) student.get("id")).longValue());
        assertTrue(provider.authenticate("0000001", PW).isEmpty());

        ByteArrayOutputStream check = new ByteArrayOutputStream();
        assertEquals(DemoAccountsAdmin.EXIT_OK, admin(check).check());
        String text = check.toString(StandardCharsets.UTF_8) + buf.toString(StandardCharsets.UTF_8);
        assertFalse(text.contains(sv));
        assertFalse(text.contains(gv));
        assertFalse(text.contains(PW));

        assertEquals(DemoAccountsAdmin.EXIT_OK, admin(buf).revoke());
        assertEquals(0, jdbc.queryForObject("SELECT count(*) FROM app.user_accounts", Long.class));
        assertTrue(provider.authenticate(gv, PW).isEmpty());
    }
}
