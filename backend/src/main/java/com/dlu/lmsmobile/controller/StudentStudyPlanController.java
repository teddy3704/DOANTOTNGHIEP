package com.dlu.lmsmobile.controller;

import com.dlu.lmsmobile.service.StudyPlanService;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/** V2-N6 weekly study plan; path identity by the security chain, ownership by the repository. */
@RestController
@RequestMapping("/api/v1/dev/students/{userId}/study-plan")
public class StudentStudyPlanController {
    private final StudyPlanService plans;

    public StudentStudyPlanController(StudyPlanService plans) {
        this.plans = plans;
    }

    @PostMapping("/generate")
    public Map<String, Object> generate(@PathVariable Long userId, @RequestBody Map<String, Object> body) {
        return plans.generate(userId, body.get("dailyMinutes"));
    }

    @GetMapping
    public Map<String, Object> get(@PathVariable Long userId, @RequestParam(required = false) String from,
                                   @RequestParam(required = false) String to) {
        return plans.get(userId, from, to);
    }

    @PutMapping("/items/{id}/status")
    public Map<String, Object> status(@PathVariable Long userId, @PathVariable Long id,
                                      @RequestBody Map<String, Object> body) {
        return plans.setStatus(userId, id, body.get("status"));
    }

    /** 23/11 (D3): add an LMS task or a personal study item to the plan. */
    @PostMapping("/items")
    public Map<String, Object> add(@PathVariable Long userId, @RequestBody Map<String, Object> body) {
        return plans.add(userId, body);
    }

    /** 23/11 (D3): move to another day / change minutes / title and note of a personal item. */
    @PutMapping("/items/{id}")
    public Map<String, Object> update(@PathVariable Long userId, @PathVariable Long id,
                                      @RequestBody Map<String, Object> body) {
        return plans.update(userId, id, body);
    }

    /** 23/11 (D3): remove one of the student's own items. */
    @DeleteMapping("/items/{id}")
    public org.springframework.http.ResponseEntity<Void> delete(@PathVariable Long userId, @PathVariable Long id) {
        plans.delete(userId, id);
        return org.springframework.http.ResponseEntity.noContent().build();
    }
}
