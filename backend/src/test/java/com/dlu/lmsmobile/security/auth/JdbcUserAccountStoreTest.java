package com.dlu.lmsmobile.security.auth;

import org.junit.jupiter.api.Test;
import org.springframework.jdbc.BadSqlGrammarException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;

import java.sql.SQLException;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

/** DEMO_MODE on but app.user_accounts missing: no match, no crash, other providers keep working. */
class JdbcUserAccountStoreTest {
    @Test
    @SuppressWarnings("unchecked")
    void missingTableMeansNoTestAccountAndNoError() {
        JdbcTemplate jdbc = mock(JdbcTemplate.class);
        when(jdbc.query(anyString(), any(RowMapper.class), any(Object[].class)))
            .thenThrow(new BadSqlGrammarException("q", "SELECT", new SQLException("relation does not exist")));
        assertTrue(new JdbcUserAccountStore(jdbc).findActiveByLogin("2312005").isEmpty());
        // And the provider then fails the sign-in the normal way (no exception, no success).
        assertTrue(new UserAccountProvider(new JdbcUserAccountStore(jdbc)).authenticate("2312005", "Pw-test-1x").isEmpty());
    }

    @Test
    @SuppressWarnings("unchecked")
    void twoMatchingRowsAreAmbiguousAndRefused() {
        JdbcTemplate jdbc = mock(JdbcTemplate.class);
        when(jdbc.query(anyString(), any(RowMapper.class), any(Object[].class))).thenReturn(List.of(
            new UserAccountStore.StoredAccount(1, "STUDENT", "$2a$04$x"), new UserAccountStore.StoredAccount(2, "STUDENT", "$2a$04$y")));
        assertTrue(new JdbcUserAccountStore(jdbc).findActiveByLogin("2312005").isEmpty());
    }
}
