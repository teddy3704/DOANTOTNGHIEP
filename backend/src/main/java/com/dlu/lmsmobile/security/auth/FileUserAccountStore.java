package com.dlu.lmsmobile.security.auth;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.jdbc.core.JdbcTemplate;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;
import java.util.Set;

/**
 * DEMO_MODE committee test accounts kept in a LOCAL file (outside Git) instead of app.user_accounts, for a machine that
 * has no PostgreSQL admin credential to create that table. Written by tools\Demo-Accounts.ps1 -Store File from the
 * users of the selected database. The file only maps login -> (user id, role, BCrypt hash); EVERY sign-in re-checks the
 * database with the same rules as the table store plus the role condition: the user still exists, is not deleted or
 * suspended, the login is still that user's MSSV (student) or username (teacher), and the user still has that role
 * (student enrolment / teaching a course). A bad file stops the backend at start (values withheld).
 */
public class FileUserAccountStore implements UserAccountStore {
    static final String ACTIVE_SQL = """
        SELECT count(*) FROM lms."user" u
        WHERE u.id = ? AND u.deleted = 0 AND u.suspended = 0
          AND ((? = 'STUDENT' AND u.idnumber = ?
                AND u.id IN (SELECT userid FROM derived.real_student_enrolments)
                AND u.id NOT IN (SELECT teacherid FROM derived.teacher_course_overview WHERE teacherid IS NOT NULL))
            OR (? = 'TEACHER' AND lower(u.username) = lower(?)
                AND u.id IN (SELECT teacherid FROM derived.teacher_course_overview WHERE teacherid IS NOT NULL)))""";
    private static final Set<String> ROLES = Set.of("STUDENT", "TEACHER");

    private record Entry(long userId, String login, String role, String hash) {}

    private final Map<String, Entry> byLogin = new HashMap<>();
    private final JdbcTemplate jdbc;

    public FileUserAccountStore(Path file, JdbcTemplate jdbc) {
        this.jdbc = jdbc;
        JsonNode root;
        try {
            root = new ObjectMapper().readTree(Files.readString(file));
        } catch (IOException | RuntimeException e) {
            throw new IllegalStateException("Demo accounts file is not readable JSON (path and values withheld)");
        }
        JsonNode list = root == null ? null : root.get("accounts");
        if (list == null || !list.isArray()) throw new IllegalStateException("Demo accounts file has no accounts array");
        for (JsonNode n : list) {
            long id = n.path("userId").asLong(0);
            String login = n.path("login").asText("").trim();
            String role = n.path("role").asText("");
            String hash = n.path("hash").asText("");
            if (id <= 0 || login.isEmpty() || !ROLES.contains(role) || !hash.startsWith("$2")) {
                throw new IllegalStateException("Invalid demo account entry (values withheld)");
            }
            if (byLogin.put(LocalCredentialProvider.normalize(login), new Entry(id, login, role, hash)) != null) {
                throw new IllegalStateException("Duplicate demo account login (values withheld)");
            }
        }
    }

    public int size() { return byLogin.size(); }

    @Override
    public Optional<StoredAccount> findActiveByLogin(String normalizedLogin) {
        Entry e = byLogin.get(normalizedLogin);
        if (e == null) return Optional.empty();
        Long active = jdbc.queryForObject(ACTIVE_SQL, Long.class, e.userId(), e.role(), e.login(), e.role(), e.login());
        return active != null && active == 1 ? Optional.of(new StoredAccount(e.userId(), e.role(), e.hash())) : Optional.empty();
    }
}
