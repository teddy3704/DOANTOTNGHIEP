package com.dlu.lmsmobile.service;

import java.util.*;

/**
 * TINH-GON giai đoạn 1: chạy lại cảnh báo sớm và dự báo qua môn "giữa khóa" rồi so với kết quả cuối khóa.
 *
 * <p>Phần này thuần (không đụng CSDL): nhận tín hiệu đã dựng lại tại thời điểm T và gọi ĐÚNG các hàm
 * ứng dụng đang chạy ({@link RiskScore#breakdown}, {@link LearningHealthService#level},
 * {@link GradeForecastService#forecast}, {@link GradeForecastService#passBand}). Mọi bảng kết quả chỉ là
 * số đếm tổng; không có mã sinh viên, user id hay tên khóa nào đi ra khỏi lớp này.
 */
final class AccuracyBacktest {
    private AccuracyBacktest() {
    }

    /** Tín hiệu của một lượt sinh viên trong khóa tại T. {@code daysSinceLast} null = chưa từng nộp trước T. */
    record Signals(Integer daysSinceLast, long overdue, Double progress, long events7d) {
    }

    /** Điểm theo dõi tại T, dữ liệu thật (chỉ có tín hiệu nộp bài: handInsOnly = true như ứng dụng). */
    static int score(Signals s) {
        return RiskScore.total(RiskScore.breakdown(s.daysSinceLast(), s.overdue(), s.progress(), s.events7d(), true));
    }

    /** GREEN / YELLOW / RED theo đúng ngưỡng của ứng dụng. */
    static String level(Signals s) {
        return LearningHealthService.level(score(s));
    }

    static final List<String> LEVELS = List.of("RED", "YELLOW", "GREEN");

    /** Bảng chéo nhãn × (Đạt, Không đạt), giữ thứ tự nhãn. */
    static final class Crosstab {
        final List<String> labels;
        final Map<String, long[]> cells = new LinkedHashMap<>();

        Crosstab(List<String> labels) {
            this.labels = labels;
            for (String l : labels) cells.put(l, new long[2]);
        }

        void add(String label, boolean failed) {
            cells.computeIfAbsent(label, k -> new long[2])[failed ? 1 : 0]++;
        }

        long pass(String l) {
            return cells.getOrDefault(l, new long[2])[0];
        }

        long fail(String l) {
            return cells.getOrDefault(l, new long[2])[1];
        }

        long total(String l) {
            return pass(l) + fail(l);
        }

        long n() {
            return cells.values().stream().mapToLong(c -> c[0] + c[1]).sum();
        }

        long failures() {
            return cells.values().stream().mapToLong(c -> c[1]).sum();
        }

        /** Tỉ lệ không đạt trong nhóm, null khi nhóm rỗng. */
        Double failRate(String l) {
            return total(l) == 0 ? null : (double) fail(l) / total(l);
        }

        Double baseFailRate() {
            return n() == 0 ? null : (double) failures() / n();
        }

        /** Trong số em không đạt, tỉ lệ đã nằm ở một trong các nhóm {@code flagged}. */
        Double recall(Collection<String> flagged) {
            long f = failures();
            return f == 0 ? null : (double) flagged.stream().mapToLong(this::fail).sum() / f;
        }

        /** Trong số em được gắn một trong các nhóm {@code flagged}, tỉ lệ thật sự không đạt. */
        Double precision(Collection<String> flagged) {
            long t = flagged.stream().mapToLong(this::total).sum();
            return t == 0 ? null : (double) flagged.stream().mapToLong(this::fail).sum() / t;
        }

        /** Trong số em đạt, tỉ lệ bị gắn nhầm một trong các nhóm {@code flagged}. */
        Double falseAlarmRate(Collection<String> flagged) {
            long p = cells.values().stream().mapToLong(c -> c[0]).sum();
            return p == 0 ? null : (double) flagged.stream().mapToLong(this::pass).sum() / p;
        }
    }

    /** Phân bố điểm theo dõi (0..100) theo kết quả, để xét ngưỡng khác mà không lưu từng dòng. */
    static final class ScoreHistogram {
        final long[] pass = new long[RiskScore.MAX + 1], fail = new long[RiskScore.MAX + 1];

        void add(int score, boolean failed) {
            (failed ? fail : pass)[Math.max(0, Math.min(RiskScore.MAX, score))]++;
        }

        /** {bắt được: số em không đạt có điểm ≥ cut, báo nhầm: số em đạt có điểm ≥ cut, tổng không đạt, tổng đạt}. */
        long[] at(int cut) {
            long caught = 0, wrong = 0, f = 0, p = 0;
            for (int s = 0; s <= RiskScore.MAX; s++) {
                f += fail[s];
                p += pass[s];
                if (s >= cut) {
                    caught += fail[s];
                    wrong += pass[s];
                }
            }
            return new long[] {caught, wrong, f, p};
        }
    }

    /** Ngưỡng đạt của điểm tổng khóa: gradepass nếu &gt; 0, nếu không 40% thang điểm (4,0/10). */
    static double passMark(Double grademin, Double grademax, Double gradepass) {
        if (gradepass != null && gradepass > 0) return gradepass;
        double min = grademin == null ? 0 : grademin;
        double max = grademax == null ? 10 : grademax;
        return min + 0.4 * (max - min);
    }

    /** Không đạt = không có điểm tổng khóa, hoặc điểm dưới ngưỡng. */
    static boolean failed(Double finalgrade, double passMark) {
        return finalgrade == null || finalgrade + GradeForecastService.EPS < passMark;
    }

    /** Mốc T = bắt đầu + phần {@code fraction} thời lượng khóa (giây epoch). */
    static long cutoff(long start, long end, double fraction) {
        return start + Math.round((end - start) * fraction);
    }

    static double median(List<Double> values) {
        if (values.isEmpty()) return Double.NaN;
        List<Double> s = new ArrayList<>(values);
        Collections.sort(s);
        int n = s.size();
        return n % 2 == 1 ? s.get(n / 2) : (s.get(n / 2 - 1) + s.get(n / 2)) / 2.0;
    }

    static double percentile(List<Double> values, double p) {
        if (values.isEmpty()) return Double.NaN;
        List<Double> s = new ArrayList<>(values);
        Collections.sort(s);
        int idx = (int) Math.ceil(p * s.size()) - 1;
        return s.get(Math.max(0, Math.min(s.size() - 1, idx)));
    }

    /** "12,3%" kiểu Việt Nam; "—" khi không xác định. */
    static String pct(Double v) {
        if (v == null || v.isNaN()) return "—";
        return String.format(Locale.ROOT, "%.1f%%", v * 100).replace('.', ',');
    }

    static String fmt(double v) {
        if (Double.isNaN(v)) return "—";
        return String.format(Locale.ROOT, "%.1f", v).replace('.', ',');
    }
}
