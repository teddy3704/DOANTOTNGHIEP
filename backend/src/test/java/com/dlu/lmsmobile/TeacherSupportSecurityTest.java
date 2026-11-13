package com.dlu.lmsmobile;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.controller.TeacherSupportController;
import com.dlu.lmsmobile.security.*;
import com.dlu.lmsmobile.service.TeacherSupportService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.security.servlet.UserDetailsServiceAutoConfiguration;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.util.Map;

import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/** TINH-GON: tab "Cần hỗ trợ" behind the real filter chain: chỉ đúng giảng viên đó xem được danh sách của mình. */
@WebMvcTest(controllers = TeacherSupportController.class,
        excludeAutoConfiguration = UserDetailsServiceAutoConfiguration.class,
        properties = {"app.jwt.secret=isolated-test-only-secret-not-for-runtime-1234",
                "app.demo-auth.enabled=true", "app.demo-auth.student-id=205",
                "app.demo-auth.teacher-id=102", "server.address=127.0.0.1"})
@ActiveProfiles("local-development")
@Import({SecurityConfig.class, JwtAuthenticationFilter.class, JwtTokenProvider.class, LocalDevelopmentSettings.class, DataProfile.class})
class TeacherSupportSecurityTest {
    @Autowired MockMvc mvc;
    @Autowired JwtTokenProvider tokens;
    @MockBean TeacherSupportService support;

    @Test
    void anonymousIs401OtherTeacherAndStudentAre403OwnerGetsTheList() throws Exception {
        when(support.support(102L)).thenReturn(Map.of("students", java.util.List.of()));
        mvc.perform(get("/api/v1/dev/teachers/102/support")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/dev/teachers/102/support")
                .header("Authorization", "Bearer " + tokens.generateToken(103L, "TEACHER")))
            .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/dev/teachers/102/support")
                .header("Authorization", "Bearer " + tokens.generateToken(102L, "STUDENT")))
            .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/dev/teachers/102/support")
                .header("Authorization", "Bearer " + tokens.generateToken(102L, "TEACHER")))
            .andExpect(status().isOk()).andExpect(jsonPath("$.students").isArray());
        verify(support, times(1)).support(anyLong());
    }
}
