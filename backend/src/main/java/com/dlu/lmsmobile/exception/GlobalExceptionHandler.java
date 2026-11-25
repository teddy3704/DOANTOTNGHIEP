package com.dlu.lmsmobile.exception;

import com.dlu.lmsmobile.portal.PortalNotLinkedException;
import com.dlu.lmsmobile.portal.PortalUnavailableException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

import java.util.HashMap;
import java.util.Map;

@RestControllerAdvice
public class GlobalExceptionHandler {

    @ExceptionHandler(ResourceNotFoundException.class)
    public ResponseEntity<Map<String, Object>> handleResourceNotFound(ResourceNotFoundException ex) {
        Map<String, Object> body = new HashMap<>();
        body.put("status", HttpStatus.NOT_FOUND.value());
        body.put("error", "Not Found");
        body.put("message", ex.getMessage());
        return ResponseEntity.status(HttpStatus.NOT_FOUND).body(body);
    }

    @ExceptionHandler(InvalidRequestException.class)
    public ResponseEntity<Map<String, Object>> handleInvalidRequest(InvalidRequestException ex) {
        Map<String, Object> body = new HashMap<>();
        body.put("status", HttpStatus.BAD_REQUEST.value());
        body.put("error", "Bad Request");
        body.put("message", ex.getMessage());
        // 23/11: machine-readable reasons (e.g. REASON_REQUIRED) also as "code", like 403/409 bodies.
        if (ex.getMessage() != null && ex.getMessage().matches("[A-Z][A-Z0-9_]{2,63}")) body.put("code", ex.getMessage());
        return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(body);
    }

    /** 21/11: object-level denial (class not taught, other student's attendance). Code only, no detail. */
    @ExceptionHandler(com.dlu.lmsmobile.exception.ForbiddenException.class)
    public ResponseEntity<Map<String, Object>> handleForbidden(ForbiddenException ex) {
        Map<String, Object> body = new HashMap<>();
        body.put("status", HttpStatus.FORBIDDEN.value());
        body.put("code", ex.code());
        return ResponseEntity.status(HttpStatus.FORBIDDEN).body(body);
    }

    /** 21/11: version conflict / invalid state (attendance). The client reloads and compares. */
    @ExceptionHandler(ConflictException.class)
    public ResponseEntity<Map<String, Object>> handleConflict(ConflictException ex) {
        Map<String, Object> body = new HashMap<>(ex.details());
        body.put("status", HttpStatus.CONFLICT.value());
        body.put("code", ex.code());
        return ResponseEntity.status(HttpStatus.CONFLICT).body(body);
    }

    /** V3: Portal down/disabled → 503 with a machine-readable code; no upstream detail leaks. */
    @ExceptionHandler(PortalUnavailableException.class)
    public ResponseEntity<Map<String, Object>> handlePortalUnavailable(PortalUnavailableException ex) {
        Map<String, Object> body = new HashMap<>();
        body.put("status", HttpStatus.SERVICE_UNAVAILABLE.value());
        body.put("code", ex.code());
        return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(body);
    }

    @ExceptionHandler(PortalNotLinkedException.class)
    public ResponseEntity<Map<String, Object>> handlePortalNotLinked(PortalNotLinkedException ex) {
        Map<String, Object> body = new HashMap<>();
        body.put("status", HttpStatus.NOT_FOUND.value());
        body.put("code", "PORTAL_NOT_LINKED");
        return ResponseEntity.status(HttpStatus.NOT_FOUND).body(body);
    }
}
