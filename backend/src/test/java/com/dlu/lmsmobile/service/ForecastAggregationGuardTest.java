package com.dlu.lmsmobile.service;

import com.dlu.lmsmobile.repository.ForecastRepository;
import com.dlu.lmsmobile.repository.InsightsRepository;
import com.dlu.lmsmobile.repository.SchemaFeatures;
import com.dlu.lmsmobile.repository.TeacherRepository;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

/** 27/11 (C7): dự báo chỉ khi học phần dùng Natural + chỉ mục đã chấm + không drop/keep. */
class ForecastAggregationGuardTest {

    static Map<String, Object> cat(int aggregation, int onlyGraded, int droplow, int keephigh) {
        return Map.of("aggregation", aggregation, "aggregateonlygraded", onlyGraded, "droplow", droplow, "keephigh", keephigh);
    }

    @Test
    void defaultNaturalIsSupportedAndEmptySettingsKeepTheAssumption() {
        assertTrue(GradeForecastService.supportedAggregation(List.of(cat(13, 1, 0, 0))));
        assertTrue(GradeForecastService.supportedAggregation(List.of()));
    }

    @Test
    void anyOtherSettingIsNotSupported() {
        assertFalse(GradeForecastService.supportedAggregation(List.of(cat(10, 1, 0, 0))));   // điểm trung bình có trọng số
        assertFalse(GradeForecastService.supportedAggregation(List.of(cat(13, 0, 0, 0))));   // tính cả mục chưa chấm
        assertFalse(GradeForecastService.supportedAggregation(List.of(cat(13, 1, 1, 0))));   // bỏ điểm thấp
        assertFalse(GradeForecastService.supportedAggregation(List.of(cat(13, 1, 0, 2))));   // giữ điểm cao
        assertFalse(GradeForecastService.supportedAggregation(List.of(cat(13, 1, 0, 0), cat(11, 1, 0, 0))));
    }

    @Test
    void studentForecastReturnsNoDataWithReasonWhenUnsupported() {
        ForecastRepository repo = mock(ForecastRepository.class);
        InsightsRepository insights = mock(InsightsRepository.class);
        SchemaFeatures features = mock(SchemaFeatures.class);
        when(insights.isEnrolled(7L, 13L)).thenReturn(true);
        when(features.moodleExt()).thenReturn(true);
        when(repo.findAggregationSettings(13L)).thenReturn(List.of(cat(10, 1, 0, 0)));
        GradeForecastService s = new GradeForecastService(repo, insights, mock(TeacherRepository.class), features);
        Map<String, Object> out = s.studentForecast(7L, 13L);
        assertEquals(GradeForecastService.UNSUPPORTED_AGGREGATION, out.get("noDataReason"));
        assertEquals(0L, out.get("gradedCount"));
        verify(repo, never()).findCourseGradeItems(13L);
    }

    @Test
    void withoutMoodleExtTheGuardIsNotConsulted() {
        ForecastRepository repo = mock(ForecastRepository.class);
        InsightsRepository insights = mock(InsightsRepository.class);
        when(insights.isEnrolled(7L, 13L)).thenReturn(true);
        GradeForecastService s = new GradeForecastService(repo, insights, mock(TeacherRepository.class), mock(SchemaFeatures.class));
        Map<String, Object> out = s.studentForecast(7L, 13L);
        assertNull(out.get("noDataReason"));
        verify(repo, never()).findAggregationSettings(13L);
    }
}
