package com.dlu.lmsmobile.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;

/** 24/11: việc có hạn trên LMS trước ngày mở lớp (due_unclear) không bị tính quá hạn nhưng vẫn có trong tổng. */
class TaskDistributionTest {

    @Test
    void dueUnclearCountedApartAndInTotal() {
        Map<String, Object> out = ClassInsightsService.taskDistribution(List.of(
            Map.of("task_status", "completed", "tasks", 5L),
            Map.of("task_status", "pending", "tasks", 2L),
            Map.of("task_status", "overdue", "tasks", 3L),
            Map.of("task_status", "due_unclear", "tasks", 4L)));
        assertThat(out.get("overdue")).isEqualTo(3L);
        assertThat(out.get("dueUnclear")).isEqualTo(4L);
        assertThat(out.get("total")).isEqualTo(14L);
    }
}
