package com.dlu.lmsmobile.controller;

import com.dlu.lmsmobile.service.LmsActivityService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

/**
 * 27/11 (C3) — hoạt động trên LMS từ nhật ký (chỉ số tham khảo). Path id = người đăng nhập (SecurityConfig
 * PathIdentityAuthorizationManager); lớp/sinh viên kiểm trong service.
 */
@RestController
public class LmsActivityController {
    private final LmsActivityService service;

    public LmsActivityController(LmsActivityService service) {
        this.service = service;
    }

    @GetMapping("/api/v1/dev/students/{userId}/courses/{courseId}/lms-activity")
    public Map<String, Object> student(@PathVariable Long userId, @PathVariable Long courseId) {
        return service.forStudent(userId, courseId);
    }

    @GetMapping("/api/v1/dev/teachers/{teacherId}/classes/{courseId}/students/{studentId}/lms-activity")
    public Map<String, Object> teacherStudent(@PathVariable Long teacherId, @PathVariable Long courseId,
                                              @PathVariable Long studentId) {
        return service.forTeacher(teacherId, courseId, studentId);
    }

    @GetMapping("/api/v1/dev/teachers/{teacherId}/classes/{courseId}/lms-activity")
    public Map<String, Object> classSummary(@PathVariable Long teacherId, @PathVariable Long courseId) {
        return service.classSummary(teacherId, courseId);
    }
}
