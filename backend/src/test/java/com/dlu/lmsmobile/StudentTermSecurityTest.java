package com.dlu.lmsmobile;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.controller.StudentTermController;
import com.dlu.lmsmobile.portal.StudentTermService;
import com.dlu.lmsmobile.security.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.security.servlet.UserDetailsServiceAutoConfiguration;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;
import java.util.Map;

import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/** HỌC KỲ: sinh viên A không lấy được học kỳ và học phần của sinh viên B. */
@WebMvcTest(controllers = StudentTermController.class,
        excludeAutoConfiguration = UserDetailsServiceAutoConfiguration.class,
        properties = {"app.jwt.secret=isolated-test-only-secret-not-for-runtime-1234",
                "app.demo-auth.enabled=true", "app.demo-auth.student-id=205",
                "app.demo-auth.teacher-id=102", "server.address=127.0.0.1"})
@ActiveProfiles("local-development")
@Import({SecurityConfig.class, JwtAuthenticationFilter.class, JwtTokenProvider.class, LocalDevelopmentSettings.class, DataProfile.class})
class StudentTermSecurityTest {
    @Autowired MockMvc mvc;
    @Autowired JwtTokenProvider tokens;
    @MockBean StudentTermService terms;

    @Test
    void onlyTheStudentThemselfGetsTheirTerms() throws Exception {
        when(terms.terms(205L)).thenReturn(Map.of("terms", List.of()));
        mvc.perform(get("/api/v1/dev/students/205/terms")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/dev/students/205/terms")
                .header("Authorization", "Bearer " + tokens.generateToken(201L, "STUDENT")))
            .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/dev/students/205/terms")
                .header("Authorization", "Bearer " + tokens.generateToken(205L, "TEACHER")))
            .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/dev/students/205/terms")
                .header("Authorization", "Bearer " + tokens.generateToken(205L, "STUDENT")))
            .andExpect(status().isOk()).andExpect(jsonPath("$.terms").isArray());
        verify(terms, times(1)).terms(anyLong());
    }
}
