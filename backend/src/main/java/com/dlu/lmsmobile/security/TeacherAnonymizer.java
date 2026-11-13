package com.dlu.lmsmobile.security;

import com.dlu.lmsmobile.config.DataProfile;
import org.springframework.core.MethodParameter;
import org.springframework.http.MediaType;
import org.springframework.http.converter.HttpMessageConverter;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.http.server.ServerHttpResponse;
import org.springframework.web.bind.annotation.ControllerAdvice;
import org.springframework.web.servlet.mvc.method.annotation.ResponseBodyAdvice;

import java.util.*;
import java.util.concurrent.ConcurrentHashMap;

/**
 * REAL-DATA-2 + TINH-GON C2: privacy of every teacher response on the real export.
 * <ul>
 *   <li><b>Mặc định (MSSV):</b> giảng viên thấy MSSV ({@code lms."user".idnumber}, 7 chữ số) của sinh viên trong khóa
 *       mình dạy. Họ tên, username, email bị lọc bỏ: các trường tên được thay bằng MSSV của chính dòng đó, email và
 *       username thành null. Không có MSSV hợp lệ thì "Thiếu MSSV" (không suy từ nguồn khác).</li>
 *   <li><b>Chế độ trình chiếu</b> (ứng dụng gửi header {@value #PRESENTATION_HEADER}: on) hoặc
 *       {@code app.privacy.force-anonymize=true}: mọi trường định danh thành "SV 01", "SV 02"… ổn định theo id.
 *       Ứng dụng chỉ xin thêm ẩn danh; không có cách nào bỏ ẩn danh khi máy chủ bắt buộc.</li>
 * </ul>
 * Internal numeric ids stay (they are not personal identifiers on screen). Off on the demo profile.
 */
@ControllerAdvice
public class TeacherAnonymizer implements ResponseBodyAdvice<Object> {
    static final Set<String> IDENTITY = Set.of("fullname", "full_name", "student_name", "studentName", "firstname",
        "lastname", "username", "email", "student_code", "studentCode", "idnumber", "fullName");
    static final List<String> ID_KEYS = List.of("studentid", "student_id", "studentId", "userid", "userId", "user_id");
    /** Trường mang MSSV (giữ ở chế độ mặc định); các trường còn lại của IDENTITY là tên hoặc liên hệ. */
    static final Set<String> CODE_KEYS = Set.of("student_code", "studentCode", "idnumber");
    static final Set<String> DROP_KEYS = Set.of("email", "username");
    public static final String PRESENTATION_HEADER = "X-Presentation-Mode";
    public static final String MISSING_CODE = "Thiếu MSSV";
    static final java.util.regex.Pattern MSSV = java.util.regex.Pattern.compile("^[0-9]{7}$");

    /**
     * Real export: the only activity signal is a hand-in, so teacher-side reason/legend texts built for
     * the access log are relabelled to say exactly that (longest phrases first).
     */
    static final List<String[]> RELABEL = List.of(
        new String[]{"Liên hệ để biết sinh viên có gặp khó khăn khi truy cập khóa học không",
            "Liên hệ để biết sinh viên có gặp khó khăn khi nộp bài hoặc làm bài kiểm tra không"},
        new String[]{"Không có sự kiện học tập trong 7 ngày", "Không nộp bài hoặc làm bài kiểm tra trong 7 ngày"},
        new String[]{"Không có hoạt động nào trong 7 ngày qua", "Không nộp bài hoặc làm bài kiểm tra nào trong 7 ngày qua"},
        new String[]{"Chưa từng truy cập khóa học", "Chưa từng nộp bài hoặc làm bài kiểm tra"},
        new String[]{"Chưa từng truy cập môn học", "Chưa từng nộp bài hoặc làm bài kiểm tra"},
        new String[]{"Không hoạt động 7–13 ngày", "Không nộp bài hoặc làm bài kiểm tra 7–13 ngày"},
        new String[]{"số sinh viên có hoạt động trong tuần", "số sinh viên có nộp bài hoặc làm bài kiểm tra trong tuần"},
        new String[]{"số hoạt động được hoàn thành trong tuần", "số hoạt động có chấm điểm được hoàn thành trong tuần"},
        new String[]{" ngày không truy cập", " ngày chưa nộp bài hoặc làm bài kiểm tra"},
        new String[]{" ngày chưa truy cập", " ngày chưa nộp bài hoặc làm bài kiểm tra"},
        new String[]{" ngày chưa hoạt động", " ngày chưa nộp bài hoặc làm bài kiểm tra"},
        new String[]{"Tiến độ học tập", "Tiến độ (theo hoạt động có chấm điểm)"});

    private final boolean on;
    private final boolean force;
    private final Map<Long, String> aliases = new ConcurrentHashMap<>();
    private final Map<String, String> byValue = new ConcurrentHashMap<>();
    private final java.util.concurrent.atomic.AtomicInteger counter = new java.util.concurrent.atomic.AtomicInteger();

    /** Reads the property directly: controller advice also loads in slice tests that have no DataProfile bean. */
    @org.springframework.beans.factory.annotation.Autowired
    public TeacherAnonymizer(@org.springframework.beans.factory.annotation.Value("${app.data-profile:demo}") String profile,
                             @org.springframework.beans.factory.annotation.Value("${app.privacy.force-anonymize:false}") boolean force) {
        this(new DataProfile(profile), force);
    }

    public TeacherAnonymizer(DataProfile profile) {
        this(profile, false);
    }

    public TeacherAnonymizer(DataProfile profile, boolean force) {
        this.on = profile.handInsOnly();
        this.force = force;
    }

    /** Ẩn danh "SV nn" cho yêu cầu này: máy chủ bắt buộc, hoặc ứng dụng xin (chế độ trình chiếu). */
    public boolean aliasFor(String presentationHeader) {
        return force || "on".equalsIgnoreCase(presentationHeader) || "true".equalsIgnoreCase(presentationHeader);
    }

    @Override
    public boolean supports(MethodParameter returnType, Class<? extends HttpMessageConverter<?>> converterType) {
        return on;
    }

    @Override
    public Object beforeBodyWrite(Object body, MethodParameter returnType, MediaType contentType,
                                  Class<? extends HttpMessageConverter<?>> converterType,
                                  ServerHttpRequest request, ServerHttpResponse response) {
        String path = request.getURI().getPath();
        if (path == null || !path.contains("/api/v1/dev/teachers/")) return body;
        return aliasFor(request.getHeaders().getFirst(PRESENTATION_HEADER)) ? anonymise(body) : codesOnly(body);
    }

    /** MSSV của một dòng: student_code/idnumber 7 chữ số; nếu dòng không mang mã thì tên đăng nhập 7 chữ số
     * (trên dữ liệu thật idnumber được điền đúng từ username 7 chữ số); không có thì "Thiếu MSSV". */
    static String codeOf(Map<?, ?> m, String fallbackValue) {
        for (String k : CODE_KEYS) {
            if (m.get(k) instanceof String c && MSSV.matcher(c.trim()).matches()) return c.trim();
        }
        boolean hasCodeKey = CODE_KEYS.stream().anyMatch(m::containsKey);
        if (!hasCodeKey && fallbackValue != null && MSSV.matcher(fallbackValue.trim()).matches()) return fallbackValue.trim();
        return MISSING_CODE;
    }

    /** Chế độ mặc định: deep copy, tên → MSSV của dòng, email/username → null, mã giữ nếu hợp lệ. */
    public Object codesOnly(Object v) {
        if (v instanceof Map<?, ?> m) {
            Map<Object, Object> out = new LinkedHashMap<>();
            for (Map.Entry<?, ?> e : m.entrySet()) {
                Object key = e.getKey();
                Object val = e.getValue();
                if (key instanceof String s && IDENTITY.contains(s) && val != null) {
                    if (DROP_KEYS.contains(s)) out.put(key, null);
                    else out.put(key, codeOf(m, CODE_KEYS.contains(s) ? null : String.valueOf(val)));
                } else {
                    out.put(key, codesOnly(val));
                }
            }
            return out;
        }
        if (v instanceof Collection<?> c) {
            List<Object> out = new ArrayList<>(c.size());
            for (Object o : c) out.add(codesOnly(o));
            return out;
        }
        if (v instanceof String str) return relabel(str);
        return v;
    }

    /** Deep copy with every identity field replaced by the student's alias. */
    public Object anonymise(Object v) {
        if (v instanceof Map<?, ?> m) {
            Long id = null;
            for (String k : ID_KEYS) {
                if (m.get(k) instanceof Number n) { id = n.longValue(); break; }
            }
            Map<Object, Object> out = new LinkedHashMap<>();
            for (Map.Entry<?, ?> e : m.entrySet()) {
                Object key = e.getKey();
                Object val = e.getValue();
                if (key instanceof String s && IDENTITY.contains(s) && val != null) {
                    out.put(key, DROP_KEYS.contains(s) ? null : alias(id, String.valueOf(val)));
                } else {
                    out.put(key, anonymise(val));
                }
            }
            return out;
        }
        if (v instanceof Collection<?> c) {
            List<Object> out = new ArrayList<>(c.size());
            for (Object o : c) out.add(anonymise(o));
            return out;
        }
        if (v instanceof String str) return relabel(str);
        return v;
    }

    static String relabel(String s) {
        String out = s;
        for (String[] r : RELABEL) out = out.replace(r[0], r[1]);
        // Any other "Tiến độ x" becomes graded-activity progress, never twice.
        return out.replaceAll("Tiến độ (?!\\(theo hoạt động có chấm điểm\\))", "Tiến độ (theo hoạt động có chấm điểm) ");
    }

    String alias(Long id, String value) {
        if (id != null) return aliases.computeIfAbsent(id, k -> next());
        return byValue.computeIfAbsent(value, k -> next());
    }

    private String next() {
        return String.format("SV %02d", counter.incrementAndGet());
    }
}
