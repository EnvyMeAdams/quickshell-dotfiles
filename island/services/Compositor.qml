pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Everything that differs between compositors goes through here, so the rest
// of the island never talks to Hyprland or MangoWM directly.
//
//   Hyprland  compositor/Hypr.qml   workspaces, focused display, global shortcuts
//   MangoWM   compositor/Mango.qml  tags + focused display (mmsg watch, mango 0.18+)
//   other     no workspaces; the focused display follows the active window
//
// Windows, focus and fullscreen use the standard Wayland window list
// (ToplevelManager), which works the same everywhere.
Singleton {
    id: root

    readonly property string kind: {
        const d = (Quickshell.env("XDG_CURRENT_DESKTOP") || "").toLowerCase();
        if (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || d.includes("hyprland")) return "hyprland";
        if (Quickshell.env("MANGO_INSTANCE_SIGNATURE") || d.includes("mango")) return "mango";
        return "other";
    }
    readonly property string label: ({ hyprland: "Hyprland", mango: "MangoWM" })[kind] ?? "Other"

    property var backend: null
    property string backendError: ""
    readonly property bool hasWorkspaces: backend !== null && backendError === ""

    // the display you're using
    readonly property string activeScreen: ToplevelManager.activeToplevel?.screens?.[0]?.name ?? ""
    readonly property string focused: backend?.focused || activeScreen || (Quickshell.screens[0]?.name ?? "")

    // workspace (Hyprland) or tag (MangoWM) shown on a display, 0 if unknown
    function workspace(screen) { return backend?.active?.[screen] ?? 0; }
    // the ones that exist / have windows on a display, sorted
    function workspaces(screen) { return backend?.occupied?.[screen] ?? []; }

    // App mode: the compositor's shortcuts are off, every key goes to the app.
    // Hyprland only for now (README > App mode).
    readonly property bool appMode: backend?.submap === "app-mode"
    onAppModeChanged: Island.showActivity(appMode
        ? { icon: "keyboard_off", tint: "lilac", title: "App Mode", sub: "Shortcuts are off" }
        : { icon: "keyboard", tint: "lilac", title: "App Mode Off", sub: "Shortcuts are back" }, 2000)

    // the focused window is fullscreen
    readonly property bool fullscreen: ToplevelManager.toplevels.values.some(t => t.activated && t.fullscreen)

    Component.onCompleted: {
        const file = ({ hyprland: "../compositor/Hypr.qml", mango: "../compositor/Mango.qml" })[kind];
        if (!file) return;
        const c = Qt.createComponent(Qt.resolvedUrl(file));
        if (c.status !== Component.Ready) {
            backendError = c.errorString().split("\n")[0];
            console.warn("island: compositor support didn't load:", backendError);
            return;
        }
        backend = c.createObject(root);
    }

    // ── commands that depend on the compositor ──
    // An empty setting means "automatic". A Hyprland-only default saved on
    // another machine is also treated as automatic, so a settings file copied
    // from a Hyprland machine doesn't break a MangoWM one.
    readonly property string scripts: Qt.resolvedUrl("../scripts").toString().replace(/^file:\/\//, "")
    function pick(user, hyprDefault, other) {
        const u = (user ?? "").trim();
        if (u && !(kind !== "hyprland" && u === hyprDefault)) return u;
        return kind === "hyprland" ? hyprDefault : other;
    }
    function screenshotCmd(mode) {
        const auto = "sh '" + scripts + "/screenshot.sh' " + (mode || "region");
        // a hyprshot command saved back on Hyprland can't work anywhere else
        const user = (Config.s.screenshotCmd ?? "").trim();
        if (user && kind !== "hyprland" && /(^|\/)hyprshot\b/.test(user)) return auto;
        return pick(user, "hyprshot -m region", auto) || auto;
    }
    // take a screenshot; the screenshot sound plays only if one was saved
    // (screenshot.sh exits 1 when you cancel the selection)
    function takeScreenshot(mode) {
        if (shotProc.running) return;
        shotProc.command = ["sh", "-c", screenshotCmd(mode || "region")];
        shotProc.running = true;
    }
    Process {
        id: shotProc
        stderr: StdioCollector { id: shotErr }
        onExited: code => {
            if (code === 0) { Sounds.play("screenshot"); return; }
            if (code === 1) return;                      // selection cancelled
            // anything else: say why instead of failing silently
            const why = shotErr.text.trim().split("\n").slice(-2).join(" ") || ("exit code " + code);
            console.warn("island: screenshot failed:", why, "| command:", shotProc.command.join(" "));
            Quickshell.execDetached(["notify-send", "-a", "Island", "Screenshot didn't work", why]);
        }
    }
    function logoutCmd() {
        const u = (Config.s.logoutCmd ?? "").trim();
        if (u) return u;
        // Lua-config Hyprland (0.5x) only takes the hl.dsp form; hyprshutdown closes apps first
        if (kind === "hyprland")
            return "command -v hyprshutdown >/dev/null && exec hyprshutdown; " +
                   "hyprctl dispatch 'hl.dsp.exit()' | grep -q ok || hyprctl dispatch exit";
        if (kind === "mango") return "mmsg dispatch quit";
        return "loginctl terminate-session \"${XDG_SESSION_ID:-self}\"";
    }
    // {temp} = Settings → Display → Warmth (lower = redder)
    function nightCmd(on) {
        const k = Math.round(Config.s.nightTemp || 3500);
        const cmd = on ? pick(Config.s.nightOnCmd, "pkill -x hyprsunset; hyprsunset -t {temp}",
                              "pkill -x wlsunset; wlsunset -T {temp1} -t {temp}")
                       : pick(Config.s.nightOffCmd, "pkill -x hyprsunset", "pkill -x wlsunset");
        return cmd.split("{temp1}").join(String(k + 1)).split("{temp}").join(String(k));
    }
}
