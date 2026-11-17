package com.dlu.lmsmobile.service;

import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;

import static com.dlu.lmsmobile.service.AccuracyBacktest.*;
import static org.junit.jupiter.api.Assertions.*;

/** Phần thuần của bộ chạy lại (giai đoạn 1): cùng hàm của ứng dụng, phép đếm và ngưỡng đạt. */
class AccuracyBacktestTest {

    @Test
    void scoreAndLevelAreExactlyTheAppRiskScoreOnRealData() {
        // 3 bài quá hạn (+30), chưa nộp 9 ngày (+25), không nộp trong 7 ngày (+10) = 65 → Đỏ.
        Signals s = new Signals(9, 3, 80.0, 0);
        assertEquals(65, score(s));
        assertEquals("RED", level(s));
        assertEquals(RiskScore.total(RiskScore.breakdown(9, 3, 80.0, 0, true)), score(s));
        // Không có bài quá hạn: không tính "lâu chưa nộp" (quy tắc dữ liệu thật) → chỉ tiến độ.
        assertEquals(25, score(new Signals(null, 0, 10.0, 0)));
        assertEquals("GREEN", level(new Signals(null, 0, 10.0, 0)));
        assertEquals("YELLOW", level(new Signals(2, 3, 90.0, 1)));
    }

    @Test
    void crosstabRatesRecallPrecisionAndFalseAlarms() {
        Crosstab x = new Crosstab(LEVELS);
        for (int i = 0; i < 8; i++) x.add("RED", true);
        for (int i = 0; i < 2; i++) x.add("RED", false);
        for (int i = 0; i < 3; i++) x.add("YELLOW", true);
        for (int i = 0; i < 7; i++) x.add("YELLOW", false);
        for (int i = 0; i < 1; i++) x.add("GREEN", true);
        for (int i = 0; i < 79; i++) x.add("GREEN", false);
        assertEquals(100, x.n());
        assertEquals(12, x.failures());
        assertEquals(0.8, x.failRate("RED"), 1e-9);
        assertEquals(0.12, x.baseFailRate(), 1e-9);
        assertEquals(11.0 / 12, x.recall(List.of("RED", "YELLOW")), 1e-9);
        assertEquals(11.0 / 20, x.precision(List.of("RED", "YELLOW")), 1e-9);
        assertEquals(9.0 / 88, x.falseAlarmRate(List.of("RED", "YELLOW")), 1e-9);
        assertNull(new Crosstab(LEVELS).failRate("RED"));
    }

    @Test
    void histogramCountsCaughtAndFalseAlarmsAtAnyCut() {
        ScoreHistogram h = new ScoreHistogram();
        h.add(70, true);
        h.add(55, true);
        h.add(55, false);
        h.add(10, false);
        h.add(150, true); // kẹp về 100
        assertArrayEquals(new long[] {2, 0, 3, 2}, h.at(60));
        assertArrayEquals(new long[] {3, 1, 3, 2}, h.at(50));
    }

    @Test
    void passMarkUsesGradepassElseFortyPercentAndMissingGradeFails() {
        assertEquals(5.0, passMark(0.0, 10.0, 5.0));
        assertEquals(4.0, passMark(0.0, 10.0, 0.0));
        assertEquals(40.0, passMark(0.0, 100.0, null));
        assertTrue(failed(null, 4.0));
        assertTrue(failed(3.99, 4.0));
        assertFalse(failed(4.0, 4.0));
    }

    @Test
    void cutoffsAreFractionsOfTheCourseDuration() {
        assertEquals(1000 + 300, cutoff(1000, 1900, 1.0 / 3));
        assertEquals(1000 + 450, cutoff(1000, 1900, 0.5));
    }

    @Test
    void forecastBandUsesTheAppEngine() {
        // Hai bài đều nhau, đã có 30% ở bài 1: cần 70% bài 2 để đạt 50% → Cần cố gắng.
        var items = List.of(
            new GradeForecastService.Item(1, "A", "assign", 1L, 9L, "K", null, 10.0, null, null, false, null, null, null),
            new GradeForecastService.Item(2, "B", "assign", 2L, 9L, "K", null, 10.0, null, null, false, null, null, null));
        var f = GradeForecastService.forecast(items, Map.of(1L, 30.0));
        assertEquals("EFFORT", GradeForecastService.passBand(f));
    }

    @Test
    void formattingIsVietnamese() {
        assertEquals("12,5%", pct(0.125));
        assertEquals("—", pct(null));
        assertEquals("3,0", fmt(3.0));
        assertEquals(2.5, median(List.of(1.0, 2.0, 3.0, 4.0)));
        assertEquals(4.0, percentile(List.of(1.0, 2.0, 3.0, 4.0), 0.95));
    }
}
