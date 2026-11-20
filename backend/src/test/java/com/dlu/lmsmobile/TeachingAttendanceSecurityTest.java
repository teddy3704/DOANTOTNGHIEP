package com.dlu.lmsmobile;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.controller.StudentAttendanceController;
import com.dlu.lmsmobile.controller.TeacherAttendanceController;
import com.dlu.lmsmobile.controller.TeachingClassController;
import com.dlu.lmsmobile.exception.ConflictException;
import com.dlu.lmsmobile.exception.ForbiddenException;
import com.dlu.lmsmobile.security.*;
import com.dlu.lmsmobile.service.AttendanceService;
import com.dlu.lmsmobile.service.TeachingClassService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.security.servlet.UserDetailsServiceAutoConfiguration;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.util.Map;

import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/**
 * 21/11 — "Lớp tôi dạy" và điểm danh sau filter chain thật: path id phải là principal, vai trò đúng; lớp/buổi không
 * thuộc phân công → 403 NOT_YOUR_CLASS; xung đột phiên bản → 409 với mã; sinh viên chỉ đọc điểm danh của mình.
 */
@WebMvcTest(controllers = {TeachingClassController.class, TeacherAttendanceController.class, StudentAttendanceController.class},
        excludeAutoConfiguration = UserDetailsServiceAutoConfiguration.class,
        properties = {"app.jwt.secret=isolated-test-only-secret-not-for-runtime-1234",
                "app.demo-auth.enabled=true", "app.demo-auth.student-id=205",
                "app.demo-auth.teacher-id=102", "server.address=127.0.0.1"})
@ActiveProfiles("local-development")
@Import({SecurityConfig.class, JwtAuthenticationFilter.class, JwtTokenProvider.class, LocalDevelopmentSettings.class, DataProfile.class})
class TeachingAttendanceSecurityTest {
    @Autowired MockMvc mvc;
    @Autowired JwtTokenProvider tokens;
    @MockBean TeachingClassService classes;
    @MockBean AttendanceService attendance;

    String bearer(long id, String role) {
        return "Bearer " + tokens.generateToken(id, role);
    }

    @Test
    void classListOnlyForTheSignedInTeacher() throws Exception {
        when(classes.summary(eq(102L), any(), any(), any())).thenReturn(Map.of("totals", Map.of()));
        mvc.perform(get("/api/v1/dev/teachers/102/classes/summary")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/dev/teachers/102/classes/summary").header("Authorization", bearer(103, "TEACHER")))
            .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/dev/teachers/102/classes/summary").header("Authorization", bearer(102, "STUDENT")))
            .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/dev/teachers/102/classes/summary").header("Authorization", bearer(102, "TEACHER")))
            .andExpect(status().isOk());
        verify(classes, times(1)).summary(eq(102L), any(), any(), any());
    }

    @Test
    void aClassNotTaughtIsForbiddenWithACodeEvenForTheRightTeacher() throws Exception {
        when(classes.students(eq(102L), eq(999L), any(), any(), any(), anyInt(), anyInt(), anyBoolean()))
            .thenThrow(new ForbiddenException("NOT_YOUR_CLASS"));
        mvc.perform(get("/api/v1/dev/teachers/102/classes/999/students").header("Authorization", bearer(102, "TEACHER")))
            .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("NOT_YOUR_CLASS"));
        when(attendance.create(eq(102L), eq(999L), any())).thenThrow(new ForbiddenException("NOT_YOUR_CLASS"));
        mvc.perform(post("/api/v1/dev/teachers/102/classes/999/attendance/sessions")
                .header("Authorization", bearer(102, "TEACHER")).contentType(MediaType.APPLICATION_JSON)
                .content("{\"requestId\":\"0f8fad5b-d9cb-469f-a165-70867728950e\",\"date\":\"2026-11-21\"}"))
            .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("NOT_YOUR_CLASS"));
    }

    @Test
    void writesAsAnotherTeacherOrStudentNeverReachTheService() throws Exception {
        String body = "{\"requestId\":\"0f8fad5b-d9cb-469f-a165-70867728950e\",\"version\":1,\"marks\":[{\"userId\":5,\"status\":\"PRESENT\"}]}";
        mvc.perform(put("/api/v1/dev/teachers/102/attendance/sessions/1/marks").header("Authorization", bearer(103, "TEACHER"))
                .contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isForbidden());
        mvc.perform(put("/api/v1/dev/teachers/102/attendance/sessions/1/marks").header("Authorization", bearer(205, "STUDENT"))
                .contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isForbidden());
        verify(attendance, never()).save(anyLong(), anyLong(), any());
    }

    @Test
    void versionConflictIs409WithTheCurrentVersion() throws Exception {
        when(attendance.save(eq(102L), eq(1L), any()))
            .thenThrow(new ConflictException("VERSION_CONFLICT", Map.of("currentVersion", 4)));
        mvc.perform(put("/api/v1/dev/teachers/102/attendance/sessions/1/marks").header("Authorization", bearer(102, "TEACHER"))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"requestId\":\"0f8fad5b-d9cb-469f-a165-70867728950e\",\"version\":3,\"marks\":[]}"))
            .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("VERSION_CONFLICT"))
            .andExpect(jsonPath("$.currentVersion").value(4));
    }

    @Test
    void studentReadsOnlyOwnAttendance() throws Exception {
        when(attendance.student(205L)).thenReturn(Map.of("courses", java.util.List.of()));
        mvc.perform(get("/api/v1/dev/students/206/attendance").header("Authorization", bearer(205, "STUDENT")))
            .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/dev/students/205/attendance").header("Authorization", bearer(205, "TEACHER")))
            .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/dev/students/205/attendance").header("Authorization", bearer(205, "STUDENT")))
            .andExpect(status().isOk());
        verify(attendance, times(1)).student(205L);
    }
}
