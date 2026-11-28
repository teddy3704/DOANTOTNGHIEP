package com.dlu.lmsmobile.service;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * TINH-GON 3.1: "Làm gì để lên mức tốt hơn", tính bằng chính {@link RiskScore} (không đổi quy tắc chấm).
 *
 * <p>Mỗi kịch bản giả định sinh viên nộp thêm k bài quá hạn hôm nay: số bài quá hạn giảm k, ngày chưa nộp
 * về 0, số lượt nộp trong 7 ngày tăng k, và mỗi bài nộp được tính là một hoạt động hoàn thành (tiến độ tăng).
 * Khi không còn bài quá hạn mà tiến độ thấp, kịch bản là hoàn thành thêm n hoạt động. Chỉ giữ những kịch bản
 * làm đổi mức (Đỏ → Vàng, → Xanh), ít việc nhất trước.
 */
public final class RiskImprovement {
    private RiskImprovement() {
    }

    /** Ngưỡng lấy từ code để ứng dụng không gõ cứng chữ. */
    public static Map<String, Object> thresholds() {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("watch", RiskScore.WATCH);
        m.put("needsSupport", RiskScore.NEEDS_SUPPORT);
        m.put("max", RiskScore.MAX);
        return m;
    }

    static int rank(int score) {
        return score >= RiskScore.NEEDS_SUPPORT ? 2 : score >= RiskScore.WATCH ? 1 : 0;
    }

    static String levelName(int rank) {
        return switch (rank) {
            case 2 -> "Đỏ";
            case 1 -> "Vàng";
            default -> "Xanh";
        };
    }

    static int score(Object inactive, long overdue, Double progress, long events7d, boolean handInsOnly) {
        return RiskScore.total(RiskScore.breakdown(inactive, overdue, progress, events7d, handInsOnly));
    }

    static Double progressAfter(long completed, long total, long more, Double current) {
        if (total <= 0) return current;
        return Math.min(100.0, (completed + more) * 100.0 / total);
    }

    /**
     * Kịch bản ít việc nhất để lên từng mức tốt hơn. {@code completed}/{@code total}: hoạt động đã hoàn thành
     * và tổng hoạt động được theo dõi (để tính lại tiến độ); total ≤ 0 thì tiến độ giữ nguyên.
     */
    public static List<Map<String, Object>> improvements(Object inactive, long overdue, Double progress, long events7d,
                                                         long completed, long total, boolean handInsOnly) {
        int now = score(inactive, overdue, progress, events7d, handInsOnly);
        int fromRank = rank(now);
        List<Map<String, Object>> out = new ArrayList<>();
        if (fromRank == 0) return out;
        int reached = fromRank;
        for (long k = 1; k <= overdue && reached > 0; k++) {
            int after = score(0, overdue - k, progressAfter(completed, total, k, progress), events7d + k, handInsOnly);
            if (rank(after) < reached) {
                reached = rank(after);
                out.add(item("SUBMIT_OVERDUE", k, overdue, now, after,
                    (k == overdue ? "Nộp cả " + overdue : "Nộp " + k + " trong " + overdue) + " bài quá hạn"));
            }
        }
        // Còn tiến độ thấp sau khi đã nộp hết bài quá hạn (hoặc không có bài quá hạn): hoàn thành thêm hoạt động.
        if (reached > 0 && total > 0) {
            long base = completed + overdue;
            for (long n = 1; base + n <= total && reached > 0; n++) {
                int after = score(0, 0, progressAfter(completed, total, overdue + n, progress),
                    events7d + overdue + n, handInsOnly);
                if (rank(after) < reached) {
                    reached = rank(after);
                    String prefix = overdue > 0 ? "Nộp cả " + overdue + " bài quá hạn và hoàn thành thêm " : "Hoàn thành thêm ";
                    out.add(item("RAISE_PROGRESS", overdue + n, overdue, now, after, prefix + n + " hoạt động có chấm điểm"));
                }
            }
        }
        return out;
    }

    private static Map<String, Object> item(String code, long count, long overdue, int from, int to, String what) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("code", code);
        m.put("count", count);
        m.put("overdue", overdue);
        m.put("scoreFrom", from);
        m.put("scoreTo", to);
        m.put("levelFrom", levelName(rank(from)));
        m.put("levelTo", levelName(rank(to)));
        // 23/11: câu chữ tự nhiên (không nói "điểm giảm từ … xuống …"); con số vẫn có ở scoreFrom/scoreTo cho phần Cách tính.
        m.put("title", what + " thì sẽ chuyển lên mức " + levelName(rank(to)) + ".");
        // 27/11 (C1): phần điều kiện riêng — client ghép câu từ action + levelTo thay vì cắt chuỗi title
        // (cắt theo " thì điểm" từng làm hiện "… thì sẽ chuyển lên mức Xanh. để lên mức Xanh.").
        m.put("action", what);
        return m;
    }
}
