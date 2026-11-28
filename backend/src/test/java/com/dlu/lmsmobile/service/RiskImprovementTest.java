package com.dlu.lmsmobile.service;

import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

/** TINH-GON 3.1: kịch bản lên mức tốt hơn tính bằng chính RiskScore. */
class RiskImprovementTest {

    @Test
    void submittingOverdueWorkStepsDownLevelByLevelWithRiskScoreNumbers() {
        // Dữ liệu thật: 3 bài quá hạn (+30), chưa nộp 20 ngày (+40), 0 lượt nộp 7 ngày (+10), tiến độ 50% (+10) = 90 → Đỏ.
        // 10 hoạt động, đã xong 5.
        List<Map<String, Object>> s = RiskImprovement.improvements(20, 3, 50.0, 0, 5, 10, true);
        assertEquals(90, s.get(0).get("scoreFrom"));
        // Nộp 1 bài: còn 2 quá hạn (+15), tiến độ 60% (0), ngày chưa nộp 0, 1 lượt nộp → 15 → Xanh luôn.
        assertEquals(1, s.size());
        assertEquals(1L, s.get(0).get("count"));
        assertEquals(15, s.get(0).get("scoreTo"));
        assertEquals("Xanh", s.get(0).get("levelTo"));
        assertEquals("Nộp 1 trong 3 bài quá hạn thì sẽ chuyển lên mức Xanh.", s.get(0).get("title"));
        // 27/11 (C1): phần điều kiện riêng, không kèm mức đích (client tự ghép, không cắt chuỗi).
        assertEquals("Nộp 1 trong 3 bài quá hạn", s.get(0).get("action"));
        assertEquals(RiskScore.total(RiskScore.breakdown(0, 2, 60.0, 1, true)), s.get(0).get("scoreTo"));
    }

    @Test
    void redToYellowThenGreenWhenProgressStaysLow() {
        // 4 quá hạn (+30), chưa từng nộp (+40), 0 lượt nộp (+10), tiến độ 0/20 (+25) = 100 (kẹp) → Đỏ.
        List<Map<String, Object>> s = RiskImprovement.improvements(null, 4, 0.0, 0, 0, 20, true);
        assertEquals("Vàng", s.get(0).get("levelTo"));   // 1 bài: 3 quá hạn (+30) + tiến độ 5% (+25) = 55 → Vàng
        assertEquals(55, s.get(0).get("scoreTo"));
        assertEquals("Xanh", s.get(s.size() - 1).get("levelTo"));
        int last = (Integer) s.get(s.size() - 1).get("scoreTo");
        assertTrue(last < RiskScore.WATCH);
    }

    @Test
    void greenHasNoScenarioAndThresholdsComeFromCode() {
        assertEquals(List.of(), RiskImprovement.improvements(1, 0, 90.0, 2, 9, 10, true));
        assertEquals(Map.of("watch", 30, "needsSupport", 60, "max", 100), RiskImprovement.thresholds());
    }

    @Test
    void onlyLowProgressSuggestsCompletingActivities() {
        // Không quá hạn, tiến độ 2/10 = 20% (+25), demo: chưa vào 8 ngày (+25), 0 sự kiện (+10) = 60 → Đỏ.
        List<Map<String, Object>> s = RiskImprovement.improvements(8, 0, 20.0, 0, 2, 10, false);
        assertFalse(s.isEmpty());
        assertEquals("RAISE_PROGRESS", s.get(0).get("code"));
        assertTrue(((String) s.get(0).get("title")).startsWith("Hoàn thành thêm 1 hoạt động có chấm điểm"));
    }
}
