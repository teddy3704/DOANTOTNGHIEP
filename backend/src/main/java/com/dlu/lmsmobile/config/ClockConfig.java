package com.dlu.lmsmobile.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;

import java.time.Clock;
import java.time.ZoneId;

/**
 * Clocks. The zone defines what "today", a "day" and a "week" mean for streaks, heatmaps and weekly
 * trends (Vietnam local time).
 *
 * <p>28/11 (P1) — two clocks:
 * <ul>
 *   <li>{@code dataClock}: "now" of the LMS data. On a fixed export (real_v4) it stands still at the export time
 *   ({@link DataAsOf}), so risk levels, overdue counts, "N days without a hand-in", class insights and teacher
 *   support give the same result whatever day they run, and agree with the {@code derived} views (which read
 *   {@code app.data_as_of()}). On live data it is the system clock.</li>
 *   <li>{@code analyticsClock} (primary, wall clock): everything the user does in the app now — login lockout,
 *   caches, study sessions, weekly plan, goals, flashcards, attendance taking, notifications.</li>
 * </ul>
 */
@Configuration
public class ClockConfig {
    public static final ZoneId ANALYTICS_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    public static final String DATA_CLOCK = "dataClock";

    @Bean
    @Primary
    public Clock analyticsClock() {
        return Clock.system(ANALYTICS_ZONE);
    }

    @Bean(DATA_CLOCK)
    public Clock dataClock(DataAsOf asOf) {
        return asOf.fixed().map(t -> Clock.fixed(t, ANALYTICS_ZONE)).orElseGet(() -> Clock.system(ANALYTICS_ZONE));
    }
}
