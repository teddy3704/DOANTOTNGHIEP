package com.dlu.lmsmobile.security.auth;

import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;

import java.security.SecureRandom;
import java.util.HexFormat;
import java.util.Optional;
import java.util.Set;

/**
 * DEMO_MODE sign-in against app.user_accounts (BCrypt). Like {@link LocalCredentialProvider}, an unknown login
 * still runs one BCrypt comparison so both failures take about the same time. A row with an unknown role or a
 * hash that is not BCrypt never signs in.
 */
public class UserAccountProvider implements AuthProvider {
    private static final Set<String> ROLES = Set.of("STUDENT", "TEACHER");
    private final UserAccountStore store;
    private final BCryptPasswordEncoder encoder = new BCryptPasswordEncoder(LocalCredentialProvider.COST);
    private final String dummyHash;

    public UserAccountProvider(UserAccountStore store) {
        this.store = store;
        byte[] random = new byte[24];
        new SecureRandom().nextBytes(random);
        dummyHash = encoder.encode(HexFormat.of().formatHex(random));
    }

    @Override
    public Optional<AuthenticatedUser> authenticate(String login, String password) {
        Optional<UserAccountStore.StoredAccount> row = store.findActiveByLogin(LocalCredentialProvider.normalize(login));
        if (row.isEmpty() || row.get().userId() <= 0 || !ROLES.contains(row.get().role())
                || row.get().passwordHash() == null || !row.get().passwordHash().startsWith("$2")) {
            encoder.matches(password, dummyHash);
            return Optional.empty();
        }
        UserAccountStore.StoredAccount a = row.get();
        return encoder.matches(password, a.passwordHash())
            ? Optional.of(new AuthenticatedUser(a.userId(), a.role()))
            : Optional.empty();
    }
}
