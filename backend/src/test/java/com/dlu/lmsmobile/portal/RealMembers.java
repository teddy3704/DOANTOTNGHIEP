package com.dlu.lmsmobile.portal;

import org.springframework.jdbc.core.JdbcTemplate;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.stream.Stream;

/**
 * Real-data ITs: the accounts to check are the students whose transcript file "<MSSV>_bangdiem.csv" exists in
 * REAL_TRANSCRIPT_DIR (outside Git); their user id is read from the database. No real code is written in the source.
 */
final class RealMembers {
    private RealMembers() {}

    static Map<String, Long> fromTranscriptDir(String dir, JdbcTemplate jdbc) throws IOException {
        Map<String, Long> out = new TreeMap<>();
        try (Stream<Path> files = Files.list(Path.of(dir))) {
            for (Path p : files.toList()) {
                String name = p.getFileName().toString();
                if (!name.matches("\\d{7}_bangdiem\\.csv")) continue;
                String code = name.substring(0, 7);
                List<Long> ids = jdbc.queryForList(
                    "SELECT id FROM lms.\"user\" WHERE idnumber = ? AND deleted = 0 AND suspended = 0", Long.class, code);
                if (ids.size() == 1) out.put(code, ids.get(0));
            }
        }
        if (out.isEmpty()) throw new IllegalStateException("no <MSSV>_bangdiem.csv of an active user in REAL_TRANSCRIPT_DIR");
        return out;
    }
}
