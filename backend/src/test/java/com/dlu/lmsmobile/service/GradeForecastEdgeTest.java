package com.dlu.lmsmobile.service;

import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

/** TINH-GON 4: điểm 0 khác chưa có điểm, và nhóm dự báo ở đúng các giá trị biên 60 / 85 / 100. */
class GradeForecastEdgeTest {
    static GradeForecastService.Item item(long id) {
        return new GradeForecastService.Item(id, "B" + id, "assign", id, 9L, "K", null, 10.0, null, null, false, null, null, null);
    }

    @Test
    void zeroIsAGradeButMissingIsStillToCome() {
        var items = List.of(item(1), item(2));
        var zero = GradeForecastService.forecast(items, Map.of(1L, 0.0));
        var none = GradeForecastService.forecast(items, Map.of());
        assertEquals(1, zero.gradedCount());
        assertEquals(0.0, zero.current());
        assertEquals(0.5, zero.remainingWeight(), 1e-9);
        assertEquals(0, none.gradedCount());
        assertNull(none.current());
        assertEquals(1.0, none.remainingWeight(), 1e-9);
        // Bài 0 điểm đã chiếm một nửa: cần 100% bài còn lại để đạt 50%.
        assertEquals(100.0, GradeForecastService.need(zero, 50).need(), 1e-9);
    }

    /** Hai bài đều nhau, ngưỡng 50%: điểm bài 1 = s → cần (50 − s/2) ÷ 0,5 = 100 − s ở bài 2. */
    static String bandWithFirstScore(double s) {
        return GradeForecastService.passBand(GradeForecastService.forecast(List.of(item(1), item(2)), Map.of(1L, s)));
    }

    @Test
    void bandsAtTheExactBoundaries() {
        assertEquals("SAFE", bandWithFirstScore(40.0));          // cần 60 → An toàn (≤ 60)
        assertEquals("EFFORT", bandWithFirstScore(39.9));        // cần 60,1
        assertEquals("EFFORT", bandWithFirstScore(15.0));        // cần 85 → Cần cố gắng (≤ 85)
        assertEquals("HIGH_RISK", bandWithFirstScore(14.9));     // cần 85,1
        assertEquals("HIGH_RISK", bandWithFirstScore(0.0));      // cần 100 → Nguy cơ cao (≤ 100)
        assertEquals("SURE_PASS", bandWithFirstScore(100.0));    // cần 0 → Chắc qua
        var three = List.of(item(1), item(2), item(3));
        assertEquals("NOT_FEASIBLE", GradeForecastService.passBand(
            GradeForecastService.forecast(three, Map.of(1L, 0.0, 2L, 10.0))), "cần 140% > 100");
    }
}
