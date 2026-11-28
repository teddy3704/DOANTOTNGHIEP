package com.dlu.lmsmobile.config;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.Optional;

/**
 * 28/11 (P1) — Mốc thời gian của dữ liệu ("data_as_of"), đọc MỘT lần lúc khởi động từ CSDL.
 *
 * <p>Nguồn duy nhất là hàm SQL {@code app.data_as_of_fixed()} (migration 2026-11-28_data_as_of.sql): giá trị cố
 * định khi CSDL là một bản xuất (real_v4: thời điểm sự kiện cuối cùng của nhật ký, 12/11/2026 20:51:03 giờ VN),
 * NULL khi dữ liệu theo thời gian thực. Các view {@code derived.*} dùng {@code app.data_as_of()} = cùng giá trị
 * (hoặc now()), nên Java và SQL tính tại cùng một thời điểm. CSDL chưa có hàm (demo, dev, v3) → giờ thực, như trước.
 * Đổi mốc trong CSDL thì khởi động lại backend.
 */
@Component
public class DataAsOf {
    private static final Logger log = LoggerFactory.getLogger(DataAsOf.class);

    private final Instant fixed;

    @Autowired
    public DataAsOf(JdbcTemplate jdbc) {
        this(read(jdbc));
    }

    DataAsOf(Instant fixed) {
        this.fixed = fixed;
        log.info("Đồng hồ dữ liệu: {}", fixed == null ? "giờ thực" : "cố định tại " + fixed);
    }

    public static DataAsOf live() {
        return new DataAsOf((Instant) null);
    }

    public static DataAsOf at(Instant fixed) {
        return new DataAsOf(fixed);
    }

    /** Mốc cố định của dữ liệu, rỗng khi dữ liệu theo thời gian thực. */
    public Optional<Instant> fixed() {
        return Optional.ofNullable(fixed);
    }

    static Instant read(JdbcTemplate jdbc) {
        try {
            Boolean exists = jdbc.queryForObject(
                "SELECT to_regprocedure('app.data_as_of_fixed()') IS NOT NULL", Boolean.class);
            if (!Boolean.TRUE.equals(exists)) return null;
            OffsetDateTime t = jdbc.queryForObject("SELECT app.data_as_of_fixed()", OffsetDateTime.class);
            return t == null ? null : t.toInstant();
        } catch (DataAccessException e) {
            log.warn("Không đọc được mốc dữ liệu ({}); dùng giờ thực", e.getClass().getSimpleName());
            return null;
        }
    }
}
