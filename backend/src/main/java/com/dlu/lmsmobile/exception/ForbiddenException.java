package com.dlu.lmsmobile.exception;

/** Object-level denial (HTTP 403): the caller is signed in but has no right on this class/session/student. */
public class ForbiddenException extends RuntimeException {
    private final String code;

    public ForbiddenException(String code) {
        super(code);
        this.code = code;
    }

    public String code() {
        return code;
    }
}
