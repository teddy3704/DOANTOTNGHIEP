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
    static final Set<String> DATABASES = Set.of("lms_mobile_group_real", "lms_mobile_group_real_v2");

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
            out.println("TỪ CHỐI: chỉ chạy trên lms_mobile_group_real hoặc lms_mobile_group_real_v2.");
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
