pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Laptop keys the kernel handles by itself, shown in the pill:
//   Keyboard light: /sys/class/leds/*kbd_backlight (Asus Fn+F2/F3, ThinkPad
//                   Fn+Space, …). The kernel changes it; we only read it.
//   Performance mode: the ACPI platform profile (Asus Fn+F5 cycles Silent →
//                   Balanced → Performance). Also only read.
// Nothing here needs root or an extra program; on a desktop both stay off.
Singleton {
    id: root

    // ── keyboard light ──
    property string kbdDevice: ""            // e.g. "asus::kbd_backlight"
    property int kbdMax: 0
    property int kbdLevel: -1                // -1 = not read yet
    readonly property bool kbdFound: kbdDevice !== ""

    // ── performance mode ──
    property string profilePath: ""
    property string profile: ""              // quiet | balanced | performance | low-power | …
    readonly property bool profileFound: profilePath !== ""

    // the names Asus (Armoury Crate) and GNOME/KDE use, not the kernel's
    readonly property var profileNames: ({
        "quiet": "Silent", "low-power": "Power Saver", "cool": "Cool",
        "balanced": "Balanced", "balanced-performance": "Balanced Performance",
        "performance": "Performance", "max-power": "Max Power", "custom": "Custom"
    })
    readonly property var profileIcons: ({
        "quiet": "mode_fan_off", "low-power": "energy_savings_leaf", "cool": "mode_fan",
        "balanced": "balance", "balanced-performance": "speed",
        "performance": "speed", "max-power": "rocket_launch", "custom": "tune"
    })
    readonly property var profileTints: ({
        "quiet": "green", "low-power": "green", "cool": "aqua",
        "balanced": "aqua", "balanced-performance": "peach",
        "performance": "coral", "max-power": "coral", "custom": "sand"
    })
    readonly property string profileName: profileNames[profile] ?? (profile.charAt(0).toUpperCase() + profile.slice(1))

    // Asus has 4 steps (0-3); others 2 or 3, or a fine scale
    function levelName(v) {
        if (v <= 0) return "Off";
        if (kbdMax === 1) return "On";
        if (kbdMax === 2) return v === 1 ? "Low" : "High";
        if (kbdMax === 3) return ["Off", "Low", "Medium", "High"][v] ?? "High";
        return Math.round(100 * v / kbdMax) + "%";
    }

    // ── find them once ──
    Process {
        running: true
        command: ["sh", "-c",
            "for d in /sys/class/leds/*kbd_backlight; do [ -r \"$d/max_brightness\" ] && { echo \"kbd $(basename \"$d\") $(cat \"$d/max_brightness\")\"; break; }; done; " +
            // the old single file first; newer kernels also list each driver under /sys/class/platform-profile
            "if [ -r /sys/firmware/acpi/platform_profile ]; then echo profile /sys/firmware/acpi/platform_profile; " +
            "else for p in /sys/class/platform-profile/*/profile; do [ -r \"$p\" ] && { echo \"profile $p\"; break; }; done; fi"]
        stdout: SplitParser {
            onRead: line => {
                const p = line.trim().split(" ");
                if (p[0] === "kbd" && p.length === 3 && parseInt(p[2]) > 0) {
                    root.kbdDevice = p[1];
                    root.kbdMax = parseInt(p[2]);
                } else if (p[0] === "profile" && p[1]) {
                    root.profilePath = p[1];
                }
            }
        }
    }

    // ── keyboard light: the file doesn't announce changes, so read it often (cheap) ──
    FileView {
        id: kbdFile
        path: root.kbdFound ? "/sys/class/leds/" + root.kbdDevice + "/brightness" : ""
        blockLoading: false
        onLoaded: {
            const v = parseInt(text());
            if (isNaN(v) || v === root.kbdLevel) return;
            const first = root.kbdLevel < 0;
            root.kbdLevel = v;
            if (!first && Config.s.osdKbdLight) {
                Island.showActivity({
                    icon: v === 0 ? "keyboard_off" : "keyboard", tint: "butter",
                    title: "Keyboard Light",
                    sub: root.levelName(v)
                }, Config.s.osdTimeout);
            }
        }
    }
    Timer {
        interval: 400
        repeat: true
        running: root.kbdFound
        onTriggered: kbdFile.reload()
    }

    // ── performance mode ──
    FileView {
        id: profileFile
        path: root.profilePath
        blockLoading: false
        onLoaded: {
            const v = text().trim();
            if (!v || v === root.profile) return;
            const first = root.profile === "";
            root.profile = v;
            if (!first && Config.s.osdProfile) {
                Island.showActivity({
                    icon: root.profileIcons[v] ?? "tune", tint: root.profileTints[v] ?? "sand",
                    title: root.profileName, sub: "Performance Mode"
                }, Config.s.osdTimeout);
            }
        }
    }
    Timer {
        interval: 700
        repeat: true
        running: root.profileFound
        onTriggered: profileFile.reload()
    }
}
