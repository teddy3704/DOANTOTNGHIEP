package com.dlu.lmsmobile.service;

import org.junit.jupiter.api.Test;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

/** TINH-GON (owner duyệt 13/11): dự báo dùng trọng số Moodle (aggregationcoef2) khi có, chia đều khi không. */
class GradeForecastWeightsTest {
    static Map<String, Object> row(long id, Object coef) {
        Map<String, Object> r = new HashMap<>();
        r.put("grade_item_id", id);
        r.put("activity_type", "assign");
        r.put("source_id", id);
        r.put("activity_name", "Bài " + id);
        r.put("category_id", 9L);
        r.put("grademax", 10.0);
        r.put("module_visible", true);
        r.put("coef", coef);
        return r;
    }

    @Test
    void moodleWeightsDriveTheShares() {
        // Bài 1 nặng 0,6, bài 2 nặng 0,2, bài 3 nặng 0,2 (chưa chuẩn hóa: 3/1/1).
        var items = GradeForecastService.items(List.of(row(1, 3.0), row(2, 1.0), row(3, 1.0)));
        var f = GradeForecastService.forecast(items, Map.of(1L, 50.0));
        assertEquals(0.6, f.items().get(0).weight(), 1e-9);
        assertEquals(30.0, f.gradedContribution(), 1e-9);
        assertEquals(0.4, f.remainingWeight(), 1e-9);
        // Cần (50 − 30) ÷ 0,4 = 50% ở hai bài còn lại; chia đều sẽ ra (50 − 16,7) ÷ 0,667 = 50% — khác ở mục tiêu khác:
        assertEquals(125.0, GradeForecastService.need(f, 80).need(), 1e-9);
        assertFalse(f.approximation());
        assertEquals("MOODLE_WEIGHTS", GradeForecastService.toJson(f).get("aggregation"));
    }

    @Test
    void noViewOrZeroWeightKeepsEqualShares() {
        var none = GradeForecastService.items(List.of(row(1, null), row(2, null)));
        assertEquals(0.5, GradeForecastService.forecast(none, Map.of()).items().get(0).weight(), 1e-9);
        assertEquals("MEAN_OF_GRADES_ASSUMED", GradeForecastService.toJson(GradeForecastService.forecast(none, Map.of())).get("aggregation"));
        // Một mục có trọng số 0: không đủ trọng số cho mọi mục → chia đều và gắn cờ ước lượng.
        var mixed = GradeForecastService.forecast(GradeForecastService.items(List.of(row(1, 2.0), row(2, 0.0))), Map.of());
        assertEquals(0.5, mixed.items().get(0).weight(), 1e-9);
        assertTrue(mixed.approximation());
    }
}
