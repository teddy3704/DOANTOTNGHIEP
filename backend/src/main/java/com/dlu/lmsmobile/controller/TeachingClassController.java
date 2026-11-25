package com.dlu.lmsmobile.controller;

import com.dlu.lmsmobile.security.TeacherAnonymizer;
import com.dlu.lmsmobile.service.TeachingClassService;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/**
 * 21/11 — "Lớp tôi dạy". Path teacherId phải trùng principal (SecurityConfig); lớp phải thuộc phân công của
 * principal (service, 403 NOT_YOUR_CLASS). MSSV/ẩn danh do TeacherAnonymizer xử lý như mọi API giảng viên.
 */
@RestController
@RequestMapping("/api/v1/dev/teachers/{teacherId}/classes")
public class TeachingClassController {
    private final TeachingClassService service;
    private final TeacherAnonymizer anonymizer;

    public TeachingClassController(TeachingClassService service, TeacherAnonymizer anonymizer) {
        this.service = service;
        this.anonymizer = anonymizer;
    }

    @GetMapping("/summary")
    public Map<String, Object> summary(@PathVariable Long teacherId, @RequestParam(required = false) String term,
                                       @RequestParam(required = false) String q,
                                       @RequestParam(required = false) String groupBy) {
        return service.summary(teacherId, term, q, groupBy);
    }

    @GetMapping
    public Map<String, Object> classes(@PathVariable Long teacherId, @RequestParam(required = false) String term,
                                       @RequestParam(required = false) String q,
                                       @RequestParam(required = false) String groupBy,
                                       @RequestParam(required = false) String group,
                                       @RequestParam(defaultValue = "0") int offset,
                                       @RequestParam(defaultValue = "30") int limit) {
        return service.classes(teacherId, term, q, groupBy, group, offset, limit);
    }

    /** 23/11 (E): so sánh tiến độ các lớp trong một phạm vi (học kỳ, mã môn), tách theo mức đầy đủ dữ liệu. */
    @GetMapping("/comparison")
    public Map<String, Object> comparison(@PathVariable Long teacherId, @RequestParam(required = false) String term,
                                          @RequestParam(required = false) String subject) {
        return service.comparison(teacherId, term, subject);
    }

    @GetMapping("/{courseId}")
    public Map<String, Object> detail(@PathVariable Long teacherId, @PathVariable Long courseId) {
        return service.classDetail(teacherId, courseId);
    }

    @GetMapping("/{courseId}/students")
    public Map<String, Object> students(@PathVariable Long teacherId, @PathVariable Long courseId,
                                        @RequestParam(required = false) String q,
                                        @RequestParam(required = false) String groupBy,
                                        @RequestParam(required = false) String group,
                                        @RequestParam(defaultValue = "0") int offset,
                                        @RequestParam(defaultValue = "50") int limit,
                                        @RequestHeader(value = TeacherAnonymizer.PRESENTATION_HEADER, required = false) String presentation) {
        return service.students(teacherId, courseId, q, groupBy, group, offset, limit, anonymizer.aliasFor(presentation));
    }
}
