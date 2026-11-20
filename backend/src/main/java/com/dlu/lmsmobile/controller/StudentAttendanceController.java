package com.dlu.lmsmobile.controller;

import com.dlu.lmsmobile.service.AttendanceService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

/** 21/11 — điểm danh của CHÍNH sinh viên (path userId = principal, SecurityConfig): buổi đã chốt trên app + điểm chuyên cần LMS. */
@RestController
@RequestMapping("/api/v1/dev/students/{userId}")
public class StudentAttendanceController {
    private final AttendanceService service;

    public StudentAttendanceController(AttendanceService service) {
        this.service = service;
    }

    @GetMapping("/attendance")
    public Map<String, Object> attendance(@PathVariable Long userId) {
        return service.student(userId);
    }
}
