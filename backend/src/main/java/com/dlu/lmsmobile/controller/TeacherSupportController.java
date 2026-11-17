package com.dlu.lmsmobile.controller;

import com.dlu.lmsmobile.service.TeacherSupportService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

/** TINH-GON 2.3: watch list across every course the teacher teaches (path identity checked by SecurityConfig). */
@RestController
@RequestMapping("/api/v1/dev/teachers/{teacherId}")
public class TeacherSupportController {
    private final TeacherSupportService service;

    public TeacherSupportController(TeacherSupportService service) {
        this.service = service;
    }

    @GetMapping("/support")
    public Map<String, Object> support(@PathVariable Long teacherId) {
        return service.support(teacherId);
    }
}
