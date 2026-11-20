package com.dlu.lmsmobile.controller;

import com.dlu.lmsmobile.security.TeacherAnonymizer;
import com.dlu.lmsmobile.service.TeacherSupportService;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/** TINH-GON 2.3: watch list across every course the teacher teaches (path identity checked by SecurityConfig). */
@RestController
@RequestMapping("/api/v1/dev/teachers/{teacherId}")
public class TeacherSupportController {
    private final TeacherSupportService service;
    private final TeacherAnonymizer anonymizer;

    public TeacherSupportController(TeacherSupportService service, TeacherAnonymizer anonymizer) {
        this.service = service;
        this.anonymizer = anonymizer;
    }

    /** Không tham số = danh sách cũ (bản đầy đủ). courseId/level/q/offset/limit: lọc và phân trang ở máy chủ. */
    @GetMapping("/support")
    public Map<String, Object> support(@PathVariable Long teacherId,
                                       @RequestParam(required = false) Long courseId,
                                       @RequestParam(required = false) String level,
                                       @RequestParam(required = false) String q,
                                       @RequestParam(defaultValue = "0") int offset,
                                       @RequestParam(required = false) Integer limit,
                                       @RequestHeader(value = TeacherAnonymizer.PRESENTATION_HEADER, required = false) String presentation) {
        if (courseId == null && level == null && q == null && offset == 0 && limit == null) return service.support(teacherId);
        return service.support(teacherId, courseId, level, q, anonymizer.aliasFor(presentation), offset, limit);
    }
}
