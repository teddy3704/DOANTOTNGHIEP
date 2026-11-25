package com.dlu.lmsmobile.service;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.repository.TeachingRepository;
import org.junit.jupiter.api.Test;

import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

/** 23/11 (E): class progress comparison keeps classes with different data coverage apart. */
@SuppressWarnings("unchecked")
class ClassComparisonTest {
    static Map<String, Object> cls(long id, String code, String term, String scope, long students) {
        Map<String, Object> r = new HashMap<>();
        r.put("courseid", id);
        r.put("course_name", "Lớp " + id);
        r.put("course_code", code);
        r.put("term_key", term);
        r.put("term_source", "DANH_MUC");
        r.put("data_scope", scope);
        r.put("student_count", students);
        r.put("roles", "editingteacher");
        return r;
    }

    static Map<String, Object> prog(long id, long with, double avg, long tracked) {
        Map<String, Object> r = new HashMap<>();
        r.put("courseid", id);
        r.put("with_progress", with);
        r.put("avg_progress", avg);
        r.put("tracked", tracked);
        r.put("all_done", 1L);
        r.put("half", 1L);
        r.put("below_half", with - 2);
        return r;
    }

    @Test
    void groupsByCoverageWithDenominatorsAndRespectsScope() {
        TeachingRepository repo = mock(TeachingRepository.class);
        when(repo.classes(7L)).thenReturn(List.of(
            cls(1, "CT01", "HK1 2026-2027", "DAY_DU", 40),
            cls(2, "CT01", "HK1 2026-2027", "DAY_DU", 40),
            cls(3, "CT02", "HK1 2026-2027", "DAY_DU", 40),
            cls(4, "CT01", "HK1 2026-2027", "CHI_GHI_DANH", 60),
            cls(5, null, "HK2 2025-2026", "DAY_DU", 30),
            cls(6, "CT01", "HK1 2026-2027", "DAY_DU", 20)));
        when(repo.progressByClass(7L)).thenReturn(List.of(
            prog(1, 38, 72.4, 6),     // 95% coverage
            prog(2, 30, 81.0, 6),     // 75%
            prog(3, 10, 99.0, 4),     // 25% → low coverage, never above class 2 in "comparable"
            prog(5, 25, 50.0, 3),
            prog(6, 0, 0.0, 0)));     // no graded activity
        when(repo.latestLmsActivity()).thenReturn(1_794_000_000L);
        TeachingClassService s = new TeachingClassService(repo, DataProfile.real());

        Map<String, Object> out = s.comparison(7L, "HK1 2026-2027", null);
        List<Map<String, Object>> comparable = (List<Map<String, Object>>) out.get("comparable");
        assertEquals(List.of(2L, 1L), comparable.stream().map(r -> r.get("courseId")).toList(), "sorted by progress");
        assertEquals(30L, comparable.get(0).get("withProgress"));
        assertEquals(40L, comparable.get(0).get("roster"));
        assertEquals(75.0, comparable.get(0).get("coverage"));
        List<Map<String, Object>> low = (List<Map<String, Object>>) out.get("lowCoverage");
        assertEquals(List.of(3L), low.stream().map(r -> r.get("courseId")).toList());
        List<Map<String, Object>> none = (List<Map<String, Object>>) out.get("noData");
        assertEquals(Set.of(4L, 6L), new HashSet<>(none.stream().map(r -> r.get("courseId")).toList()));
        assertEquals("ROSTER_ONLY", none.stream().filter(r -> r.get("courseId").equals(4L)).findFirst().orElseThrow().get("reason"));
        assertFalse(none.stream().anyMatch(r -> r.containsKey("averageProgress")), "no number for classes without data");
        assertEquals(1_794_000_000L, out.get("dataAsOf"));
        assertEquals(50, out.get("minCoverage"));
        assertTrue(((String) out.get("basis")).contains("nộp bài"));
        // Class of another term is outside the scope; terms list still offers it.
        assertTrue(((List<Map<String, Object>>) out.get("terms")).stream().anyMatch(t -> "HK2 2025-2026".equals(t.get("key"))));

        Map<String, Object> bySubject = s.comparison(7L, "HK1 2026-2027", "CT02");
        assertEquals(List.of(3L), ((List<Map<String, Object>>) bySubject.get("lowCoverage")).stream()
            .map(r -> r.get("courseId")).toList());
        assertTrue(((List<?>) bySubject.get("comparable")).isEmpty());
    }
}
