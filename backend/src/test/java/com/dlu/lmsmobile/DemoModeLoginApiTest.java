package com.dlu.lmsmobile;

import com.auth0.jwt.interfaces.DecodedJWT;
import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.controller.LoginController;
import com.dlu.lmsmobile.controller.StudentWeeklyReportController;
import com.dlu.lmsmobile.security.JwtAuthenticationFilter;
import com.dlu.lmsmobile.security.JwtTokenProvider;
import com.dlu.lmsmobile.security.LocalDevelopmentSettings;
import com.dlu.lmsmobile.security.SecurityConfig;
import com.dlu.lmsmobile.security.auth.AuthConfig;
import com.dlu.lmsmobile.security.auth.UserAccountStore;
import com.dlu.lmsmobile.service.WeeklyReportService;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.autoconfigure.security.servlet.UserDetailsServiceAutoConfiguration;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.BDDMockito.given;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

/**
 * DEMO_MODE on: committee test accounts from app.user_accounts (store mocked; its SQL is checked by
 * UserAccountsRealIT on the throwaway cluster). The guards of the normal sign-in must all still hold.
 * Passwords here are fake test-only strings.
 */
@WebMvcTest(controllers = {LoginController.class, StudentWeeklyReportController.class},
        excludeAutoConfiguration = UserDetailsServiceAutoConfiguration.class,
        properties = {"app.jwt.secret=isolated-test-only-secret-not-for-runtime-1234", "app.jwt.expirationMs=3600000",
            "server.address=127.0.0.1", "app.auth.demo-mode=true"})
@Import({SecurityConfig.class, JwtAuthenticationFilter.class, JwtTokenProvider.class, LocalDevelopmentSettings.class, DataProfile.class,
        AuthConfig.class, DemoModeLoginApiTest.Clocks.class})
@ExtendWith(OutputCaptureExtension.class)
class DemoModeLoginApiTest {
    static final String SHARED_PW = "Hoidong-thu-2026x";
    static final String HASH = new BCryptPasswordEncoder(4).encode(SHARED_PW);

    static class MutableClock extends Clock {
        Instant now = Instant.parse("2026-11-20T01:00:00Z");
        @Override public ZoneId getZone() { return ZoneId.of("Asia/Ho_Chi_Minh"); }
        @Override public Clock withZone(ZoneId zone) { return this; }
        @Override public Instant instant() { return now; }
    }

    @TestConfiguration
    static class Clocks {
        @Bean MutableClock testClock() { return new MutableClock(); }
    }

    @Autowired MockMvc mvc;
    @Autowired JwtTokenProvider tokens;
    @Autowired MutableClock clock;
    @MockBean UserAccountStore store;
    @MockBean WeeklyReportService weeklyReports;
    final ObjectMapper json = new ObjectMapper();

    @BeforeEach
    void accounts() {
        clock.now = clock.now.plus(Duration.ofHours(1));
        given(store.findActiveByLogin(anyString())).willReturn(Optional.empty());
        // Student by MSSV, teacher by LMS username (the store normalises to lower case).
        given(store.findActiveByLogin("2312005")).willReturn(Optional.of(new UserAccountStore.StoredAccount(205, "STUDENT", HASH)));
        given(store.findActiveByLogin("2212001")).willReturn(Optional.of(new UserAccountStore.StoredAccount(201, "STUDENT", HASH)));
        given(store.findActiveByLogin("teacher02")).willReturn(Optional.of(new UserAccountStore.StoredAccount(102, "TEACHER", HASH)));
        // A row whose hash is not BCrypt, or whose role is unknown, never signs in.
        given(store.findActiveByLogin("2299999")).willReturn(Optional.of(new UserAccountStore.StoredAccount(299, "STUDENT", SHARED_PW)));
        given(store.findActiveByLogin("admin01")).willReturn(Optional.of(new UserAccountStore.StoredAccount(2, "ADMIN", HASH)));
    }

    ResultActions login(String login, String password) throws Exception {
        return mvc.perform(post("/api/v1/auth/login").contentType(MediaType.APPLICATION_JSON)
            .content(json.writeValueAsString(Map.of("login", login, "password", password))));
    }

    DecodedJWT tokenOf(ResultActions r) throws Exception {
        Map<?, ?> body = json.readValue(r.andReturn().getResponse().getContentAsString(), Map.class);
        return tokens.validateToken((String) body.get("token"));
    }

    @Test
    void signInScreenIsToldDemoModeIsOn() throws Exception {
        mvc.perform(get("/api/v1/auth/mode")).andExpect(status().isOk())
            .andExpect(jsonPath("$.demoMode").value(true))
            .andExpect(jsonPath("$.length()").value(1));
    }

    @Test
    void studentByMssvAndTeacherByUsernameGetTheirRoleFromTheTable() throws Exception {
        DecodedJWT sv = tokenOf(login(" 2312005 ", SHARED_PW).andExpect(status().isOk())
            .andExpect(jsonPath("$.role").value("STUDENT")).andExpect(jsonPath("$.userId").value("205")));
        assertEquals("205", sv.getSubject());
        DecodedJWT gv = tokenOf(login("TEACHER02", SHARED_PW).andExpect(status().isOk()));
        assertEquals("102", gv.getSubject());
        assertEquals("TEACHER", gv.getClaim("role").asString());
    }

    @Test
    void tokenLastsOneHour() throws Exception {
        DecodedJWT sv = tokenOf(login("2312005", SHARED_PW).andExpect(status().isOk()));
        assertEquals(Duration.ofHours(1).toSeconds(),
            Duration.between(sv.getIssuedAtAsInstant(), sv.getExpiresAtAsInstant()).toSeconds(), 1);
    }

    @Test
    void unknownDeletedOrSuspendedUserBadHashAndUnknownRoleAllFailTheSameWay() throws Exception {
        // The store returns nothing for a user that is not in the data, deleted or suspended.
        String unknown = login("2300000", SHARED_PW).andExpect(status().isUnauthorized()).andReturn().getResponse()
            .getContentAsString(java.nio.charset.StandardCharsets.UTF_8);
        String wrong = login("2312005", "Sai-mat-khau-1").andExpect(status().isUnauthorized()).andReturn().getResponse()
            .getContentAsString(java.nio.charset.StandardCharsets.UTF_8);
        assertEquals(unknown, wrong);
        login("2299999", SHARED_PW).andExpect(status().isUnauthorized());
        login("admin01", SHARED_PW).andExpect(status().isUnauthorized());
    }

    @Test
    void fiveFailuresStillLockTheAccount() throws Exception {
        for (int i = 0; i < 5; i++) login("2212001", "Sai-" + i + "-xyz").andExpect(status().isUnauthorized());
        login("2212001", SHARED_PW).andExpect(status().isTooManyRequests()).andExpect(jsonPath("$.code").value("LOGIN_LOCKED"));
        clock.now = clock.now.plus(Duration.ofMinutes(15)).plusSeconds(1);
        login("2212001", SHARED_PW).andExpect(status().isOk());
    }

    @Test
    void anotherStudentsDataIs403AndAnotherTeachersPathIs403() throws Exception {
        String sv = "Bearer " + tokenOf(login("2212001", SHARED_PW).andExpect(status().isOk())).getToken();
        mvc.perform(get("/api/v1/dev/students/205/weekly-report").header("Authorization", sv)).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/dev/students/201/weekly-report").header("Authorization", sv)).andExpect(status().isOk());
        mvc.perform(get("/api/v1/dev/teachers/102/support").header("Authorization", sv)).andExpect(status().isForbidden());
        String gv = "Bearer " + tokenOf(login("teacher02", SHARED_PW).andExpect(status().isOk())).getToken();
        mvc.perform(get("/api/v1/dev/teachers/103/support").header("Authorization", gv)).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/dev/students/205/weekly-report").header("Authorization", gv)).andExpect(status().isForbidden());
    }

    @Test
    void logsNeverContainTheLoginOrThePassword(CapturedOutput output) throws Exception {
        login("2312005", SHARED_PW).andExpect(status().isOk());
        login("2312005", "Sai-mat-khau-2").andExpect(status().isUnauthorized());
        String logs = output.getAll();
        assertTrue(logs.contains("login result=OK userId=205"));
        assertFalse(logs.contains(SHARED_PW));
        assertFalse(logs.contains("Sai-mat-khau-2"));
        assertFalse(logs.contains("2312005"));
        assertFalse(logs.contains(HASH));
    }
}
