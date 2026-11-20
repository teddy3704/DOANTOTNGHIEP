package com.dlu.lmsmobile.exception;

import java.util.Map;

/** HTTP 409: the object changed since the client read it (version) or the action is not valid in its state. */
public class ConflictException extends RuntimeException {
    private final String code;
    private final Map<String, Object> details;

    public ConflictException(String code, Map<String, Object> details) {
        super(code);
        this.code = code;
        this.details = details == null ? Map.of() : details;
    }

    public String code() {
        return code;
    }

    public Map<String, Object> details() {
        return details;
    }
}
