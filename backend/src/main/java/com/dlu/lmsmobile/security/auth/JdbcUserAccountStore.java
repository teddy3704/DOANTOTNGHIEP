package com.dlu.lmsmobile.security.auth;

import org.springframework.jdbc.core.JdbcTemplate;

import java.util.List;
import java.util.Optional;

/**
 * Reads app.user_accounts (database\migrations\2026-11-14_user_accounts.sql). The join re-checks lms."user" at every
 * sign-in, so a user deleted or suspended after -Init can no longer sign in, and the login must still be that
 * user's MSSV (student) or LMS username (teacher).
 */
public class JdbcUserAccountStore implements UserAccountStore {
    static final String SQL = """
        SELECT a.user_id, a.role, a.password_hash
        FROM app.user_accounts a
        JOIN lms."user" u ON u.id = a.user_id
        WHERE lower(a.login) = ?
          AND u.deleted = 0 AND u.suspended = 0
          AND ((a.role = 'STUDENT' AND u.idnumber = a.login)
            OR (a.role = 'TEACHER' AND lower(u.username) = lower(a.login)))
        LIMIT 2""";
    private final JdbcTemplate jdbc;

    public JdbcUserAccountStore(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public Optional<StoredAccount> findActiveByLogin(String normalizedLogin) {
        List<StoredAccount> rows = jdbc.query(SQL, (rs, i) -> new StoredAccount(rs.getLong(1), rs.getString(2), rs.getString(3)),
            normalizedLogin);
        // A login that matches two rows is ambiguous: refuse rather than pick one.
        return rows.size() == 1 ? Optional.of(rows.get(0)) : Optional.empty();
    }
}
