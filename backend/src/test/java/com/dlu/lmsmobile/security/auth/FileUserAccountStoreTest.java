package com.dlu.lmsmobile.security.auth;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;

import java.nio.file.Files;
import java.nio.file.Path;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

/** Local accounts file (DEMO_MODE, no admin credential): every sign-in still re-checks the database. Fake values only. */
class FileUserAccountStoreTest {
    static final String PW = "Thu-file-2026q";
    static final String HASH = new BCryptPasswordEncoder(4).encode(PW);
    @TempDir Path dir;

    Path file(String accounts) throws Exception {
        Path f = dir.resolve("demo-accounts-lms_mobile_group_real.json");
        Files.writeString(f, "{\"database\":\"lms_mobile_group_real\",\"accounts\":[" + accounts + "]}");
        return f;
    }

    static String entry(long id, String login, String role, String hash) {
        return "{\"userId\":" + id + ",\"login\":\"" + login + "\",\"role\":\"" + role + "\",\"hash\":\"" + hash + "\"}";
    }

    @Test
    void activeUserSignsInWithThePasswordAndTheDatabaseIsAskedEveryTime() throws Exception {
        JdbcTemplate jdbc = mock(JdbcTemplate.class);
        when(jdbc.queryForObject(eq(FileUserAccountStore.ACTIVE_SQL), eq(Long.class), any(Object[].class))).thenReturn(1L);
        FileUserAccountStore store = new FileUserAccountStore(file(entry(205, "2399005", "STUDENT", HASH) + ","
            + entry(102, "GvTest", "TEACHER", HASH)), jdbc);
        assertEquals(2, store.size());
        UserAccountProvider provider = new UserAccountProvider(store);
        assertEquals(205, provider.authenticate("2399005", PW).orElseThrow().userId());
        assertEquals("TEACHER", provider.authenticate("gvtest", PW).orElseThrow().role());
        assertTrue(provider.authenticate("2399005", "Sai-mat-khau-1").isEmpty(), "wrong password");
        assertTrue(provider.authenticate("2399999", PW).isEmpty(), "login not in the file");
        verify(jdbc, times(3)).queryForObject(eq(FileUserAccountStore.ACTIVE_SQL), eq(Long.class), any(Object[].class));
    }

    @Test
    void deletedSuspendedOrNoLongerInTheRoleMeansNoSignIn() throws Exception {
        JdbcTemplate jdbc = mock(JdbcTemplate.class);
        when(jdbc.queryForObject(eq(FileUserAccountStore.ACTIVE_SQL), eq(Long.class), any(Object[].class))).thenReturn(0L);
        FileUserAccountStore store = new FileUserAccountStore(file(entry(205, "2399005", "STUDENT", HASH)), jdbc);
        assertTrue(new UserAccountProvider(store).authenticate("2399005", PW).isEmpty());
        assertTrue(FileUserAccountStore.ACTIVE_SQL.contains("u.deleted = 0 AND u.suspended = 0"));
        assertTrue(FileUserAccountStore.ACTIVE_SQL.contains("derived.real_student_enrolments"));
        assertTrue(FileUserAccountStore.ACTIVE_SQL.contains("derived.teacher_course_overview"));
    }

    @Test
    void badFilesStopTheBackendWithoutValues() throws Exception {
        JdbcTemplate jdbc = mock(JdbcTemplate.class);
        assertThrows(IllegalStateException.class, () -> new FileUserAccountStore(file(entry(0, "x", "STUDENT", HASH)), jdbc));
        assertThrows(IllegalStateException.class, () -> new FileUserAccountStore(file(entry(5, "x", "ADMIN", HASH)), jdbc));
        assertThrows(IllegalStateException.class, () -> new FileUserAccountStore(file(entry(5, "x", "STUDENT", "plain")), jdbc));
        assertThrows(IllegalStateException.class, () -> new FileUserAccountStore(file(entry(5, "A1", "STUDENT", HASH) + ","
            + entry(6, "a1", "STUDENT", HASH)), jdbc));
        Path broken = dir.resolve("demo-accounts-x.json");
        Files.writeString(broken, "{not json");
        IllegalStateException e = assertThrows(IllegalStateException.class, () -> new FileUserAccountStore(broken, jdbc));
        assertFalse(e.getMessage().contains(dir.toString()), "path withheld");
        verifyNoInteractions(jdbc);
    }
}
