package com.dlu.lmsmobile;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.config.RealResponseCache;
import com.dlu.lmsmobile.controller.LoginController;
import com.dlu.lmsmobile.controller.StudentHealthController;
import com.dlu.lmsmobile.controller.StudentWeeklyReportController;
import com.dlu.lmsmobile.security.JwtAuthenticationFilter;
import com.dlu.lmsmobile.security.JwtTokenProvider;
import com.dlu.lmsmobile.security.LocalDevelopmentSettings;
import com.dlu.lmsmobile.security.SecurityConfig;
import com.dlu.lmsmobile.security.auth.AuthConfig;
import com.dlu.lmsmobile.service.LearningHealthService;
import com.dlu.lmsmobile.service.WeeklyReportService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.security.servlet.UserDetailsServiceAutoConfiguration;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

/**
 * GIẢNG VIÊN 13/11: the real response cache behind the real security chain. Signing in no longer
 * empties it, and another user's read is still refused before any cached answer is served.
 */
@WebMvcTest(controllers = {LoginController.class, StudentHealthController.class, StudentWeeklyReportController.class},
        excludeAutoConfiguration = UserDetailsServiceAutoConfiguration.class,
        properties = {"app.jwt.secret=isolated-test-only-secret-not-for-runtime-1234", "server.address=127.0.0.1",
            "app.data-profile=real"})
@Import({SecurityConfig.class, JwtAuthenticationFilter.class, JwtTokenProvider.class, LocalDevelopmentSettings.class, DataProfile.class,
        AuthConfig.class, LoginApiTest.Clocks.class, RealResponseCache.class})
class RealCacheSecurityTest {
    static final String PW = "Sv205-test-only";

    @DynamicPropertySource
    static void accounts(DynamicPropertyRegistry r) {
        String hash = new BCryptPasswordEncoder(4).encode(PW);
        r.add("app.auth.local.enabled", () -> "true");
        r.add("app.auth.local.users[0].login", () -> "2312005");
        r.add("app.auth.local.users[0].user-id", () -> "205");
        r.add("app.auth.local.users[0].role", () -> "STUDENT");
        r.add("app.auth.local.users[0].bcrypt", () -> hash);
    }

    @Autowired MockMvc mvc;
    @Autowired JwtTokenProvider tokens;
    @MockBean LearningHealthService health;
    @MockBean WeeklyReportService weeklyReports;

    MvcResult read(String path, long userId) throws Exception {
        return mvc.perform(get(path).header("Authorization", "Bearer " + tokens.generateToken(userId, "STUDENT"))).andReturn();
    }

    @Test
    void signInKeepsTheCacheAndAnotherUserIsStillRefusedFirst() throws Exception {
        when(health.overview(anyLong())).thenReturn(Map.of("level", "GREEN"));
        String path = "/api/v1/dev/students/205/learning-health";

        assertEquals(200, read(path, 205).getResponse().getStatus());
        assertEquals("HIT", read(path, 205).getResponse().getHeader("X-Real-Cache"));

        assertEquals(200, mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
            .content("{\"login\":\"2312005\",\"password\":\"" + PW + "\"}")).andReturn().getResponse().getStatus());
        assertEquals("HIT", read(path, 205).getResponse().getHeader("X-Real-Cache"), "sign-in must not empty the cache");
        verify(health, times(1)).overview(205L);

        MvcResult other = read(path, 201);
        assertEquals(403, other.getResponse().getStatus());
        assertNull(other.getResponse().getHeader("X-Real-Cache"));
        assertFalse(other.getResponse().getContentAsString().contains("GREEN"));
    }
}
