package com.dlu.lmsmobile.tools;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;

import java.io.PrintStream;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.List;

/**
 * tools\Demo-Accounts.ps1 runs this from the backend JAR: {@code init [login,login,...] | check | revoke}.
 * Database connection from DB_URL / DB_USERNAME / DB_PASSWORD (the script copies them from .local\backend.json into
 * this process only); the shared test password from DLU_TEST_PASSWORD. Nothing secret is printed.
 */
public final class DemoAccountsCli {
    private DemoAccountsCli() {}

    /** The accounts file must be a demo-accounts-*.json file (tools\Demo-Accounts.ps1 passes .local\demo-accounts-<db>.json). */
    static java.nio.file.Path accountsFile(String[] args) {
        if (args.length < 2 || !args[1].matches("(?i).*[\\\\/]demo-accounts-[a-z0-9_]+\\.json$")) {
            throw new IllegalArgumentException("accounts file must be .../demo-accounts-<db>.json");
        }
        return java.nio.file.Path.of(args[1]);
    }

    public static void main(String[] args) {
        PrintStream out = new PrintStream(System.out, true, StandardCharsets.UTF_8);
        if (args.length < 1) {
            out.println("Dùng: init [mã,...] | check | revoke | init-file <tệp> [mã,...] | check-file <tệp> | revoke-file <tệp>");
            System.exit(DemoAccountsAdmin.EXIT_ERROR);
        }
        String url = System.getenv("DB_URL");
        if (url == null || !url.matches("^jdbc:postgresql://(?:localhost|127\\.0\\.0\\.1):[0-9]+/lms_mobile_group_real(?:_v2|_v3|_v4)?(?:\\?.*)?$")) {
            out.println("TỪ CHỐI: DB_URL phải là lms_mobile_group_real, _v2, _v3 hoặc _v4 trên máy này.");
            System.exit(DemoAccountsAdmin.EXIT_REFUSED);
        }
        SingleConnectionDataSource ds = new SingleConnectionDataSource(url, System.getenv("DB_USERNAME"),
            System.getenv("DB_PASSWORD"), true);
        int code;
        try {
            DemoAccountsAdmin admin = new DemoAccountsAdmin(new JdbcTemplate(ds), out);
            code = switch (args[0]) {
                case "init" -> admin.init(System.getenv("DEMO_MODE"), System.getenv("DLU_TEST_PASSWORD"),
                    args.length > 1 ? Arrays.stream(args[1].split(",")).map(String::trim).filter(s -> !s.isEmpty()).toList() : List.of(),
                    // DB_URL is already checked to be loopback (127.0.0.1/localhost) above.
                    "local-test".equals(System.getenv("DEMO_PASSWORD_POLICY")));
                case "init-file" -> admin.initFile(System.getenv("DEMO_MODE"), System.getenv("DLU_TEST_PASSWORD"),
                    args.length > 2 ? Arrays.stream(args[2].split(",")).map(String::trim).filter(s -> !s.isEmpty()).toList() : List.of(),
                    "local-test".equals(System.getenv("DEMO_PASSWORD_POLICY")), accountsFile(args));
                case "check-file" -> admin.checkFile(accountsFile(args), System.getenv("DLU_TEST_PASSWORD"));
                case "revoke-file" -> admin.revokeFile(accountsFile(args));
                case "check" -> admin.check();
                case "revoke" -> admin.revoke();
                default -> {
                    out.println("Dùng: init [mã,...] | check | revoke | init-file <tệp> [mã,...] | check-file <tệp> | revoke-file <tệp>");
                    yield DemoAccountsAdmin.EXIT_ERROR;
                }
            };
        } catch (RuntimeException e) {
            // Class name only: SQL error text could carry values.
            out.println("LỖI: " + e.getClass().getSimpleName() + ". Không in chi tiết.");
            code = DemoAccountsAdmin.EXIT_ERROR;
        } finally {
            ds.destroy();
        }
        System.exit(code);
    }
}
