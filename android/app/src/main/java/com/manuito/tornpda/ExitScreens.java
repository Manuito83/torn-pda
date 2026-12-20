package com.manuito.tornpda;

// WebView overwrites Android's process state summary
final class ExitScreens {
    private ExitScreens() {}

    // Lines of "pid screen", newest process first
    static String remember(String saved, int pid, String screen) {
        String entry = pid + " " + screen;
        for (String line : saved.split("\n")) {
            if (!line.isEmpty() && !line.startsWith(pid + " ")) return entry + "\n" + line;
        }
        return entry;
    }

    static String screenOf(String saved, int pid) {
        for (String line : saved.split("\n")) {
            if (line.startsWith(pid + " ")) return line.substring(line.indexOf(' ') + 1);
        }
        return null;
    }
}
