package com.dlu.lmsmobile.service;

import com.dlu.lmsmobile.exception.ConflictException;
import com.dlu.lmsmobile.exception.InvalidRequestException;
import com.dlu.lmsmobile.exception.ResourceNotFoundException;
import com.dlu.lmsmobile.repository.FlashcardReviewRepository;
import com.dlu.lmsmobile.repository.InsightsRepository;
import com.dlu.lmsmobile.repository.StudentRepository;
import com.dlu.lmsmobile.repository.StudyPlanRepository;
import com.dlu.lmsmobile.repository.StudySessionRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.dao.DuplicateKeyException;

import java.sql.Date;
import java.time.*;
import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

/** 23/11 (D3, C5): personal plan items linked to LMS tasks, duplicates, generate keeps them; idempotent sessions. */
@SuppressWarnings("unchecked")
class PersonalPlanServiceTest {
    static final ZoneId VN = ZoneId.of("Asia/Ho_Chi_Minh");
    static final Instant NOW = LocalDate.of(2026, 11, 16).atTime(8, 0).atZone(VN).toInstant();
    static final LocalDate TODAY = LocalDate.of(2026, 11, 16);

    StudentRepository students;
    StudyPlanRepository plans;
    StudyPlanService service;

    static Map<String, Object> task(String type, long id, String status, LocalDate due, String sourceStatus) {
        Map<String, Object> m = new HashMap<>();
        m.put("task_type", type);
        m.put("source_id", id);
        m.put("courseid", 13L);
        m.put("title", type + " " + id);
        m.put("task_status", status);
        m.put("due_time", due == null ? null : due.atTime(23, 59).atZone(VN).toEpochSecond());
        m.put("source_status", sourceStatus);
        m.put("coursemoduleid", 900L + id);
        return m;
    }

    static Map<String, Object> row(long id, LocalDate day, String type, Long sourceId, String status, String origin) {
        Map<String, Object> m = new HashMap<>();
        m.put("id", id);
        m.put("plan_date", Date.valueOf(day));
        m.put("source_type", type);
        m.put("source_id", sourceId);
        m.put("title", type + " " + sourceId);
        m.put("planned_minutes", 45);
        m.put("status", status);
        m.put("origin", origin);
        m.put("course_id", 13L);
        return m;
    }

    @BeforeEach
    void setup() {
        students = mock(StudentRepository.class);
        plans = mock(StudyPlanRepository.class);
        when(plans.supportsPersonalItems()).thenReturn(true);
        when(students.findAllTasks(205L)).thenReturn(List.of(
            task("assignment", 1, "pending", TODAY.plusDays(3), "new"),
            task("assignment", 3, "pending", TODAY.plusDays(3), "submitted")));
        when(students.findCoursesByUserId(205L)).thenReturn(List.of(Map.of("courseid", 13L)));
        StudyRecommendationService rec = mock(StudyRecommendationService.class);
        when(rec.overall(205L, 3)).thenReturn(Map.of("chapters", List.of()));
        FlashcardReviewRepository cards = mock(FlashcardReviewRepository.class);
        service = new StudyPlanService(students, cards, rec, plans, Clock.fixed(NOW, VN));
    }

    @Test
    void addFromTaskTakesTitleAndCourseFromTheTaskNotTheClient() {
        when(plans.insertManual(eq(205L), any(), any())).thenReturn(50L);
        when(plans.findOwned(205L, 50L)).thenReturn(List.of(row(50, TODAY.plusDays(1), "assign", 1L, "planned", "manual")));
        Map<String, Object> out = service.add(205L, Map.of("date", "2026-11-17", "minutes", 45,
            "sourceType", "assign", "sourceId", 1, "title", "client title ignored", "courseId", 999));
        ArgumentCaptor<StudyPlanRepository.NewItem> row = ArgumentCaptor.forClass(StudyPlanRepository.NewItem.class);
        verify(plans).insertManual(eq(205L), row.capture(), isNull());
        assertEquals("assignment 1", row.getValue().title());
        assertEquals(13L, row.getValue().courseId());
        assertEquals(1L, row.getValue().sourceId());
        assertEquals("manual", out.get("origin"));
        // Link to the task: current due time and LMS state, separate from the plan item status.
        Map<String, Object> lms = (Map<String, Object>) out.get("lms");
        assertEquals(Boolean.FALSE, lms.get("done"));
        assertEquals(901L, lms.get("courseModuleId"));
        assertEquals("planned", out.get("status"));
    }

    @Test
    void someoneElsesTaskIsNotFoundAndDoneTaskIsRefused() {
        assertThrows(ResourceNotFoundException.class, () -> service.add(205L,
            Map.of("date", "2026-11-17", "minutes", 45, "sourceType", "assign", "sourceId", 77)));
        ConflictException done = assertThrows(ConflictException.class, () -> service.add(205L,
            Map.of("date", "2026-11-17", "minutes", 45, "sourceType", "assign", "sourceId", 3)));
        assertEquals("PLAN_TASK_DONE", done.code());
        verify(plans, never()).insertManual(anyLong(), any(), any());
    }

    @Test
    void duplicatesAreRefusedOrNeedConfirmation() {
        when(plans.findOpenManualForSource(205L, "assign", 1L, TODAY))
            .thenReturn(List.of(row(40, TODAY.plusDays(1), "assign", 1L, "planned", "manual")));
        ConflictException same = assertThrows(ConflictException.class, () -> service.add(205L,
            Map.of("date", "2026-11-17", "minutes", 45, "sourceType", "assign", "sourceId", 1)));
        assertEquals("PLAN_DUPLICATE_SAME_DAY", same.code());
        ConflictException other = assertThrows(ConflictException.class, () -> service.add(205L,
            Map.of("date", "2026-11-18", "minutes", 45, "sourceType", "assign", "sourceId", 1)));
        assertEquals("PLAN_ALREADY_PLANNED", other.code());
        assertEquals(List.of("2026-11-17"), other.details().get("days"));
        verify(plans, never()).insertManual(anyLong(), any(), any());

        when(plans.insertManual(eq(205L), any(), any())).thenReturn(51L);
        when(plans.findOwned(205L, 51L)).thenReturn(List.of(row(51, TODAY.plusDays(2), "assign", 1L, "planned", "manual")));
        service.add(205L, Map.of("date", "2026-11-18", "minutes", 45, "sourceType", "assign", "sourceId", 1,
            "allowAnotherDay", true));
        verify(plans).insertManual(eq(205L), any(), isNull());
    }

    @Test
    void racingDuplicateFromTheUniqueIndexIsAConflict() {
        when(plans.insertManual(eq(205L), any(), any())).thenThrow(new DuplicateKeyException("uq"));
        ConflictException c = assertThrows(ConflictException.class, () -> service.add(205L,
            Map.of("date", "2026-11-17", "minutes", 45, "sourceType", "assign", "sourceId", 1)));
        assertEquals("PLAN_DUPLICATE_SAME_DAY", c.code());
    }

    @Test
    void personalItemNeedsTitleAndOwnCourse() {
        assertThrows(InvalidRequestException.class, () -> service.add(205L,
            Map.of("date", "2026-11-17", "minutes", 30, "sourceType", "custom", "title", "  ")));
        assertThrows(ResourceNotFoundException.class, () -> service.add(205L,
            Map.of("date", "2026-11-17", "minutes", 30, "sourceType", "custom", "title", "Ôn chương 3", "courseId", 99)));
        when(plans.insertManual(eq(205L), any(), any())).thenReturn(52L);
        when(plans.findOwned(205L, 52L)).thenReturn(List.of(row(52, TODAY.plusDays(1), "custom", null, "planned", "manual")));
        service.add(205L, Map.of("date", "2026-11-17", "minutes", 30, "sourceType", "custom",
            "title", " Ôn chương 3 ", "courseId", 13, "note", " slide 10-20 "));
        ArgumentCaptor<StudyPlanRepository.NewItem> row = ArgumentCaptor.forClass(StudyPlanRepository.NewItem.class);
        verify(plans).insertManual(eq(205L), row.capture(), eq("slide 10-20"));
        assertEquals("Ôn chương 3", row.getValue().title());
        assertNull(row.getValue().sourceId());
    }

    @Test
    void validationOfDayAndMinutes() {
        for (Map<String, Object> bad : List.<Map<String, Object>>of(
            Map.of("date", "2026-11-15", "minutes", 30, "sourceType", "custom", "title", "x"),   // past
            Map.of("date", "2026-12-17", "minutes", 30, "sourceType", "custom", "title", "x"),   // > 30 days
            Map.of("date", "17/11/2026", "minutes", 30, "sourceType", "custom", "title", "x"),
            Map.of("date", "2026-11-17", "minutes", 3, "sourceType", "custom", "title", "x"),
            Map.of("date", "2026-11-17", "minutes", 241, "sourceType", "custom", "title", "x"),
            Map.of("date", "2026-11-17", "minutes", 30, "sourceType", "resource", "title", "x"))) {
            assertThrows(InvalidRequestException.class, () -> service.add(205L, bad), bad.toString());
        }
    }

    @Test
    void withoutTheMigrationNothingIsWritten() {
        when(plans.supportsPersonalItems()).thenReturn(false);
        ConflictException c = assertThrows(ConflictException.class, () -> service.add(205L,
            Map.of("date", "2026-11-17", "minutes", 30, "sourceType", "custom", "title", "x")));
        assertEquals("PLAN_PERSONAL_UNAVAILABLE", c.code());
        verify(plans, never()).insertManual(anyLong(), any(), any());
    }

    @Test
    void editMovesAndMakesItManualOnlyWhenOpen() {
        when(plans.findOwned(205L, 60L)).thenReturn(List.of(row(60, TODAY, "assign", 1L, "planned", "auto")));
        service.update(205L, 60L, Map.of("date", "2026-11-19", "minutes", 60));
        verify(plans).updateManual(205L, 60L, LocalDate.of(2026, 11, 19), 60, "assign 1", null);

        when(plans.findOwned(205L, 61L)).thenReturn(List.of(row(61, TODAY, "assign", 1L, "done", "manual")));
        assertEquals("PLAN_ITEM_CLOSED", assertThrows(ConflictException.class,
            () -> service.update(205L, 61L, Map.of("minutes", 30))).code());
        when(plans.findOwned(205L, 62L)).thenReturn(List.of());
        assertThrows(ResourceNotFoundException.class, () -> service.update(205L, 62L, Map.of("minutes", 30)));
    }

    @Test
    void deleteOnlyOwnManualItems() {
        when(plans.findOwned(205L, 70L)).thenReturn(List.of(row(70, TODAY, "assign", 1L, "planned", "auto")));
        assertEquals("PLAN_ITEM_AUTO", assertThrows(ConflictException.class, () -> service.delete(205L, 70L)).code());
        when(plans.findOwned(205L, 71L)).thenReturn(List.of(row(71, TODAY, "custom", null, "planned", "manual")));
        service.delete(205L, 71L);
        verify(plans).deleteManual(205L, 71L);
        verify(plans, never()).deleteManual(205L, 70L);
    }

    @Test
    void generateCountsTheStudentsOwnOpenItemsAndNeverPlansTheTaskTwice() {
        // Manual item already covers the whole assignment 1 (45 of its 90 minutes estimate? estimate is per type).
        Map<String, Object> mine = row(80, TODAY, "assign", 1L, "planned", "manual");
        mine.put("planned_minutes", 90);
        when(plans.findRange(eq(205L), any(), any())).thenReturn(List.of(mine));
        service.generate(205L, 90);
        ArgumentCaptor<List<StudyPlanRepository.NewItem>> rows = ArgumentCaptor.forClass(List.class);
        verify(plans).replacePlanned(eq(205L), eq(TODAY), rows.capture());
        assertTrue(rows.getValue().stream().noneMatch(i -> Long.valueOf(1L).equals(i.sourceId())),
            "task already planned by the student is not added again");
        assertTrue(rows.getValue().stream().noneMatch(i -> TODAY.equals(i.planDate())),
            "today is full with the student's own 90 minutes");
    }

    @Test
    void weekShowsTheCurrentDueOfALinkedTaskAndItsLmsState() {
        when(plans.findRange(eq(205L), any(), any())).thenReturn(List.of(
            row(90, TODAY, "assign", 1L, "done", "manual"),
            row(91, TODAY, "assign", 3L, "planned", "manual"),
            row(92, TODAY, "assign", 8L, "planned", "manual")));
        Map<String, Object> out = service.get(205L, null, null);
        List<Map<String, Object>> items = (List<Map<String, Object>>) ((List<Map<String, Object>>) out.get("days"))
            .get(0).get("items");
        Map<String, Object> lms0 = (Map<String, Object>) items.get(0).get("lms");
        assertEquals("done", items.get(0).get("status"));
        assertEquals(Boolean.FALSE, lms0.get("done"), "ticked in the plan ≠ submitted on Moodle");
        assertEquals(TODAY.plusDays(3).atTime(23, 59).atZone(VN).toEpochSecond(), lms0.get("due"));
        assertEquals(Boolean.TRUE, ((Map<String, Object>) items.get(1).get("lms")).get("done"));
        assertEquals(Boolean.FALSE, items.get(2).get("lmsLinked"), "task no longer in the LMS list");
        assertEquals(Boolean.TRUE, out.get("personalItems"));
    }

    // ------------------------------------------------------------ C5 idempotent focus session

    @Test
    void resentFocusSessionReturnsTheSavedOneInsteadOfASecondRow() {
        StudySessionRepository sessions = mock(StudySessionRepository.class);
        InsightsRepository insights = mock(InsightsRepository.class);
        Instant now = LocalDate.of(2026, 11, 16).atTime(10, 0).atZone(VN).toInstant();
        StudySessionService s = new StudySessionService(sessions, plans, insights, students, Clock.fixed(now, VN));
        Instant start = now.minus(Duration.ofMinutes(30));
        Map<String, Object> body = Map.of("startedAt", start.toString(), "endedAt", now.minus(Duration.ofMinutes(5)).toString(),
            "focusMinutes", 25);
        when(sessions.findByStart(205L, start)).thenReturn(Optional.empty());
        when(sessions.insert(eq(205L), any(), any(), eq(start), any(), eq(25))).thenReturn(11L);
        assertEquals(Boolean.FALSE, s.record(205L, body).get("alreadySaved"));

        when(sessions.findByStart(205L, start)).thenReturn(Optional.of(Map.of("id", 11L)));
        Map<String, Object> again = s.record(205L, body);
        assertEquals(11L, again.get("id"));
        assertEquals(Boolean.TRUE, again.get("alreadySaved"));
        verify(sessions, times(1)).insert(anyLong(), any(), any(), any(), any(), anyInt());
    }

    @Test
    void concurrentDuplicateHitsTheUniqueIndexAndReturnsTheWinner() {
        StudySessionRepository sessions = mock(StudySessionRepository.class);
        InsightsRepository insights = mock(InsightsRepository.class);
        Instant now = LocalDate.of(2026, 11, 16).atTime(10, 0).atZone(VN).toInstant();
        StudySessionService s = new StudySessionService(sessions, plans, insights, students, Clock.fixed(now, VN));
        Instant start = now.minus(Duration.ofMinutes(30));
        when(sessions.findByStart(205L, start)).thenReturn(Optional.empty(), Optional.of(Map.of("id", 12L)));
        when(sessions.insert(anyLong(), any(), any(), any(), any(), anyInt())).thenThrow(new DuplicateKeyException("uq"));
        Map<String, Object> out = s.record(205L, Map.of("startedAt", start.toString(),
            "endedAt", now.toString(), "focusMinutes", 25));
        assertEquals(12L, out.get("id"));
        assertEquals(Boolean.TRUE, out.get("alreadySaved"));
    }
}
