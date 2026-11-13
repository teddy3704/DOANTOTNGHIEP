package com.dlu.lmsmobile.controller;

import com.dlu.lmsmobile.portal.StudentTermService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

/** HỌC KỲ: học kỳ và học phần đã ghép Portal + LMS (chỉ của chính sinh viên; SecurityConfig kiểm id trên đường dẫn). */
@RestController
@RequestMapping("/api/v1/dev/students/{userId}")
public class StudentTermController {
    private final StudentTermService terms;

    public StudentTermController(StudentTermService terms) {
        this.terms = terms;
    }

    @GetMapping("/terms")
    public Map<String, Object> terms(@PathVariable Long userId) {
        return terms.terms(userId);
    }
}
