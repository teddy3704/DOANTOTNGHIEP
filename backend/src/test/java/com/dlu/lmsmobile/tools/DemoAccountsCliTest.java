package com.dlu.lmsmobile.tools;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

/** The CLI only writes or deletes a demo-accounts-<db>.json file (Windows and / paths). */
class DemoAccountsCliTest {
    @Test
    void acceptsOnlyDemoAccountsJsonFiles() {
        assertEquals("demo-accounts-lms_mobile_group_real.json", DemoAccountsCli.accountsFile(
            new String[] {"check-file", "D:\\DLU-LMS-Group\\.local\\demo-accounts-lms_mobile_group_real.json"}).getFileName().toString());
        assertNotNull(DemoAccountsCli.accountsFile(new String[] {"check-file", "/tmp/x/demo-accounts-lms_mobile_group_real_v2.json"}));
        for (String bad : new String[] {"D:\\data\\backend.json", "D:\\x\\demo-accounts-a.json.bak", "demo-accounts-a.json",
                "D:\\x\\demo-accounts-..\\evil.json"}) {
            assertThrows(IllegalArgumentException.class, () -> DemoAccountsCli.accountsFile(new String[] {"check-file", bad}), bad);
        }
        assertThrows(IllegalArgumentException.class, () -> DemoAccountsCli.accountsFile(new String[] {"check-file"}));
    }
}
