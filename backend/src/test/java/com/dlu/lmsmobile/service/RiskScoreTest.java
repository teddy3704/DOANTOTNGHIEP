package com.dlu.lmsmobile.service;

import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

/** TINH-GON 4: các trường hợp kiểm thử (test case) tiêu biểu của điểm theo dõi, dữ liệu thật (chỉ có tín hiệu nộp bài). */
class RiskScoreTest {
    static int points(List<Map<String, Object>> b, String code) {
        return b.stream().filter(r -> code.equals(r.get("code"))).mapToInt(r -> ((Number) r.get("points")).intValue()).sum();
    }

    @Test
    void fourteenDaysWithoutHandInAdds40ThirteenAdds25() {
        assertEquals(40, points(RiskScore.breakdown(14, 1, 90.0, 1, true), "INACTIVE"));
        assertEquals(25, points(RiskScore.breakdown(13, 1, 90.0, 1, true), "INACTIVE"));
        assertEquals(0, points(RiskScore.breakdown(6, 1, 90.0, 1, true), "INACTIVE"));
        assertEquals(40, points(RiskScore.breakdown(null, 1, 90.0, 1, true), "INACTIVE"), "chưa từng nộp");
    }

    @Test
    void threeOverdueIsThirtyPointsAndWithTheUsualSilenceItIsRed() {
        // 3 bài quá hạn một mình: +30 = đúng ngưỡng Vàng.
        assertEquals("YELLOW", LearningHealthService.level(RiskScore.total(RiskScore.breakdown(1, 3, 90.0, 1, true))));
        // 3 bài quá hạn và đã 7 ngày không nộp gì: +30 +25 +10 = 65 → Đỏ.
        int s = RiskScore.total(RiskScore.breakdown(7, 3, 90.0, 0, true));
        assertEquals(65, s);
        assertEquals("RED", LearningHealthService.level(s));
    }

    @Test
    void withoutOverdueWorkSilenceIsNotAReasonOnRealData() {
        var b = RiskScore.breakdown(30, 0, 90.0, 0, true);
        assertEquals(0, RiskScore.total(b));
        assertFalse(b.toString().contains("đăng nhập"));
    }

    @Test
    void cutOffsAreInclusiveAndScoreIsCappedAt100() {
        assertEquals("on_track", RiskScore.group(29));
        assertEquals("watch", RiskScore.group(30));
        assertEquals("watch", RiskScore.group(59));
        assertEquals("needs_support", RiskScore.group(60));
        assertEquals(100, RiskScore.total(RiskScore.breakdown(null, 5, 0.0, 0, true)));
    }
}
