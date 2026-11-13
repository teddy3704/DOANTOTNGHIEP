package com.dlu.lmsmobile.security.auth;

import java.util.Optional;

/**
 * Test accounts for the defence committee (DEMO_MODE only): rows of app.user_accounts written by
 * tools\Demo-Accounts.ps1 -Init. Only users that still exist in the LMS data, are not deleted and not
 * suspended are returned; students sign in with their MSSV (lms."user".idnumber), teachers with their LMS username.
 */
public interface UserAccountStore {
    /** @return the account when the login belongs to an active user, empty otherwise. */
    Optional<StoredAccount> findActiveByLogin(String normalizedLogin);

    record StoredAccount(long userId, String role, String passwordHash) {}
}
