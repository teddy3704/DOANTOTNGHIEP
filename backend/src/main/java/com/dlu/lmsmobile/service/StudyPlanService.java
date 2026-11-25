package com.dlu.lmsmobile.service;

import com.dlu.lmsmobile.exception.InvalidRequestException;
import com.dlu.lmsmobile.exception.ResourceNotFoundException;
import com.dlu.lmsmobile.repository.FlashcardReviewRepository;
import com.dlu.lmsmobile.repository.StudentRepository;
import com.dlu.lmsmobile.repository.StudyPlanRepository;
import com.dlu.lmsmobile.service.StudyPlanner.*;
import org.springframework.stereotype.Service;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.*;

import static com.dlu.lmsmobile.service.Values.*;

/** V2-N6: builds the weekly plan from LMS tasks, due flashcards (N5) and suggestions (N2). */
@Service
public class StudyPlanService {
    static final Set<String> STATUSES = Set.of("planned", "done", "skipped");
    static final int SUGGESTIONS = 3;

    private final StudentRepository students;
    private final FlashcardReviewRepository cards;
    private final StudyRecommendationService recommendations;
    private final StudyPlanRepository plans;
    private final Clock clock;

    public StudyPlanService(StudentRepository students, FlashcardReviewRepository cards,
                            StudyRecommendationService recommendations, StudyPlanRepository plans, Clock clock) {
        this.students = students;
        this.cards = cards;
        this.recommendations = recommendations;
        this.plans = plans;
        this.clock = clock;
    }

    private LocalDate today() {
        return LocalDate.now(clock);
    }

    private ZoneId zone() {
        return clock.getZone();
    }

    /** Pending LMS tasks: not completed/submitted/finished, overdue or due within 14 days. */
    List<Task> lmsTasks(Long userId, LocalDate today) {
        List<Task> out = new ArrayList<>();
        LocalDate limit = today.plusDays(StudyPlanner.LOOKAHEAD_DAYS);
        for (Map<String, Object> r : students.findAllTasks(userId)) {
            String type = str(r.get("task_type"));
            String status = str(r.get("task_status"));
            boolean assign = "assignment".equals(type) || "assign".equals(type);
            boolean done = "completed".equals(status)
                || (assign && "submitted".equals(str(r.get("source_status"))))
                || ("quiz".equals(type) && "finished".equals(str(r.get("quiz_state"))));
            if (done || !("pending".equals(status) || "overdue".equals(status))) continue;
            long dueEpoch = lng(r.get("due_time"));
            if (dueEpoch <= 0) continue; // no deadline: nothing to plan against
            LocalDate due = Instant.ofEpochSecond(dueEpoch).atZone(zone()).toLocalDate();
            boolean overdue = Instant.ofEpochSecond(dueEpoch).isBefore(clock.instant());
            if (!overdue && due.isAfter(limit)) continue;
            String sourceType = assign ? "assign" : "quiz";
            out.add(new Task(sourceType, lng(r.get("source_id")), lng(r.get("courseid")), str(r.get("title")), due,
                overdue ? Kind.OVERDUE : Kind.DEADLINE, StudyPlanner.estimate(sourceType)));
        }
        return out;
    }

    @SuppressWarnings("unchecked")
    List<Task> suggestionTasks(Long userId) {
        List<Task> out = new ArrayList<>();
        Map<String, Object> r = recommendations.overall(userId, SUGGESTIONS);
        for (Map<String, Object> ch : (List<Map<String, Object>>) r.getOrDefault("chapters", List.of())) {
            List<Map<String, Object>> sug = (List<Map<String, Object>>) ch.getOrDefault("suggestions", List.of());
            if (sug.isEmpty()) continue;
            Map<String, Object> s = sug.get(0);
            Long moduleId = s.get("courseModuleId") instanceof Number n ? n.longValue() : null;
            out.add(new Task("resource", moduleId, ch.get("courseId") instanceof Number n ? n.longValue() : null,
                "Ôn lại: " + str(s.get("activityName")), null, Kind.SUGGESTION, StudyPlanner.RESOURCE_MINUTES));
        }
        return out;
    }

    public Map<String, Object> generate(Long userId, Object dailyMinutes) {
        int budget = budget(dailyMinutes);
        LocalDate today = today();
        List<Task> tasks = new ArrayList<>(lmsTasks(userId, today));
        int due = cards.findDue(userId, null, clock.instant()).size();
        if (due > 0) {
            tasks.add(new Task("flashcards", null, null, "Ôn " + due + " thẻ ghi nhớ", today, Kind.FLASHCARDS,
                StudyPlanner.flashcardMinutes(due)));
        }
        tasks.addAll(suggestionTasks(userId));

        // Items already done stay; their minutes count against the day and against the task.
        // 23/11: so do the student's own open items (they are kept by replacePlanned), so the automatic
        // plan neither double-books the day nor schedules a task the student already planned.
        Map<LocalDate, Integer> used = new HashMap<>();
        Map<String, Integer> doneMinutes = new HashMap<>();
        for (Map<String, Object> r : plans.findRange(userId, today.minusDays(StudyPlanner.LOOKAHEAD_DAYS),
                today.plusDays(StudyPlanner.HORIZON_DAYS - 1L))) {
            boolean manualOpen = "manual".equals(str(r.get("origin"))) && "planned".equals(str(r.get("status")));
            if (manualOpen) {
                LocalDate d = date(r.get("plan_date"));
                if (d == null || d.isBefore(today)) continue;
                int m = (int) lng(r.get("planned_minutes"));
                used.merge(d, m, Integer::sum);
                if (r.get("source_id") != null) {
                    doneMinutes.merge(str(r.get("source_type")) + ":" + r.get("source_id"), m, Integer::sum);
                }
                continue;
            }
            if (!"done".equals(str(r.get("status")))) continue;
            int m = (int) lng(r.get("planned_minutes"));
            LocalDate d = date(r.get("plan_date"));
            if (d != null && !d.isBefore(today)) used.merge(d, m, Integer::sum);
            // Flashcard review is a daily task: only today's done review counts against today's review
            // (otherwise regenerating would add a second "Ôn N thẻ" next to the one already ticked).
            boolean cards = "flashcards".equals(str(r.get("source_type")));
            if (!cards || today.equals(d)) {
                doneMinutes.merge(str(r.get("source_type")) + ":" + r.get("source_id"), m, Integer::sum);
            }
        }
        Plan plan = StudyPlanner.plan(today, budget, tasks, used, doneMinutes);
        List<StudyPlanRepository.NewItem> rows = new ArrayList<>();
        for (Item i : plan.items()) {
            String title = i.parts() > 1 ? i.title() + " (phần " + i.part() + "/" + i.parts() + ")" : i.title();
            rows.add(new StudyPlanRepository.NewItem(i.courseId(), i.date(), i.sourceType(), i.sourceId(),
                truncate(title), i.minutes()));
        }
        plans.replacePlanned(userId, today, rows);
        Map<String, Object> out = week(userId, today, today.plusDays(StudyPlanner.HORIZON_DAYS - 1L), budget);
        out.put("overloaded", plan.overloaded().stream().map(o -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("title", o.title());
            m.put("courseId", o.courseId());
            m.put("sourceType", o.sourceType());
            m.put("due", o.due() == null ? null : o.due().toString());
            m.put("minutes", o.minutes());
            return m;
        }).toList());
        out.put("deferred", plan.deferred());
        return out;
    }

    public Map<String, Object> get(Long userId, String from, String to) {
        LocalDate f = parse(from, today());
        LocalDate t = parse(to, f.plusDays(StudyPlanner.HORIZON_DAYS - 1L));
        if (t.isBefore(f) || t.toEpochDay() - f.toEpochDay() > 31) throw new InvalidRequestException("Khoảng ngày không hợp lệ");
        return week(userId, f, t, null);
    }

    public Map<String, Object> setStatus(Long userId, Long id, Object status) {
        if (!(status instanceof String s) || !STATUSES.contains(s)) {
            throw new InvalidRequestException("status phải là một trong " + STATUSES);
        }
        if (plans.updateStatus(userId, id, s) == 0) throw new ResourceNotFoundException("Plan item not found");
        return withLms(userId, item(plans.findOwned(userId, id).get(0)));
    }

    // ------------------------------------------------------------------ 23/11 (D3) personal items

    static final int MIN_MINUTES = 5;
    static final int MAX_MINUTES = 240;
    static final int MAX_DAYS_AHEAD = 30;
    static final int MAX_NOTE = 500;

    private void requirePersonal() {
        if (!plans.supportsPersonalItems()) {
            // Without the origin column a generate would delete the item: refuse instead of losing it later.
            throw new com.dlu.lmsmobile.exception.ConflictException("PLAN_PERSONAL_UNAVAILABLE", Map.of(
                "message", "Cơ sở dữ liệu này chưa nâng cấp cho kế hoạch cá nhân (migration 2026-11-23)."));
        }
    }

    private LocalDate planDate(Object v) {
        if (!(v instanceof String s) || s.isBlank()) throw new InvalidRequestException("Thiếu ngày (yyyy-MM-dd)");
        LocalDate d = parse(s, null);
        LocalDate today = today();
        if (d.isBefore(today) || d.isAfter(today.plusDays(MAX_DAYS_AHEAD))) {
            throw new InvalidRequestException("Ngày phải từ hôm nay đến " + MAX_DAYS_AHEAD + " ngày tới");
        }
        return d;
    }

    private static int planMinutes(Object v) {
        if (!(v instanceof Integer m) || m < MIN_MINUTES || m > MAX_MINUTES) {
            throw new InvalidRequestException("Thời lượng phải từ " + MIN_MINUTES + " đến " + MAX_MINUTES + " phút");
        }
        return m;
    }

    private static String note(Object v) {
        if (v == null) return null;
        if (!(v instanceof String s)) throw new InvalidRequestException("Ghi chú không hợp lệ");
        String t = s.strip();
        if (t.length() > MAX_NOTE) throw new InvalidRequestException("Ghi chú tối đa " + MAX_NOTE + " ký tự");
        return t.isEmpty() ? null : t;
    }

    private static String customTitle(Object v) {
        if (!(v instanceof String s) || s.isBlank()) throw new InvalidRequestException("Hãy nhập nội dung cần học");
        String t = s.strip();
        if (t.length() > 255) throw new InvalidRequestException("Nội dung tối đa 255 ký tự");
        return t;
    }

    private static boolean isAssign(String type) {
        return "assignment".equals(type) || "assign".equals(type);
    }

    private static boolean lmsDone(Map<String, Object> r) {
        String type = str(r.get("task_type"));
        return "completed".equals(str(r.get("task_status")))
            || (isAssign(type) && "submitted".equals(str(r.get("source_status"))))
            || ("quiz".equals(type) && "finished".equals(str(r.get("quiz_state"))));
    }

    /** The student's own LMS task row by plan source (assign/quiz + source id); empty when not theirs. */
    private Optional<Map<String, Object>> ownTask(Long userId, String sourceType, Long sourceId) {
        for (Map<String, Object> r : students.findAllTasks(userId)) {
            String type = str(r.get("task_type"));
            String st = isAssign(type) ? "assign" : "quiz".equals(type) ? "quiz" : null;
            if (sourceType.equals(st) && r.get("source_id") != null && lng(r.get("source_id")) == sourceId) {
                return Optional.of(r);
            }
        }
        return Optional.empty();
    }

    /**
     * Adds an item to the student's plan: from an LMS task (title/course come from the task, never from
     * the client) or a personal study item. Duplicates: the same task twice on one day is refused
     * (PLAN_DUPLICATE_SAME_DAY); the same task on another day needs {@code allowAnotherDay=true}
     * (PLAN_ALREADY_PLANNED lists the days it is already on).
     */
    public Map<String, Object> add(Long userId, Map<String, Object> body) {
        requirePersonal();
        if (body == null) throw new InvalidRequestException("Thiếu nội dung");
        LocalDate day = planDate(body.get("date"));
        int minutes = planMinutes(body.get("minutes"));
        String note = note(body.get("note"));
        Object typeValue = body.getOrDefault("sourceType", "custom");
        if (!(typeValue instanceof String type) || !Set.of("assign", "quiz", "custom").contains(type)) {
            throw new InvalidRequestException("sourceType phải là assign, quiz hoặc custom");
        }
        StudyPlanRepository.NewItem row;
        if ("custom".equals(type)) {
            Long courseId = body.get("courseId") == null ? null : idOf(body.get("courseId"));
            if (courseId != null && students.findCoursesByUserId(userId).stream()
                    .noneMatch(c -> c.get("courseid") != null && lng(c.get("courseid")) == courseId)) {
                throw new ResourceNotFoundException("Course not found");
            }
            row = new StudyPlanRepository.NewItem(courseId, day, "custom", null, customTitle(body.get("title")), minutes);
        } else {
            Long sourceId = idOf(body.get("sourceId"));
            if (sourceId == null) throw new InvalidRequestException("Thiếu sourceId");
            Map<String, Object> task = ownTask(userId, type, sourceId)
                .orElseThrow(() -> new ResourceNotFoundException("Task not found"));
            if (lmsDone(task)) {
                throw new com.dlu.lmsmobile.exception.ConflictException("PLAN_TASK_DONE", Map.of(
                    "message", "Việc này đã hoàn thành trên LMS."));
            }
            List<String> days = plans.findOpenManualForSource(userId, type, sourceId, today()).stream()
                .map(r -> String.valueOf(date(r.get("plan_date")))).toList();
            if (days.contains(day.toString())) {
                throw new com.dlu.lmsmobile.exception.ConflictException("PLAN_DUPLICATE_SAME_DAY", Map.of(
                    "message", "Việc này đã có trong kế hoạch ngày này.", "days", days));
            }
            if (!days.isEmpty() && !Boolean.TRUE.equals(body.get("allowAnotherDay"))) {
                throw new com.dlu.lmsmobile.exception.ConflictException("PLAN_ALREADY_PLANNED", Map.of(
                    "message", "Việc này đã có trong kế hoạch.", "days", days));
            }
            row = new StudyPlanRepository.NewItem(lng(task.get("courseid")), day, type, sourceId,
                truncate(str(task.get("title"))), minutes);
        }
        long id;
        try {
            id = plans.insertManual(userId, row, note);
        } catch (org.springframework.dao.DuplicateKeyException e) {
            throw new com.dlu.lmsmobile.exception.ConflictException("PLAN_DUPLICATE_SAME_DAY", Map.of(
                "message", "Việc này đã có trong kế hoạch ngày này."));
        }
        return withLms(userId, item(plans.findOwned(userId, id).get(0)));
    }

    /** Moves/resizes an item (and the title/note of a personal one). The item becomes the student's own. */
    public Map<String, Object> update(Long userId, Long id, Map<String, Object> body) {
        requirePersonal();
        if (body == null) throw new InvalidRequestException("Thiếu nội dung");
        List<Map<String, Object>> rows = plans.findOwned(userId, id);
        if (rows.isEmpty()) throw new ResourceNotFoundException("Plan item not found");
        Map<String, Object> current = rows.get(0);
        if (!"planned".equals(str(current.get("status")))) {
            throw new com.dlu.lmsmobile.exception.ConflictException("PLAN_ITEM_CLOSED", Map.of(
                "message", "Chỉ sửa được việc chưa xong; hãy khôi phục việc trước."));
        }
        LocalDate day = body.containsKey("date") ? planDate(body.get("date")) : date(current.get("plan_date"));
        int minutes = body.containsKey("minutes") ? planMinutes(body.get("minutes"))
            : (int) lng(current.get("planned_minutes"));
        String title = str(current.get("title"));
        if ("custom".equals(str(current.get("source_type"))) && body.containsKey("title")) {
            title = customTitle(body.get("title"));
        }
        String note = body.containsKey("note") ? note(body.get("note")) : (String) current.get("note");
        try {
            plans.updateManual(userId, id, day, minutes, title, note);
        } catch (org.springframework.dao.DuplicateKeyException e) {
            throw new com.dlu.lmsmobile.exception.ConflictException("PLAN_DUPLICATE_SAME_DAY", Map.of(
                "message", "Việc này đã có trong kế hoạch ngày này."));
        }
        return withLms(userId, item(plans.findOwned(userId, id).get(0)));
    }

    /** Removes one of the student's own items. Automatic items are skipped (status), not deleted. */
    public void delete(Long userId, Long id) {
        requirePersonal();
        List<Map<String, Object>> rows = plans.findOwned(userId, id);
        if (rows.isEmpty()) throw new ResourceNotFoundException("Plan item not found");
        if (!"manual".equals(str(rows.get(0).get("origin")))) {
            throw new com.dlu.lmsmobile.exception.ConflictException("PLAN_ITEM_AUTO", Map.of(
                "message", "Việc do kế hoạch tự động tạo: dùng Bỏ qua."));
        }
        plans.deleteManual(userId, id);
    }

    private Map<String, Object> withLms(Long userId, Map<String, Object> item) {
        if (item.get("sourceId") != null && Set.of("assign", "quiz").contains(item.get("sourceType"))) {
            Map<String, Map<String, Object>> tasks = taskIndex(userId);
            enrich(item, tasks);
        }
        return item;
    }

    private Map<String, Map<String, Object>> taskIndex(Long userId) {
        Map<String, Map<String, Object>> out = new HashMap<>();
        for (Map<String, Object> r : students.findAllTasks(userId)) {
            String type = str(r.get("task_type"));
            String st = isAssign(type) ? "assign" : "quiz".equals(type) ? "quiz" : null;
            if (st != null && r.get("source_id") != null) out.put(st + ":" + lng(r.get("source_id")), r);
        }
        return out;
    }

    /**
     * Link to the LMS task: its CURRENT due time (a moved deadline shows here, the item keeps its id) and
     * its LMS state. "lmsDone" (submitted/finished on Moodle) is separate from the plan item's own status
     * ("done" = the student ticked their study session).
     */
    private static void enrich(Map<String, Object> item, Map<String, Map<String, Object>> tasks) {
        Map<String, Object> t = tasks.get(item.get("sourceType") + ":" + item.get("sourceId"));
        if (t == null) {
            item.put("lmsLinked", false);
            return;
        }
        Map<String, Object> lms = new LinkedHashMap<>();
        long due = lng(t.get("due_time"));
        lms.put("due", due > 0 ? due : null);
        lms.put("done", lmsDone(t));
        lms.put("taskStatus", str(t.get("task_status")));
        lms.put("courseModuleId", t.get("coursemoduleid") instanceof Number n ? n.longValue() : null);
        lms.put("moodlePath", t.get("moodle_path"));
        item.put("lmsLinked", true);
        item.put("lms", lms);
    }

    private static Long idOf(Object v) {
        if (v == null) return null;
        if (v instanceof Integer i && i > 0) return i.longValue();
        if (v instanceof Long l && l > 0) return l;
        throw new InvalidRequestException("Mã không hợp lệ");
    }

    /** Days from..to with items and used minutes; budget inferred when not given (smallest option ≥ busiest day). */
    Map<String, Object> week(Long userId, LocalDate from, LocalDate to, Integer budget) {
        Map<LocalDate, List<Map<String, Object>>> byDay = new TreeMap<>();
        for (LocalDate d = from; !d.isAfter(to); d = d.plusDays(1)) byDay.put(d, new ArrayList<>());
        List<Map<String, Object>> rows = plans.findRange(userId, from, to);
        boolean linked = rows.stream().anyMatch(r -> r.get("source_id") != null
            && Set.of("assign", "quiz").contains(str(r.get("source_type"))));
        Map<String, Map<String, Object>> tasks = linked ? taskIndex(userId) : Map.of();
        for (Map<String, Object> r : rows) {
            LocalDate d = date(r.get("plan_date"));
            if (d == null || !byDay.containsKey(d)) continue;
            Map<String, Object> it = item(r);
            if (linked && it.get("sourceId") != null && Set.of("assign", "quiz").contains(it.get("sourceType"))) {
                enrich(it, tasks);
            }
            byDay.get(d).add(it);
        }
        int busiest = 0;
        List<Map<String, Object>> days = new ArrayList<>();
        for (Map.Entry<LocalDate, List<Map<String, Object>>> e : byDay.entrySet()) {
            int planned = 0, done = 0;
            for (Map<String, Object> i : e.getValue()) {
                if ("skipped".equals(i.get("status"))) continue;
                int m = (int) i.get("minutes");
                planned += m;
                if ("done".equals(i.get("status"))) done += m;
            }
            busiest = Math.max(busiest, planned);
            Map<String, Object> d = new LinkedHashMap<>();
            d.put("date", e.getKey().toString());
            d.put("plannedMinutes", planned);
            d.put("doneMinutes", done);
            d.put("items", e.getValue());
            days.add(d);
        }
        if (budget == null) {
            final int b = busiest;
            budget = StudyPlanner.BUDGETS.stream().filter(x -> x >= b).findFirst().orElse(StudyPlanner.BUDGETS.get(3));
        }
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("from", from.toString());
        out.put("to", to.toString());
        out.put("today", today().toString());
        out.put("dailyMinutes", budget);
        out.put("days", days);
        // Whether the student may add/edit/delete their own items on this database (migration 2026-11-23).
        out.put("personalItems", plans.supportsPersonalItems());
        return out;
    }

    private static Map<String, Object> item(Map<String, Object> r) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", lng(r.get("id")));
        m.put("date", String.valueOf(date(r.get("plan_date"))));
        m.put("courseId", r.get("course_id") instanceof Number n ? n.longValue() : null);
        m.put("sourceType", str(r.get("source_type")));
        m.put("sourceId", r.get("source_id") instanceof Number n ? n.longValue() : null);
        m.put("title", str(r.get("title")));
        m.put("minutes", (int) lng(r.get("planned_minutes")));
        m.put("status", str(r.get("status")));
        m.put("origin", r.get("origin") == null ? "auto" : str(r.get("origin")));
        if (r.get("note") != null) m.put("note", str(r.get("note")));
        return m;
    }

    static int budget(Object v) {
        if (v instanceof Integer i && StudyPlanner.BUDGETS.contains(i)) return i;
        throw new InvalidRequestException("dailyMinutes phải là một trong " + StudyPlanner.BUDGETS);
    }

    private static LocalDate parse(String s, LocalDate fallback) {
        if (s == null || s.isBlank()) return fallback;
        try {
            return LocalDate.parse(s);
        } catch (RuntimeException e) {
            throw new InvalidRequestException("Ngày phải theo dạng yyyy-MM-dd");
        }
    }

    private static String truncate(String s) {
        if (s == null) return "Việc học";
        return s.length() <= 255 ? s : s.substring(0, 252) + "...";
    }
}
