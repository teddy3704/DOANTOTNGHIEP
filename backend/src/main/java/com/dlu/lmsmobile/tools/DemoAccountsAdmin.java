package com.dlu.lmsmobile.tools;

import com.dlu.lmsmobile.security.auth.LocalCredentialProvider;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;

import java.io.PrintStream;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Committee test accounts in app.user_accounts (tools\Demo-Accounts.ps1). Prints counts only: never a login, a
 * password, a hash or a name.
 * <ul>
 *   <li>init: refuses unless DEMO_MODE=on; one shared password from DLU_TEST_PASSWORD; every active user of the data
 *       (not deleted, not suspended): students by MSSV (7-digit, unique idnumber, enrolled as a student), teachers by
 *       LMS username (teaching at least one course). Optional login list narrows it. BCrypt cost 12, one salt per row.</li>
 *   <li>check: totals by role, and how many can still sign in.</li>
 *   <li>revoke: deletes every row of app.user_accounts.</li>
 * </ul>
 * Only on lms_mobile_group_real or lms_mobile_group_real_v2 (never demo/dev).
 */
public class DemoAccountsAdmin {
    public static final int EXIT_OK = 0;
    public static final int EXIT_REFUSED = 2;
    public static final int EXIT_ERROR = 1;
    static final Set<String> DATABASES = Set.of("lms_mobile_group_real", "lms_mobile_group_real_v2", "lms_mobile_group_real_v3", "lms_mobile_group_real_v4");

    static final String ELIGIBLE_SQL = """
        WITH teachers AS (SELECT DISTINCT teacherid AS id FROM derived.teacher_course_overview WHERE teacherid IS NOT NULL),
             unique_ids AS (SELECT idnumber FROM lms."user" WHERE deleted = 0 AND idnumber ~ '^[0-9]{7}$'
                            GROUP BY idnumber HAVING count(*) = 1)
        SELECT u.id, u.idnumber AS login, 'STUDENT' AS role
        FROM lms."user" u
        WHERE u.deleted = 0 AND u.suspended = 0 AND u.idnumber IN (SELECT idnumber FROM unique_ids)
          AND u.id IN (SELECT userid FROM derived.real_student_enrolments)
          AND u.id NOT IN (SELECT id FROM teachers)
        UNION ALL
        SELECT u.id, u.username AS login, 'TEACHER' AS role
        FROM lms."user" u
        WHERE u.deleted = 0 AND u.suspended = 0 AND coalesce(u.username, '') <> ''
          AND u.id IN (SELECT id FROM teachers)
        ORDER BY 1""";
    static final String UPSERT_SQL = """
        INSERT INTO app.user_accounts (user_id, login, password_hash, role) VALUES (?, ?, ?, ?)
        ON CONFLICT (user_id) DO UPDATE SET login = EXCLUDED.login, password_hash = EXCLUDED.password_hash,
            role = EXCLUDED.role, created_at = now()""";
    static final String CHECK_SQL = """
        SELECT a.role, count(*) AS total,
               count(*) FILTER (WHERE u.id IS NOT NULL AND u.deleted = 0 AND u.suspended = 0) AS active
        FROM app.user_accounts a LEFT JOIN lms."user" u ON u.id = a.user_id
        GROUP BY a.role ORDER BY a.role""";

    private final JdbcTemplate jdbc;
    private final PrintStream out;
    private final int bcryptCost;

    public DemoAccountsAdmin(JdbcTemplate jdbc, PrintStream out, int bcryptCost) {
        this.jdbc = jdbc;
        this.out = out;
        this.bcryptCost = bcryptCost;
    }

    public DemoAccountsAdmin(JdbcTemplate jdbc, PrintStream out) {
        this(jdbc, out, LocalCredentialProvider.COST);
    }

    /** 8–128 characters with at least one letter and one digit (an MSSV alone is not a password). */
    static boolean acceptablePassword(String p) {
        return p != null && p.length() >= 8 && p.length() <= 128 && p.chars().anyMatch(Character::isLetter)
            && p.chars().anyMatch(Character::isDigit) && p.strip().equals(p);
    }

    /**
     * Local test policy (owner 14/11, DEMO_PASSWORD_POLICY=local-test, only with DEMO_MODE=on and a loopback database,
     * which the CLI enforces): 8–128 characters, no surrounding spaces; letters not required, so a simple shared test
     * password is accepted. Hashing (BCrypt), the active-user filter and every sign-in guard stay the same.
     */
    static boolean acceptableLocalTestPassword(String p) {
        return p != null && p.length() >= 8 && p.length() <= 128 && p.strip().equals(p);
    }

    public int init(String demoMode, String password, List<String> onlyLogins) {
        return init(demoMode, password, onlyLogins, false);
    }

    public int init(String demoMode, String password, List<String> onlyLogins, boolean localTestPolicy) {
        if (!"on".equals(demoMode)) {
            out.println("TỪ CHỐI: DEMO_MODE đang tắt. Không thay đổi gì.");
            return EXIT_REFUSED;
        }
        if (password == null || password.isEmpty()) {
            out.println("TỪ CHỐI: chưa đặt biến môi trường DLU_TEST_PASSWORD. Không thay đổi gì.");
            return EXIT_REFUSED;
        }
        if (localTestPolicy ? !acceptableLocalTestPassword(password) : !acceptablePassword(password)) {
            out.println(localTestPolicy
                ? "TỪ CHỐI: DLU_TEST_PASSWORD cần 8–128 ký tự, không có khoảng trắng ở đầu/cuối."
                : "TỪ CHỐI: DLU_TEST_PASSWORD cần 8–128 ký tự, có cả chữ và số, không có khoảng trắng ở đầu/cuối.");
            return EXIT_REFUSED;
        }
        int guard = guard();
        if (guard != EXIT_OK) return guard;
        List<Map<String, Object>> rows = jdbc.queryForList(ELIGIBLE_SQL);
        if (onlyLogins != null && !onlyLogins.isEmpty()) {
            Set<String> wanted = new java.util.HashSet<>();
            for (String l : onlyLogins) if (!l.isBlank()) wanted.add(LocalCredentialProvider.normalize(l));
            rows = rows.stream().filter(r -> wanted.contains(LocalCredentialProvider.normalize((String) r.get("login")))).toList();
            if (rows.size() != wanted.size()) {
                out.printf("TỪ CHỐI: %d/%d mã trong danh sách không phải người dùng hợp lệ của dữ liệu. Không thay đổi gì.%n",
                    wanted.size() - rows.size(), wanted.size());
                return EXIT_REFUSED;
            }
        }
        if (rows.isEmpty()) {
            out.println("TỪ CHỐI: không có người dùng hợp lệ. Không thay đổi gì.");
            return EXIT_REFUSED;
        }
        BCryptPasswordEncoder encoder = new BCryptPasswordEncoder(bcryptCost);
        List<Object[]> batch = rows.parallelStream()
            .map(r -> new Object[] {((Number) r.get("id")).longValue(), r.get("login"), encoder.encode(password), r.get("role")})
            .toList();
        jdbc.batchUpdate(UPSERT_SQL, new ArrayList<>(batch));
        long students = batch.stream().filter(b -> "STUDENT".equals(b[3])).count();
        out.printf("ĐÃ MỞ %d tài khoản thử (sinh viên %d, giảng viên %d). Khởi động lại backend với DEMO_MODE=on.%n",
            batch.size(), students, batch.size() - students);
        return EXIT_OK;
    }

    // ------------------------------------------------------------------ file store (no PostgreSQL admin credential)

    /** Same input checks as init(); returns EXIT_OK or the refusal code (message already printed). */
    private int refuseInput(String demoMode, String password, boolean localTestPolicy) {
        if (!"on".equals(demoMode)) {
            out.println("TỪ CHỐI: DEMO_MODE đang tắt. Không thay đổi gì.");
            return EXIT_REFUSED;
        }
        if (password == null || password.isEmpty()) {
            out.println("TỪ CHỐI: chưa đặt biến môi trường DLU_TEST_PASSWORD. Không thay đổi gì.");
            return EXIT_REFUSED;
        }
        if (localTestPolicy ? !acceptableLocalTestPassword(password) : !acceptablePassword(password)) {
            out.println("TỪ CHỐI: DLU_TEST_PASSWORD không đạt chính sách mật khẩu thử. Không thay đổi gì.");
            return EXIT_REFUSED;
        }
        return EXIT_OK;
    }

    private int guardDatabase() {
        String db = jdbc.queryForObject("SELECT current_database()", String.class);
        if (!DATABASES.contains(db)) {
            out.println("TỪ CHỐI: chỉ chạy trên lms_mobile_group_real, _v2, _v3 hoặc _v4.");
            return EXIT_REFUSED;
        }
        return EXIT_OK;
    }

    record FileAccount(long userId, String login, String role, String hash) {
        String key() { return userId + "|" + login + "|" + role; }
    }

    static String keyOf(Map<String, Object> r) {
        return ((Number) r.get("id")).longValue() + "|" + r.get("login") + "|" + r.get("role");
    }

    static List<FileAccount> readFile(java.nio.file.Path file) throws java.io.IOException {
        if (!java.nio.file.Files.exists(file)) return List.of();
        com.fasterxml.jackson.databind.JsonNode root = new com.fasterxml.jackson.databind.ObjectMapper()
            .readTree(java.nio.file.Files.readString(file));
        List<FileAccount> out = new ArrayList<>();
        for (com.fasterxml.jackson.databind.JsonNode n : root.path("accounts")) {
            out.add(new FileAccount(n.path("userId").asLong(), n.path("login").asText(), n.path("role").asText(),
                n.path("hash").asText()));
        }
        return out;
    }

    static void writeFile(java.nio.file.Path file, String database, List<FileAccount> accounts) throws java.io.IOException {
        com.fasterxml.jackson.databind.ObjectMapper om = new com.fasterxml.jackson.databind.ObjectMapper();
        com.fasterxml.jackson.databind.node.ObjectNode root = om.createObjectNode();
        root.put("database", database);
        root.put("createdAt", java.time.OffsetDateTime.now().withNano(0).toString());
        com.fasterxml.jackson.databind.node.ArrayNode arr = root.putArray("accounts");
        for (FileAccount a : accounts) {
            arr.addObject().put("userId", a.userId()).put("login", a.login()).put("role", a.role()).put("hash", a.hash());
        }
        java.nio.file.Path tmp = file.resolveSibling(file.getFileName() + ".tmp");
        java.nio.file.Files.writeString(tmp, om.writeValueAsString(root));
        java.nio.file.Files.move(tmp, file, java.nio.file.StandardCopyOption.REPLACE_EXISTING,
            java.nio.file.StandardCopyOption.ATOMIC_MOVE);
    }

    /**
     * Writes (or completes) the local accounts file: every eligible user of the database (ELIGIBLE_SQL) gets an entry.
     * Existing entries are kept when the user is still eligible AND the stored hash already matches the password
     * (no needless re-hash); users no longer eligible are dropped; missing ones are added. Counts only are printed.
     */
    public int initFile(String demoMode, String password, List<String> onlyLogins, boolean localTestPolicy,
                        java.nio.file.Path file) {
        int refused = refuseInput(demoMode, password, localTestPolicy);
        if (refused != EXIT_OK) return refused;
        if (guardDatabase() != EXIT_OK) return EXIT_REFUSED;
        String db = jdbc.queryForObject("SELECT current_database()", String.class);
        List<Map<String, Object>> rows = jdbc.queryForList(ELIGIBLE_SQL);
        if (onlyLogins != null && !onlyLogins.isEmpty()) {
            Set<String> wanted = new java.util.HashSet<>();
            for (String l : onlyLogins) if (!l.isBlank()) wanted.add(LocalCredentialProvider.normalize(l));
            rows = rows.stream().filter(r -> wanted.contains(LocalCredentialProvider.normalize((String) r.get("login")))).toList();
        }
        if (rows.isEmpty()) {
            out.println("TỪ CHỐI: không có người dùng hợp lệ. Không thay đổi gì.");
            return EXIT_REFUSED;
        }
        List<FileAccount> existing;
        try {
            existing = readFile(file);
        } catch (java.io.IOException | RuntimeException e) {
            out.println("TỪ CHỐI: tệp tài khoản hiện có không đọc được. Không thay đổi gì.");
            return EXIT_REFUSED;
        }
        Map<String, FileAccount> old = new java.util.HashMap<>();
        for (FileAccount a : existing) old.put(a.key(), a);
        BCryptPasswordEncoder encoder = new BCryptPasswordEncoder(bcryptCost);
        java.util.concurrent.atomic.AtomicInteger kept = new java.util.concurrent.atomic.AtomicInteger();
        List<FileAccount> result = rows.parallelStream().map(r -> {
            FileAccount prev = old.get(keyOf(r));
            if (prev != null && prev.hash().startsWith("$2") && encoder.matches(password, prev.hash())) {
                kept.incrementAndGet();
                return prev;
            }
            return new FileAccount(((Number) r.get("id")).longValue(), (String) r.get("login"), (String) r.get("role"),
                encoder.encode(password));
        }).toList();
        Set<String> now = new java.util.HashSet<>();
        for (Map<String, Object> r : rows) now.add(keyOf(r));
        long dropped = existing.stream().filter(a -> !now.contains(a.key())).count();
        try {
            writeFile(file, db, result);
        } catch (java.io.IOException e) {
            out.println("LỖI: không ghi được tệp tài khoản.");
            return EXIT_ERROR;
        }
        long students = result.stream().filter(a -> "STUDENT".equals(a.role())).count();
        out.printf("TỆP TÀI KHOẢN THỬ: %d tài khoản (sinh viên %d, giảng viên %d); giữ nguyên %d, tạo mới %d, bỏ %d không còn hợp lệ.%n",
            result.size(), students, result.size() - students, kept.get(), result.size() - kept.get(), dropped);
        return EXIT_OK;
    }

    /**
     * Counts only: eligible users now, configured (in the file and still eligible), missing, stale; with a password,
     * how many stored hashes match it (BCrypt check of every entry).
     */
    public int checkFile(java.nio.file.Path file, String password) {
        if (guardDatabase() != EXIT_OK) return EXIT_REFUSED;
        List<Map<String, Object>> rows = jdbc.queryForList(ELIGIBLE_SQL);
        List<FileAccount> accounts;
        try {
            accounts = readFile(file);
        } catch (java.io.IOException | RuntimeException e) {
            out.println("LỖI: tệp tài khoản không đọc được.");
            return EXIT_ERROR;
        }
        Set<String> eligible = new java.util.HashSet<>();
        long eligibleStudents = 0;
        for (Map<String, Object> r : rows) {
            eligible.add(keyOf(r));
            if ("STUDENT".equals(r.get("role"))) eligibleStudents++;
        }
        long configured = accounts.stream().filter(a -> eligible.contains(a.key())).count();
        long configuredStudents = accounts.stream().filter(a -> eligible.contains(a.key()) && "STUDENT".equals(a.role())).count();
        long stale = accounts.size() - configured;
        out.printf("Người dùng hợp lệ trong dữ liệu: %d (sinh viên %d, giảng viên %d).%n", rows.size(), eligibleStudents,
            rows.size() - eligibleStudents);
        out.printf("Đã cấu hình tài khoản (tệp): %d (sinh viên %d, giảng viên %d); còn thiếu %d; thừa/không còn hợp lệ %d.%n",
            configured, configuredStudents, configured - configuredStudents, rows.size() - configured, stale);
        if (password != null && !password.isEmpty()) {
            BCryptPasswordEncoder encoder = new BCryptPasswordEncoder(bcryptCost);
            long ok = accounts.parallelStream().filter(a -> a.hash().startsWith("$2") && encoder.matches(password, a.hash())).count();
            out.printf("Hash khớp mật khẩu thử: %d/%d.%n", ok, accounts.size());
        }
        return EXIT_OK;
    }

    public int revokeFile(java.nio.file.Path file) {
        try {
            boolean existed = java.nio.file.Files.deleteIfExists(file);
            out.println(existed ? "ĐÃ THU HỒI: xóa tệp tài khoản thử. Khởi động lại backend." : "Không có tệp tài khoản thử.");
            return EXIT_OK;
        } catch (java.io.IOException e) {
            out.println("LỖI: không xóa được tệp tài khoản thử.");
            return EXIT_ERROR;
        }
    }

    public int check() {
        int guard = guard();
        if (guard != EXIT_OK) return guard;
        long total = 0;
        long active = 0;
        StringBuilder byRole = new StringBuilder();
        for (Map<String, Object> r : jdbc.queryForList(CHECK_SQL)) {
            long t = ((Number) r.get("total")).longValue();
            total += t;
            active += ((Number) r.get("active")).longValue();
            byRole.append(byRole.isEmpty() ? "" : ", ")
                .append("STUDENT".equals(r.get("role")) ? "sinh viên " : "giảng viên ").append(t);
        }
        out.printf(Locale.ROOT, "Tài khoản thử trong app.user_accounts: %d%s; còn đăng nhập được: %d.%n", total,
            byRole.isEmpty() ? "" : " (" + byRole + ")", active);
        return EXIT_OK;
    }

    public int revoke() {
        int guard = guard();
        if (guard != EXIT_OK) return guard;
        int deleted = jdbc.update("DELETE FROM app.user_accounts");
        out.printf("ĐÃ THU HỒI: xóa %d dòng trong app.user_accounts. Khởi động lại backend (DEMO_MODE tắt).%n", deleted);
        return EXIT_OK;
    }

    private int guard() {
        String db = jdbc.queryForObject("SELECT current_database()", String.class);
        if (!DATABASES.contains(db)) {
            out.println("TỪ CHỐI: chỉ chạy trên lms_mobile_group_real, _v2, _v3 hoặc _v4.");
            return EXIT_REFUSED;
        }
        Boolean table = jdbc.queryForObject("SELECT to_regclass('app.user_accounts') IS NOT NULL", Boolean.class);
        if (!Boolean.TRUE.equals(table)) {
            out.println("TỪ CHỐI: chưa có bảng app.user_accounts. Owner chạy trước: .\\tools\\Apply-UserAccounts.ps1");
            return EXIT_REFUSED;
        }
        return EXIT_OK;
    }
}
