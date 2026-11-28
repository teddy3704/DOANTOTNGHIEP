package com.dlu.lmsmobile.service;

import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.time.Instant;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.*;

import static com.dlu.lmsmobile.service.AccuracyBacktest.*;
import static com.dlu.lmsmobile.service.Values.lng;
import static com.dlu.lmsmobile.service.Values.num;
import static org.junit.jupiter.api.Assertions.*;

/**
 * TINH-GON giai đoạn 1: đánh giá độ chính xác trên dữ liệu thật (chỉ đọc).
 *
 * <p>Chạy bằng {@code tools\Run-Backtest.ps1} (owner gõ mật khẩu postgres vào ô ẩn). Bị bỏ qua khi thiếu
 * BACKTEST_DB_URL. Kết nối ở chế độ READ ONLY, một giao dịch duy nhất, không tạo bảng, không ghi gì vào CSDL.
 * Kết quả (chỉ số tổng) ghi vào BACKTEST_OUT, thư mục bắt buộc nằm ngoài repo.
 *
 * <p>Cách dựng lại "thời điểm T" (chống rò rỉ dữ liệu tương lai): chỉ dùng bài nộp, lượt làm bài, điểm
 * và hoạt động có thời gian trước T. Tín hiệu được đưa vào đúng {@link RiskScore} và
 * {@link GradeForecastService} của ứng dụng. Bản SQL dựng tín hiệu được kiểm bằng cách chạy nó với
 * T = bây giờ trên các khóa học kỳ hiện tại và so từng cột với view {@code derived.student_risk_indicator}.
 */
// 28/11: cũng chạy trên real_v4 (bản sao real + moodle_ext + đồng hồ dữ liệu) và bản sao thử của nó.
@EnabledIfEnvironmentVariable(named = "BACKTEST_DB_URL", matches = "jdbc:postgresql://127\\.0\\.0\\.1:\\d+/lms_mobile_group_real(_v4(_\\w+)?)?")
class AccuracyBacktestIT {
    static SingleConnectionDataSource ds;
    static JdbcTemplate jdbc;
    static Path out;
    /** Lệch giữa SQL dựng lại và view; kiểm sau khi đã ghi báo cáo để luôn có số liệu mà xem. */
    static long[] mismatch = new long[5];

    static final double[] FRACTIONS = {1.0 / 3, 1.0 / 2};
    static final String[] FRACTION_LABELS = {"1/3 thời lượng", "1/2 thời lượng"};
    /** Tên mục điểm cho thấy khóa có thi cuối kỳ trên LMS. */
    static final String EXAM_PATTERN =
        "(^|[\\s(\\-_:.,/])(thi|cuối kỳ|cuối kì|cuoi ky|final|kết thúc|ket thuc|ktthp|kthp)($|[\\s)\\-_:.,/0-9])";

    @BeforeAll
    static void connect() throws Exception {
        String dir = System.getenv("BACKTEST_OUT");
        assertNotNull(dir, "BACKTEST_OUT is required");
        out = Path.of(dir).toAbsolutePath().normalize();
        Path repo = Path.of("").toAbsolutePath().getParent().normalize();
        assertFalse(out.startsWith(repo), "BACKTEST_OUT must be outside the repository");
        Files.createDirectories(out);
        String user = Objects.requireNonNullElse(System.getenv("BACKTEST_DB_USER"), "postgres");
        ds = new SingleConnectionDataSource(System.getenv("BACKTEST_DB_URL"), user,
            Objects.requireNonNullElse(System.getenv("BACKTEST_DB_PASSWORD"), ""), true);
        Connection c = ds.getConnection();
        c.setAutoCommit(false);
        c.setReadOnly(true);
        jdbc = new JdbcTemplate(ds);
        jdbc.execute("SET TRANSACTION READ ONLY");
        jdbc.execute("SET LOCAL statement_timeout = '15min'");
        assertTrue(jdbc.queryForObject("SELECT current_database()", String.class).startsWith("lms_mobile_group_real"));
        assertEquals("on", jdbc.queryForObject("SHOW transaction_read_only", String.class));
        dueUnclear = Boolean.TRUE.equals(jdbc.queryForObject(
            "SELECT pg_get_viewdef('derived.unified_tasks'::regclass) LIKE '%due_unclear%'", Boolean.class));
    }

    @AfterAll
    static void close() throws Exception {
        if (ds != null) {
            ds.getConnection().rollback();
            ds.destroy();
        }
    }

    // ------------------------------------------------------------------ SQL

    /** Tín hiệu cảnh báo của mọi sinh viên một khóa tại T. Cùng quy tắc với view real (40_views.sql). */
    static final String SIGNALS_AT = """
        WITH p AS (SELECT ?::bigint AS c, ?::bigint AS t),
        se AS (SELECT se.userid FROM realimport.student_enrolments se, p WHERE se.courseid = p.c),
        gm AS (SELECT g.cmid, g.group_only FROM realimport.graded_modules g JOIN lms.course_modules cm ON cm.id = g.cmid, p
               WHERE g.courseid = p.c AND COALESCE(cm.added, 0) < p.t),
        done AS (SELECT cmc.coursemoduleid, cmc.userid FROM lms.course_modules_completion cmc, p
                 WHERE cmc.coursemoduleid IN (SELECT cmid FROM gm) AND cmc.completionstate IN (1, 2, 3) AND cmc.timemodified < p.t),
        prog AS (SELECT se.userid, count(*) FILTER (WHERE NOT gm.group_only OR d.userid IS NOT NULL) AS total,
                        count(d.userid) AS completed
                 FROM se CROSS JOIN gm LEFT JOIN done d ON d.coursemoduleid = gm.cmid AND d.userid = se.userid
                 GROUP BY se.userid),
        vis AS (SELECT m.name AS modname, cm.instance,
                       bool_and(COALESCE(cm.availability, '') ~ '"type":"(group|grouping)"') AS group_only
                FROM lms.course_modules cm JOIN lms.modules m ON m.id = cm.module, p
                WHERE cm.course = p.c AND cm.visible = 1 AND cm.deletioninprogress = 0 AND m.name IN ('assign', 'quiz')
                GROUP BY m.name, cm.instance),
        graded AS (SELECT gi.itemmodule, gi.iteminstance, gg.userid FROM lms.grade_grades gg JOIN lms.grade_items gi ON gi.id = gg.itemid, p
                   WHERE gi.courseid = p.c AND gi.itemtype = 'mod' AND gi.itemmodule IN ('assign', 'quiz')
                     AND gg.finalgrade IS NOT NULL AND COALESCE(gg.timemodified, gg.timecreated, 0) < p.t),
        las AS (SELECT DISTINCT ON (s.assignment, s.userid) s.id, s.assignment, s.userid, s.status, s.timemodified
                FROM lms.assign_submission s JOIN lms.assign a ON a.id = s.assignment, p
                WHERE a.course = p.c AND COALESCE(s.timecreated, 0) < p.t
                ORDER BY s.assignment, s.userid, s.latest DESC, s.attemptnumber DESC, s.timemodified DESC),
        lqa AS (SELECT DISTINCT ON (qa.quiz, qa.userid) qa.id, qa.quiz, qa.userid, qa.state, qa.timefinish
                FROM lms.quiz_attempts qa JOIN lms.quiz q ON q.id = qa.quiz, p
                WHERE q.course = p.c AND COALESCE(qa.timestart, 0) < p.t
                ORDER BY qa.quiz, qa.userid, qa.attempt DESC, qa.timemodified DESC),
        tasks AS (
            SELECT se.userid,
                   NOT COALESCE((las.status = 'submitted' AND las.timemodified < p.t), false)
                   AND NOT EXISTS (SELECT 1 FROM graded g WHERE g.itemmodule = 'assign' AND g.iteminstance = a.id AND g.userid = se.userid)
                   AND a.duedate > 0 AND a.duedate < p.t /*ASSIGN_DUE_UNCLEAR*/ AS overdue
            FROM se CROSS JOIN p JOIN lms.assign a ON a.course = p.c
            LEFT JOIN las ON las.assignment = a.id AND las.userid = se.userid
            WHERE EXISTS (SELECT 1 FROM vis v WHERE v.modname = 'assign' AND v.instance = a.id
                          AND (NOT v.group_only OR las.id IS NOT NULL
                               OR EXISTS (SELECT 1 FROM graded g WHERE g.itemmodule = 'assign' AND g.iteminstance = a.id AND g.userid = se.userid)))
            UNION ALL
            SELECT se.userid,
                   NOT COALESCE((lqa.state = 'finished' AND COALESCE(lqa.timefinish, 0) < p.t), false)
                   AND NOT EXISTS (SELECT 1 FROM graded g WHERE g.itemmodule = 'quiz' AND g.iteminstance = q.id AND g.userid = se.userid)
                   AND q.timeclose > 0 AND q.timeclose < p.t /*QUIZ_DUE_UNCLEAR*/
            FROM se CROSS JOIN p JOIN lms.quiz q ON q.course = p.c
            LEFT JOIN lqa ON lqa.quiz = q.id AND lqa.userid = se.userid
            WHERE EXISTS (SELECT 1 FROM vis v WHERE v.modname = 'quiz' AND v.instance = q.id
                          AND (NOT v.group_only OR lqa.id IS NOT NULL
                               OR EXISTS (SELECT 1 FROM lms.quiz_grades qg WHERE qg.quiz = q.id AND qg.userid = se.userid
                                          AND qg.timemodified < p.t)))),
        od AS (SELECT userid, count(*) FILTER (WHERE overdue) AS overdue FROM tasks GROUP BY userid),
        eng AS (SELECT l.userid, max(l.timecreated) AS last_event,
                       count(*) FILTER (WHERE l.timecreated >= p.t - 604800) AS ev7
                FROM lms.logstore_standard_log l, p
                WHERE l.courseid = p.c AND l.anonymous = 0 AND l.timecreated < p.t GROUP BY l.userid)
        SELECT se.userid,
               CASE WHEN COALESCE(pr.total, 0) = 0 THEN NULL
                    ELSE round(COALESCE(pr.completed, 0)::numeric / pr.total * 100, 2) END AS progress,
               COALESCE(od.overdue, 0) AS overdue, COALESCE(e.ev7, 0) AS ev7,
               CASE WHEN e.last_event IS NOT NULL THEN floor((p.t - e.last_event)::numeric / 86400.0)::integer END AS days
        FROM se CROSS JOIN p
        LEFT JOIN prog pr ON pr.userid = se.userid
        LEFT JOIN od ON od.userid = se.userid
        LEFT JOIN eng e ON e.userid = se.userid
        """;

    /** Mục điểm và điểm của một khóa tại T, cùng cột với ForecastRepository (kèm aggregationcoef2). */
    static final String ITEMS_AT = """
        WITH p AS (SELECT ?::bigint AS c, ?::bigint AS t)
        SELECT gi.id AS grade_item_id, gi.itemmodule AS activity_type, gi.iteminstance AS source_id,
               gi.itemname AS activity_name, gc.id AS category_id, gc.fullname AS category_name,
               parent.id AS parent_category_id, gi.grademax, gi.gradepass, gi.aggregationcoef2 AS coef2,
               NULL::bigint AS due_time, NULL::text AS moodle_path, NULL::bigint AS coursemoduleid,
               EXISTS (SELECT 1 FROM lms.course_modules cm JOIN lms.modules m ON m.id = cm.module
                       WHERE cm.course = p.c AND m.name = gi.itemmodule AND cm.instance = gi.iteminstance
                         AND cm.visible = 1 AND cm.deletioninprogress = 0) AS module_visible
        FROM lms.grade_items gi CROSS JOIN p
        LEFT JOIN lms.grade_categories gc ON gc.id = gi.categoryid
        LEFT JOIN lms.grade_categories parent ON parent.id = gc.parent
        WHERE gi.courseid = p.c AND gi.itemtype = 'mod' AND COALESCE(gi.timecreated, 0) < p.t
          AND EXISTS (SELECT 1 FROM lms.grade_grades g WHERE g.itemid = gi.id AND COALESCE(g.timecreated, g.timemodified, 0) < p.t)
        ORDER BY gi.id
        """;

    static final String SCORES_AT = """
        WITH p AS (SELECT ?::bigint AS c, ?::bigint AS t)
        SELECT gg.userid, gi.id AS grade_item_id, round(gg.finalgrade / gi.grademax * 100, 2) AS grade_percentage
        FROM lms.grade_grades gg JOIN lms.grade_items gi ON gi.id = gg.itemid CROSS JOIN p
        WHERE gi.courseid = p.c AND gi.itemtype = 'mod' AND gg.finalgrade IS NOT NULL AND gi.grademax > 0
          AND COALESCE(gg.timemodified, gg.timecreated, 0) < p.t
          AND gg.userid IN (SELECT userid FROM realimport.student_enrolments WHERE courseid = p.c)
        """;

    static final String COURSES = """
        WITH students AS (SELECT courseid, count(*) AS n FROM realimport.student_enrolments GROUP BY courseid),
        total_item AS (SELECT DISTINCT ON (courseid) courseid, id AS itemid, grademin, grademax, gradepass
                       FROM lms.grade_items WHERE itemtype = 'course' ORDER BY courseid, id),
        totals AS (SELECT ti.courseid, count(*) AS graded
                   FROM total_item ti JOIN lms.grade_grades gg ON gg.itemid = ti.itemid
                   JOIN realimport.student_enrolments se ON se.courseid = ti.courseid AND se.userid = gg.userid
                   WHERE gg.finalgrade IS NOT NULL GROUP BY ti.courseid),
        dues AS (SELECT course AS courseid, max(d) AS last_due
                 FROM (SELECT course, duedate AS d FROM lms.assign WHERE duedate > 0
                       UNION ALL SELECT course, timeclose FROM lms.quiz WHERE timeclose > 0) x GROUP BY course),
        exam AS (SELECT gi.courseid, gi.id, count(gg.id) AS graded
                 FROM lms.grade_items gi
                 LEFT JOIN lms.grade_grades gg ON gg.itemid = gi.id AND gg.finalgrade IS NOT NULL
                 WHERE gi.itemtype IN ('mod', 'manual') AND lower(gi.itemname) ~ ?
                 GROUP BY gi.courseid, gi.id),
        exam_best AS (SELECT courseid, count(*) AS items, max(graded) AS graded FROM exam GROUP BY courseid)
        SELECT c.id, c.startdate, c.enddate, d.last_due, s.n, ti.itemid AS total_item, ti.grademin, ti.grademax,
               ti.gradepass, COALESCE(t.graded, 0) AS total_graded, COALESCE(e.items, 0) AS exam_items,
               COALESCE(e.graded, 0) AS exam_graded
        FROM lms.course c JOIN students s ON s.courseid = c.id
        LEFT JOIN total_item ti ON ti.courseid = c.id
        LEFT JOIN totals t ON t.courseid = c.id
        LEFT JOIN dues d ON d.courseid = c.id
        LEFT JOIN exam_best e ON e.courseid = c.id
        ORDER BY c.id
        """;

    // ------------------------------------------------------------------ model

    record Course(long id, long start, long end, long students, long totalItem, double passMark, double grademin,
                  double grademax, boolean strict) {
    }

    /**
     * Kết quả cuối khóa: userid → tỉ lệ điểm tổng khóa = finalgrade / rawgrademax (null = không có điểm).
     * grade_items.grademax của mục tổng khóa trong bản xuất không cùng thang với finalgrade ở phần lớn khóa;
     * rawgrademax của từng dòng là thang Moodle dùng khi tính (không dòng nào vượt). Chỉ ở trong bộ nhớ.
     */
    static Map<Long, Double> outcomes(Course c) {
        Map<Long, Double> m = new HashMap<>();
        for (Map<String, Object> r : jdbc.queryForList("""
                SELECT se.userid, gg.finalgrade / NULLIF(gg.rawgrademax, 0) AS ratio FROM realimport.student_enrolments se
                LEFT JOIN lms.grade_grades gg ON gg.userid = se.userid AND gg.itemid = ? AND gg.finalgrade IS NOT NULL
                WHERE se.courseid = ?""", c.totalItem(), c.id())) {
            m.put(lng(r.get("userid")), num(r.get("ratio")));
        }
        return m;
    }

    /**
     * 28/11: quy tắc "hạn trước ngày mở lớp không tính là quá hạn" (due_unclear, migration 2026-11-24) — bật khi view
     * derived.unified_tasks của CSDL có quy tắc này (real_v3, real_v4), để SQL dựng lại luôn giống đúng ứng dụng
     * đang chạy trên CSDL đó. CSDL chưa áp (lms_mobile_group_real) → như trước 25/11.
     */
    static boolean dueUnclear;

    static String signalsSql() {
        return dueUnclear
            ? SIGNALS_AT.replace("/*ASSIGN_DUE_UNCLEAR*/", "AND a.duedate >= (SELECT c.startdate FROM lms.course c WHERE c.id = p.c)")
                .replace("/*QUIZ_DUE_UNCLEAR*/", "AND q.timeclose >= (SELECT c.startdate FROM lms.course c WHERE c.id = p.c)")
            : SIGNALS_AT;
    }

    static Map<Long, Signals> signalsAt(long courseId, long t) {
        Map<Long, Signals> m = new HashMap<>();
        for (Map<String, Object> r : jdbc.queryForList(signalsSql(), courseId, t)) {
            m.put(lng(r.get("userid")), new Signals(r.get("days") == null ? null : ((Number) r.get("days")).intValue(),
                lng(r.get("overdue")), num(r.get("progress")), lng(r.get("ev7"))));
        }
        return m;
    }

    /** Dự báo của mọi sinh viên tại T. {@code withCoef}: dùng aggregationcoef2 làm trọng số (đề xuất). */
    static Map<Long, GradeForecastService.Forecast> forecastsAt(long courseId, long t, boolean withCoef, Collection<Long> users) {
        List<Map<String, Object>> rows = jdbc.queryForList(ITEMS_AT, courseId, t);
        List<GradeForecastService.Item> items = GradeForecastService.items(rows);
        if (withCoef) {
            List<GradeForecastService.Item> weighted = new ArrayList<>();
            for (int i = 0; i < items.size(); i++) {
                GradeForecastService.Item it = items.get(i);
                Double coef = num(rows.get(i).get("coef2"));
                weighted.add(new GradeForecastService.Item(it.gradeItemId(), it.name(), it.activityType(), it.sourceId(),
                    it.categoryId(), it.categoryName(), it.parentCategoryId(), it.grademax(), it.gradepass(),
                    coef != null && coef > 0 ? coef : null, it.hidden(), it.dueTime(), it.moodlePath(), it.courseModuleId()));
            }
            items = weighted;
        }
        Map<Long, Map<Long, Double>> scores = GradeForecastService.scoresByUser(jdbc.queryForList(SCORES_AT, courseId, t));
        Map<Long, GradeForecastService.Forecast> m = new HashMap<>();
        for (Long u : users) m.put(u, GradeForecastService.forecast(items, scores.getOrDefault(u, Map.of())));
        return m;
    }

    static final List<String> BANDS = GradeForecastService.BAND_ORDER;

    // ------------------------------------------------------------------ run

    @Test
    void runBacktestAndWriteAggregateReport() throws IOException {
        StringBuilder md = new StringBuilder();
        long runAt = jdbc.queryForObject("SELECT EXTRACT(epoch FROM CURRENT_TIMESTAMP)::bigint", Long.class);
        // 28/11 (P1): CSDL có đồng hồ dữ liệu (app.data_as_of) → view tính tại mốc dữ liệu, nên SQL dựng lại cũng
        // dùng đúng mốc đó; CSDL cũ → giờ thực như trước.
        boolean dataClock = Boolean.TRUE.equals(jdbc.queryForObject(
            "SELECT to_regprocedure('app.data_as_of()') IS NOT NULL", Boolean.class));
        long now = dataClock
            ? jdbc.queryForObject("SELECT EXTRACT(epoch FROM app.data_as_of())::bigint", Long.class)
            : runAt;
        long snapshot = jdbc.queryForObject("SELECT max(timemodified) FROM lms.assign_submission", Long.class);
        md.append("# Đánh giá độ chính xác trên dữ liệu thật\n\n");
        md.append("Chạy lúc ").append(date(runAt))
            .append(dataClock ? ". Mốc dữ liệu (app.data_as_of): " + date(now) : "")
            .append(dueUnclear ? ". Quy tắc hạn trước ngày mở lớp (due_unclear): CÓ" : ". Quy tắc due_unclear: chưa áp dụng").append(". Bản xuất dữ liệu: bài nộp mới nhất ngày ").append(date(snapshot))
            .append(". Chỉ số tổng, không có mã sinh viên, user id hay tên khóa.\n\n");

        // ---------------- 0. SQL dựng tín hiệu = view của ứng dụng (T = bây giờ, khóa học kỳ hiện tại)
        md.append(consistency(now));

        // ---------------- 1. Chọn khóa
        List<Map<String, Object>> rows = jdbc.queryForList(COURSES, EXAM_PATTERN);
        Map<String, Long> excluded = new LinkedHashMap<>();
        List<Course> kept = new ArrayList<>();
        for (Map<String, Object> r : rows) {
            long start = lng(r.get("startdate")), endDate = lng(r.get("enddate"));
            Long lastDue = r.get("last_due") == null ? null : lng(r.get("last_due"));
            long students = lng(r.get("n"));
            long end = endDate > 0 ? endDate : lastDue == null ? 0 : lastDue;
            String why = null;
            if (r.get("total_item") == null || lng(r.get("total_graded")) == 0) why = "Không có điểm tổng khóa trên LMS";
            else if (start <= 0 || end <= 0) why = "Không xác định được ngày bắt đầu hoặc kết thúc";
            else if (end >= snapshot) why = "Chưa kết thúc tại thời điểm xuất dữ liệu";
            else if (end - start < 14L * 86400) why = "Thời lượng dưới 2 tuần";
            else if (end - start > 30L * 604800) why = "Thời lượng trên 30 tuần (ngày bắt đầu, kết thúc trải hơn một học kỳ)";
            else if (students < 5) why = "Dưới 5 sinh viên";
            else if (lng(r.get("total_graded")) * 2 < students) why = "Dưới một nửa sinh viên có điểm tổng khóa";
            if (why != null) {
                excluded.merge(why, 1L, Long::sum);
                continue;
            }
            boolean strict = lng(r.get("exam_items")) > 0 && lng(r.get("exam_graded")) * 2 >= students;
            double gmin = num(r.get("grademin")) == null ? 0 : num(r.get("grademin"));
            double gmax = num(r.get("grademax")) == null ? 10 : num(r.get("grademax"));
            // Tỉ lệ đạt: gradepass / grademax nếu có gradepass, nếu không 40% (4,0/10).
            double passRatio = passMark(gmin, gmax, num(r.get("gradepass"))) / (gmax - gmin <= 0 ? 10 : gmax - gmin);
            if (num(r.get("gradepass")) == null || num(r.get("gradepass")) <= 0) passRatio = 0.4;
            kept.add(new Course(lng(r.get("id")), start, end, students, lng(r.get("total_item")),
                passRatio, 0, 1, strict));
        }
        long strictCount = kept.stream().filter(Course::strict).count();
        md.append("## 1. Chọn khóa\n\n");
        md.append("- Khóa có sinh viên ghi danh: ").append(rows.size()).append(".\n");
        md.append("- Giữ (đã kết thúc, có điểm tổng khóa cho từ một nửa số sinh viên): ").append(kept.size()).append(" khóa.\n");
        md.append("- Trong đó có mục thi cuối kỳ trên LMS (tên mục điểm có \"thi\", \"cuối kỳ\", \"final\", \"kết thúc\"; ")
            .append("có điểm cho từ một nửa số sinh viên), coi điểm tổng khóa là điểm học phần đầy đủ (tập CHÍNH): ")
            .append(strictCount).append(" khóa.\n");
        md.append("- Loại:\n");
        for (var e : excluded.entrySet()) md.append("  - ").append(e.getKey()).append(": ").append(e.getValue()).append(" khóa\n");
        md.append("- Khóa không có ngày kết thúc lấy hạn nộp muộn nhất (bài tập, bài kiểm tra) làm ngày kết thúc.\n");
        md.append("- Ngưỡng đạt: gradepass của mục điểm tổng khóa nếu có, nếu không 40% thang điểm (4,0/10). ")
            .append("Số khóa dùng gradepass: ").append(kept.stream().filter(c -> c.passMark() != c.grademin() + 0.4 * (c.grademax() - c.grademin())).count())
            .append(".\n");
        md.append("- Không đạt = điểm tổng khóa dưới ngưỡng, HOẶC đã ghi danh mà không có điểm tổng khóa.\n\n");

        // ---------------- 2–3. Chạy lại
        for (boolean strictOnly : new boolean[] {true, false}) {
            List<Course> set = kept.stream().filter(c -> !strictOnly || c.strict()).toList();
            md.append("## ").append(strictOnly ? "2. Tập CHÍNH" : "3. Tập MỞ RỘNG (mọi khóa đã giữ)")
                .append(": ").append(set.size()).append(" khóa\n\n");
            if (set.isEmpty()) {
                md.append("Không có khóa.\n\n");
                continue;
            }
            Map<Course, Map<Long, Double>> outcome = new LinkedHashMap<>();
            long noGrade = 0, enrol = 0;
            for (Course c : set) {
                Map<Long, Double> o = outcomes(c);
                outcome.put(c, o);
                enrol += o.size();
                noGrade += o.values().stream().filter(Objects::isNull).count();
            }
            md.append("- Lượt sinh viên trong khóa: ").append(enrol).append("; không có điểm tổng khóa: ").append(noGrade)
                .append(" (tính là Không đạt).\n\n");
            for (int k = 0; k < FRACTIONS.length; k++) {
                md.append(section(set, outcome, FRACTIONS[k], FRACTION_LABELS[k], false));
                md.append(section(set, outcome, FRACTIONS[k], FRACTION_LABELS[k], true));
            }
            md.append(weights(set, outcome));
        }
        md.append(weightMatch());
        md.append("""
            ## Hạn chế

            - Bản xuất chỉ giữ trạng thái CUỐI của bài nộp và điểm: một bài nộp trước T rồi sửa sau T bị coi là chưa nộp tại T;
              điểm chấm trước T rồi sửa sau T bị coi là chưa có tại T. Cảnh báo tại T vì vậy có thể bi quan hơn thực tế.
            - Trạng thái ẩn/hiện của hoạt động là trạng thái hiện tại, không phải tại T.
            - Không có nhật ký truy cập: "hoạt động" chỉ là nộp bài hoặc làm bài kiểm tra (giống ứng dụng trên dữ liệu thật).
            - Điểm tổng khóa trên LMS có thể chưa phải điểm học phần chính thức; tập CHÍNH chỉ giữ khóa có mục thi cuối kỳ trên LMS.
            - Sinh viên không có điểm tổng khóa được tính là Không đạt (có thể gồm em bỏ học hoặc rút môn).
            """);
        Files.writeString(out.resolve("danh-gia-do-chinh-xac.md"), md.toString(), StandardCharsets.UTF_8);
        assertArrayEquals(new long[5], mismatch, "SQL dựng lại tín hiệu lệch với view của ứng dụng; xem mục 0 của báo cáo");
    }

    /** Bảng chéo của một tập khóa tại một mốc. */
    static String section(List<Course> set, Map<Course, Map<Long, Double>> outcome, double fraction, String label,
                          boolean forecast) {
        Crosstab x = new Crosstab(forecast ? BANDS : LEVELS);
        Crosstab xCoef = new Crosstab(BANDS);
        ScoreHistogram h = new ScoreHistogram();
        List<Double> leadWeeks = new ArrayList<>();
        List<Double> leadCaught = new ArrayList<>();
        for (Course c : set) {
            long t = cutoff(c.start(), c.end(), fraction);
            double weeks = (c.end() - t) / 604800.0;
            leadWeeks.add(weeks);
            Map<Long, Double> o = outcome.get(c);
            if (forecast) {
                // Ứng dụng (từ 13/11, owner duyệt): trọng số Moodle; bảng so sánh: chia đều như trước.
                Map<Long, GradeForecastService.Forecast> f = forecastsAt(c.id(), t, true, o.keySet());
                Map<Long, GradeForecastService.Forecast> fc = forecastsAt(c.id(), t, false, o.keySet());
                for (var e : o.entrySet()) {
                    boolean failed = failed(e.getValue(), c.passMark());
                    x.add(GradeForecastService.passBand(f.get(e.getKey())), failed);
                    xCoef.add(GradeForecastService.passBand(fc.get(e.getKey())), failed);
                }
            } else {
                Map<Long, Signals> s = signalsAt(c.id(), t);
                for (var e : o.entrySet()) {
                    boolean failed = failed(e.getValue(), c.passMark());
                    Signals sig = s.getOrDefault(e.getKey(), new Signals(null, 0, null, 0));
                    x.add(level(sig), failed);
                    h.add(score(sig), failed);
                    if (failed && !"GREEN".equals(level(sig))) leadCaught.add(weeks);
                }
            }
        }
        StringBuilder md = new StringBuilder();
        md.append("### ").append(forecast ? "Dự báo qua môn" : "Cảnh báo sớm").append(" tại mốc ").append(label).append("\n\n");
        md.append("Số mẫu: ").append(set.size()).append(" khóa, ").append(x.n()).append(" lượt sinh viên. ")
            .append("Tỉ lệ không đạt chung: ").append(pct(x.baseFailRate())).append(". ")
            .append("Mốc này cách ngày kết thúc khóa trung vị ").append(fmt(median(leadWeeks))).append(" tuần.\n\n");
        md.append(table(x, forecast ? Map.of(
            "SURE_PASS", "Chắc qua", "SAFE", "An toàn", "EFFORT", "Cần cố gắng", "HIGH_RISK", "Nguy cơ cao",
            "NOT_FEASIBLE", "Không còn khả thi", "NO_DATA", "Chưa có điểm") : Map.of(
            "RED", "Đỏ", "YELLOW", "Vàng", "GREEN", "Xanh")));
        if (!forecast) {
            md.append("- Trong số em không đạt, đã được cảnh báo (Vàng hoặc Đỏ): ").append(pct(x.recall(List.of("RED", "YELLOW"))))
                .append("; riêng Đỏ: ").append(pct(x.recall(List.of("RED")))).append(".\n");
            md.append("- Trong số em được cảnh báo (Vàng hoặc Đỏ), thật sự không đạt: ").append(pct(x.precision(List.of("RED", "YELLOW"))))
                .append(" (so với tỉ lệ chung ").append(pct(x.baseFailRate())).append(").\n");
            md.append("- Em đạt bị cảnh báo nhầm (Vàng hoặc Đỏ): ").append(pct(x.falseAlarmRate(List.of("RED", "YELLOW")))).append(".\n");
            md.append("- Em không đạt được cảnh báo: cảnh báo đưa ra trước khi khóa kết thúc trung vị ")
                .append(fmt(median(leadCaught))).append(" tuần.\n\n");
            md.append("Nếu đổi ngưỡng (chỉ để owner xem xét, ứng dụng KHÔNG đổi):\n\n");
            md.append("| Ngưỡng | Bắt được em không đạt | Em đạt bị cảnh báo nhầm | Tỉ lệ không đạt trong nhóm bị cảnh báo |\n|---|---:|---:|---:|\n");
            for (int cut : new int[] {25, 30, 40, 50, 60, 70}) {
                long[] a = h.at(cut);
                md.append("| ≥ ").append(cut).append(cut == RiskScore.WATCH ? " (Vàng hiện tại)" : cut == RiskScore.NEEDS_SUPPORT ? " (Đỏ hiện tại)" : "")
                    .append(" | ").append(a[0]).append(" / ").append(a[2]).append(" (").append(pct(a[2] == 0 ? null : (double) a[0] / a[2])).append(")")
                    .append(" | ").append(a[1]).append(" / ").append(a[3]).append(" (").append(pct(a[3] == 0 ? null : (double) a[1] / a[3])).append(")")
                    .append(" | ").append(pct(a[0] + a[1] == 0 ? null : (double) a[0] / (a[0] + a[1]))).append(" |\n");
            }
            md.append('\n');
        } else {
            md.append("So sánh: cách cũ (trước 13/11) chia đều mọi bài thay vì dùng trọng số Moodle:\n\n");
            md.append(table(xCoef, Map.of(
                "SURE_PASS", "Chắc qua", "SAFE", "An toàn", "EFFORT", "Cần cố gắng", "HIGH_RISK", "Nguy cơ cao",
                "NOT_FEASIBLE", "Không còn khả thi", "NO_DATA", "Chưa có điểm")));
        }
        return md.toString();
    }

    static String table(Crosstab x, Map<String, String> names) {
        StringBuilder md = new StringBuilder("| Nhóm | Đạt | Không đạt | Tổng | Tỉ lệ không đạt |\n|---|---:|---:|---:|---:|\n");
        for (String l : x.labels) {
            if (x.total(l) == 0) continue;
            md.append("| ").append(names.getOrDefault(l, l)).append(" | ").append(x.pass(l)).append(" | ").append(x.fail(l))
                .append(" | ").append(x.total(l)).append(" | ").append(pct(x.failRate(l))).append(" |\n");
        }
        md.append("| **Tổng** | ").append(x.n() - x.failures()).append(" | ").append(x.failures()).append(" | ").append(x.n())
            .append(" | ").append(pct(x.baseFailRate())).append(" |\n\n");
        return md.toString();
    }

    /** Điểm hiện có của ứng dụng (đủ điểm, cuối khóa) so với điểm tổng khóa Moodle: chia đều và theo aggregationcoef2. */
    static String weights(List<Course> set, Map<Course, Map<Long, Double>> outcome) {
        List<Double> equal = new ArrayList<>(), coef = new ArrayList<>();
        for (Course c : set) {
            long t = Long.MAX_VALUE / 4;
            Map<Long, Double> o = outcome.get(c);
            Map<Long, GradeForecastService.Forecast> f = forecastsAt(c.id(), t, false, o.keySet());
            Map<Long, GradeForecastService.Forecast> fc = forecastsAt(c.id(), t, true, o.keySet());
            for (var e : o.entrySet()) {
                if (e.getValue() == null) continue;
                double moodle = e.getValue() * 100;
                Double a = f.get(e.getKey()).current(), b = fc.get(e.getKey()).current();
                if (a != null) equal.add(Math.abs(a - moodle));
                if (b != null) coef.add(Math.abs(b - moodle));
            }
        }
        StringBuilder md = new StringBuilder("### Điểm hiện có (đủ điểm) so với điểm tổng khóa Moodle\n\n");
        md.append("| Cách tính trọng số | Số lượt | Sai lệch trung vị (điểm %) | Mức 95% | Lệch ≤ 5 điểm % |\n|---|---:|---:|---:|---:|\n");
        for (var row : List.of(Map.entry("aggregationcoef2 (ứng dụng hiện tại)", coef), Map.entry("Chia đều (cách cũ)", equal))) {
            List<Double> v = row.getValue();
            long within = v.stream().filter(d -> d <= 5).count();
            md.append("| ").append(row.getKey()).append(" | ").append(v.size()).append(" | ").append(fmt(median(v)))
                .append(" | ").append(fmt(percentile(v, 0.95))).append(" | ")
                .append(pct(v.isEmpty() ? null : (double) within / v.size())).append(" |\n");
        }
        md.append("\nĐiểm tổng khóa có thể gồm mục nhập tay (ví dụ điểm thi) mà ứng dụng không thấy, nên sai lệch không về 0.\n\n");
        return md.toString();
    }

    /** Kiểm lại 99,82%: aggregationcoef2 chuẩn hóa trên các mục đã chấm so với aggregationweight của Moodle. */
    static String weightMatch() {
        Map<String, Object> r = jdbc.queryForMap("""
            WITH items AS (
                SELECT gi.id, gi.categoryid, gi.aggregationcoef2, gi.grademax,
                       sum(gi.aggregationcoef2) OVER (PARTITION BY gi.categoryid) AS sum_coef2,
                       sum(gi.grademax) OVER (PARTITION BY gi.categoryid) AS sum_max
                FROM lms.grade_items gi WHERE gi.itemtype IN ('mod', 'manual') AND gi.categoryid IS NOT NULL
            ), w AS (
                SELECT id, categoryid, CASE WHEN sum_coef2 > 0 THEN aggregationcoef2 ELSE grademax / NULLIF(sum_max, 0) END AS weight
                FROM items
            ), used AS (
                SELECT gg.userid, w.categoryid, w.weight, gg.aggregationweight,
                       sum(w.weight) OVER (PARTITION BY gg.userid, w.categoryid) AS used_sum
                FROM lms.grade_grades gg JOIN w ON w.id = gg.itemid
                WHERE gg.aggregationstatus = 'used' AND gg.aggregationweight IS NOT NULL
            )
            SELECT count(*) AS used_rows,
                   count(*) FILTER (WHERE abs(weight / NULLIF(used_sum, 0) - aggregationweight) <= 0.001) AS matched
            FROM used""");
        long used = lng(r.get("used_rows")), matched = lng(r.get("matched"));
        return "## Kiểm lại trọng số\n\naggregationcoef2 (chuẩn hóa trên các mục sinh viên đã có điểm) so với aggregationweight "
            + "của Moodle, sai số ≤ 0,001: " + matched + " / " + used + " = " + pct(used == 0 ? null : (double) matched / used)
            + ". Từ 13/11 dự báo trong ứng dụng dùng trọng số này (view derived.grade_item_weights).\n\n";
    }

    /** SQL dựng tín hiệu tại T = bây giờ phải cho đúng số của view derived.student_risk_indicator. */
    static String consistency(long now) {
        List<Long> courses = jdbc.queryForList("SELECT courseid FROM derived.real_courses_in_progress ORDER BY 1", Long.class);
        long compared = 0;
        long[] diff = new long[5];
        for (Long c : courses) {
            Map<Long, Signals> mine = signalsAt(c, now);
            for (Map<String, Object> v : jdbc.queryForList("""
                    SELECT userid, overdue_tasks, events_last_7_days, days_since_last_activity, progress_percentage, risk_score
                    FROM derived.student_risk_indicator WHERE courseid = ?""", c)) {
                Signals s = mine.get(lng(v.get("userid")));
                if (s == null) {
                    diff[4]++;
                    continue;
                }
                compared++;
                if (s.overdue() != lng(v.get("overdue_tasks"))) diff[0]++;
                if (s.events7d() != lng(v.get("events_last_7_days"))) diff[1]++;
                Object d = v.get("days_since_last_activity");
                if (!Objects.equals(s.daysSinceLast(), d == null ? null : ((Number) d).intValue())) diff[2]++;
                if (score(s) != ((Number) v.get("risk_score")).intValue()) diff[3]++;
            }
        }
        assertTrue(compared > 0, "no current-term rows to compare");
        String text = "## 0. Kiểm tra bản SQL dựng lại tín hiệu\n\nChạy SQL dựng tín hiệu với T = mốc tính của view (mốc dữ liệu nếu có, ngược lại thời điểm chạy) trên "
            + courses.size() + " khóa học kỳ hiện tại, so với view derived.student_risk_indicator của ứng dụng: " + compared
            + " lượt sinh viên. Khác số bài quá hạn: " + diff[0] + "; khác số lượt nộp 7 ngày: " + diff[1]
            + "; khác số ngày chưa nộp: " + diff[2] + "; khác điểm theo dõi (RiskScore Java so với view): " + diff[3]
            + "; thiếu dòng: " + diff[4] + ".\n\n";
        mismatch = diff;
        return text;
    }

    static String date(long epoch) {
        return DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm").withZone(ZoneId.of("Asia/Ho_Chi_Minh"))
            .format(Instant.ofEpochSecond(epoch));
    }
}
