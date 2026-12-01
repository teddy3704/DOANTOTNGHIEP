package com.dlu.lmsmobile.controller;

import com.dlu.lmsmobile.security.TeacherAnonymizer;
import com.dlu.lmsmobile.service.AttendanceService;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * 21/11 — điểm danh trên app (giảng viên). Path teacherId = principal (SecurityConfig); lớp của buổi phải thuộc
 * phân công của principal (service). sessionId/courseId/userId trong request chỉ là bộ chọn, không phải bằng chứng quyền.
 */
@RestController
@RequestMapping("/api/v1/dev/teachers/{teacherId}")
public class TeacherAttendanceController {
    private final AttendanceService service;
    private final TeacherAnonymizer anonymizer;

    public TeacherAttendanceController(AttendanceService service, TeacherAnonymizer anonymizer) {
        this.service = service;
        this.anonymizer = anonymizer;
    }

    @GetMapping("/classes/{courseId}/attendance")
    public Map<String, Object> overview(@PathVariable Long teacherId, @PathVariable Long courseId) {
        return service.classAttendance(teacherId, courseId);
    }

    /** 01/12 — tổng hợp chuyên cần từng sinh viên (đi học đều / vắng nhiều); MSSV được ẩn khi trình chiếu. */
    @GetMapping("/classes/{courseId}/attendance/summary")
    public Map<String, Object> summary(@PathVariable Long teacherId, @PathVariable Long courseId) {
        return service.summary(teacherId, courseId);
    }

    @PostMapping("/classes/{courseId}/attendance/sessions")
    public Map<String, Object> create(@PathVariable Long teacherId, @PathVariable Long courseId,
                                      @RequestBody AttendanceService.Create body) {
        return service.create(teacherId, courseId, body);
    }

    @GetMapping("/attendance/sessions/{sessionId}")
    public Map<String, Object> session(@PathVariable Long teacherId, @PathVariable Long sessionId,
                                       @RequestParam(required = false) String q,
                                       @RequestParam(required = false) String status,
                                       @RequestParam(defaultValue = "0") int offset,
                                       @RequestParam(defaultValue = "50") int limit,
                                       @RequestHeader(value = TeacherAnonymizer.PRESENTATION_HEADER, required = false) String presentation) {
        return service.session(teacherId, sessionId, q, status, offset, limit, anonymizer.aliasFor(presentation));
    }

    @GetMapping("/attendance/sessions/{sessionId}/audit")
    public List<Map<String, Object>> audit(@PathVariable Long teacherId, @PathVariable Long sessionId) {
        return service.audit(teacherId, sessionId);
    }

    @PutMapping("/attendance/sessions/{sessionId}/marks")
    public Map<String, Object> save(@PathVariable Long teacherId, @PathVariable Long sessionId,
                                    @RequestBody AttendanceService.Save body) {
        return service.save(teacherId, sessionId, body);
    }

    @PostMapping("/attendance/sessions/{sessionId}/bulk")
    public Map<String, Object> bulk(@PathVariable Long teacherId, @PathVariable Long sessionId,
                                    @RequestBody AttendanceService.Bulk body) {
        return service.bulk(teacherId, sessionId, body);
    }

    @PostMapping("/attendance/sessions/{sessionId}/finalize")
    public Map<String, Object> finalizeSession(@PathVariable Long teacherId, @PathVariable Long sessionId,
                                               @RequestBody AttendanceService.Finalize body) {
        return service.finalizeSession(teacherId, sessionId, body);
    }

    @PostMapping("/attendance/sessions/{sessionId}/cancel")
    public Map<String, Object> cancel(@PathVariable Long teacherId, @PathVariable Long sessionId,
                                      @RequestBody AttendanceService.Cancel body) {
        return service.cancel(teacherId, sessionId, body);
    }
}
