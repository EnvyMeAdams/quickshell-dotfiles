# quickshell-dotfiles

A liquid-glass **dynamic island** for Wayland, built in
[Quickshell](https://quickshell.org), plus a matching **login screen** for
greetd. Works on **Hyprland** and **MangoWM**.

Three looks in Settings → Appearance: **Smoked Glass** (the default: dark
tinted glass, your accent glows on whatever is switched on), **Clear Glass**
(nearly clear, bright rim) and **Classic** (the original cream-and-ink cards).
The glass frosts your wallpaper behind it (Frost, on by default); video
wallpapers use their cached still.

> This project is vibe-coded: written with an AI assistant and tested by hand.
> MangoWM support hasn't been tested on a real MangoWM machine yet.

```
island/     the dynamic island (Quickshell config)
greeter/    the login screen: the island's lock screen, signing you in through greetd
setup.sh    one-line installer (curl … | sh)
install.sh  links island/ into ~/.config/quickshell
```

## Nothing personal in here

Everything that belongs to one machine stays **outside** the repo, so a laptop
and a desktop can share this repo and still keep their own wallpapers, lock
video, monitors and accounts:

| What | Where it lives (per machine, never committed) |
|---|---|
| Island settings: wallpapers, lock/saver video, accent, name, search engine… | `~/.config/island/settings.json` |
| Login screen copy of those + your media | `/etc/greetd/island/user/` |
| Monitor layout, cursor, keybinds | your compositor config |

Pulling an update never touches any of these.

## Install the island

Copy and paste this into a terminal (as yourself, not root):

```sh
curl -fsSL https://raw.githubusercontent.com/EnvyMeAdams/quickshell-dotfiles/main/setup.sh | sh
```

It downloads the repo to `~/quickshell-dotfiles`, links `island/` to
`~/.config/quickshell` (backing up what's there), lists any missing
dependencies and restarts Quickshell. Run the same line again to update.

With the login screen too:

```sh
curl -fsSL https://raw.githubusercontent.com/EnvyMeAdams/quickshell-dotfiles/main/setup.sh | sh -s -- --greeter --enable
```

| Option | Does |
|---|---|
| `--greeter` | also install the login screen (asks for doas/sudo) |
| `--enable` | with `--greeter`: start the login screen at boot |
| `--mango` | with `--greeter`: run the login screen in MangoWM |
| `--dir PATH` | keep the repo somewhere else |
| `--no-start` | don't restart Quickshell at the end |

If you've changed files in the repo, it won't update over them; it tells you
instead.

### Install by hand

```sh
git clone https://github.com/EnvyMeAdams/quickshell-dotfiles.git ~/quickshell-dotfiles
cd ~/quickshell-dotfiles
./install.sh            # links island/ to ~/.config/quickshell (backs up what's there)
quickshell              # or restart it if it's already running
```

Update later with `git pull` (then restart Quickshell).

Only one notification daemon can run at a time: stop mako/dunst/swaync first.
Stop any other wallpaper tool too (swww, hyprpaper, mpvpaper): the island draws
the wallpaper.

### Keybinds

Every action is an IPC call: `quickshell ipc call island <name>`. Settings →
Shortcuts lists the names and has a "How to Bind" panel.

Hyprland (Lua config):

```lua
local function island(cmd) return hl.dsp.exec_cmd("quickshell ipc call island " .. cmd) end
hl.bind("ALT + Space", island("launcher"))
hl.bind("ALT + Tab",   island("windows"))
hl.bind("SUPER + S",   island("sound"))
hl.bind("SUPER + L",   island("lock"))
hl.bind("SUPER + Escape", island("power"))   -- power menu
```

**App mode** (Hyprland): one key turns all of Hyprland's shortcuts off, so
every key goes to the app you're in (Blender, a game, a virtual machine), and
the same key turns them back on. The island shows a card when it changes and
keeps a small icon in the pill while it's on. `code:201` with Super and Shift
is the Copilot button; any key works. Put this after your other binds:

```lua
hl.define_submap("app-mode", function()
    hl.bind("CTRL + ALT + Escape", hl.dsp.submap("reset"))   -- a second way out
end)
hl.bind("SUPER + SHIFT + code:201", function()
    local on = hl.get_current_submap() ~= "app-mode"
    hl.dispatch(hl.dsp.submap(on and "app-mode" or "reset"))
end, { submap_universal = true })
```

MangoWM (`~/.config/mango/config.conf`):

```
bind=ALT,space,spawn,quickshell ipc call island launcher
bind=ALT,Tab,spawn,quickshell ipc call island windows
bind=SUPER,s,spawn,quickshell ipc call island sound
bind=SUPER,l,spawn,quickshell ipc call island lock
bind=SUPER,Escape,spawn,quickshell ipc call island power
```

## Install the login screen

Needs greetd (Gentoo: `gui-libs/greetd`). Works with doas or sudo, OpenRC or
systemd.

```sh
doas ./greeter/install.sh                        # install, nothing switched yet
doas ./greeter/install.sh --enable               # start it at boot (VT 7)
doas ./greeter/install.sh --compositor mango     # run it in MangoWM instead of Hyprland
```

Then start the copier from your compositor's autostart. It keeps the login
screen matching this machine's island (lock video, colours, monitors, cursor):

```lua
-- Hyprland
hl.on("hyprland.start", function () hl.exec_cmd("island-greeter-sync --watch") end)
```
```
# MangoWM
exec-once=island-greeter-sync --watch
```

After `git pull`, re-run `doas ./greeter/install.sh` so the login screen gets
the island's new theme.

**Before enabling:** if your shell profile autostarts the compositor, limit it
to tty1, or greetd will start it twice:

```sh
if [ -z "$WAYLAND_DISPLAY" ] && [ "$(tty)" = /dev/tty1 ]; then
    exec dbus-run-session start-hyprland
fi
```

**Testing:** run `greetd --config /etc/greetd/island-test.toml` from a tty with
no desktop running; it opens on VT 8. If it fails with `XDG_RUNTIME_DIR is not
set`, that's elogind refusing a session inside your tty login. Test with the
service instead (`rc-service greetd start`, then Ctrl+Alt+F7).

Without systemd, the session is started inside `dbus-run-session`, the same as a
tty login.

## Dependencies

| Feature | Needs |
|---|---|
| Core | quickshell, pipewire + wireplumber, Hyprland or MangoWM |
| MangoWM tags | `mmsg` (comes with mango 0.18+) |
| Fonts | JetBrains Mono (icons are bundled in `island/assets/fonts`) |
| Network | NetworkManager (`nmcli`) |
| Visualizer | cava |
| Wallpaper | Qt Multimedia for videos, ffmpegthumbnailer for video thumbnails |
| Lock | PAM (`island/lock/pam/password.conf`) |
| Sounds (optional, your own files) | Qt Multimedia; without it `pw-play` (PipeWire) |
| Fingerprint unlock | fprintd built with PAM (`island/lock/pam/fingerprint.conf`); only shows on machines with a reader and an enrolled finger |
| Fingerprint for doas + app prompts | fprintd, gdbus (glib) for the popup; set up with `doas sh island/scripts/fingerprint-pam.sh install` |
| Web search | curl, xdg-utils |
| Launcher | wl-clipboard, xdg-utils, fd (optional, faster file search) |
| Camera light | psmisc (`fuser`) |
| Screenshot | Hyprland: hyprshot · others: grim, slurp, wl-clipboard |
| Night Light | Hyprland: hyprsunset · others: wlsunset |
| Recording | wf-recorder, slurp (region), pipewire-pulse (`pactl`) |
| Wallpaper accent | Quickshell with ColorQuantizer |
| Brightness | brightnessctl (laptop); ddcutil + i2c-dev for desktop monitors (optional) |
| Night light | hyprsunset (Hyprland) or wlsunset (MangoWM) |
| Laptop extras | brightnessctl, bluez (battery, keyboard light and performance mode are read from `/sys`, nothing to install) |
| Tray | Quickshell with SystemTray (hidden if your build lacks it) |
| Login screen | greetd, python3, polkit (for its power buttons) |
| Tailscale panel (optional) | tailscale; your user set as operator once: `doas tailscale set --operator=$USER` |
| Spotify extras (optional) | Spicetify + `extras/spicetify/island-bridge.js`, Qt WebSockets (`dev-qt/qtwebsockets`) |

Screenshot and Night Light pick the right tool for your compositor. Leave
them empty in Settings → Commands for automatic, or type your own command.

## On a laptop

Nothing to set up: each of these shows only when the laptop has it.

- **Battery** in the pill, a charging card when the charger goes in, and a
  low-battery sound.
- **Keyboard light keys** (Asus Fn+F2/F3, ThinkPad Fn+Space, …) show the new
  level in the pill. The kernel changes the light; the island only reads it.
- **Performance mode key** (Asus Fn+F5: Silent, Balanced, Performance) shows
  the new mode in the pill, read from the ACPI platform profile.
- **Video wallpapers pause on battery** and keep their still frame until you
  plug in, so a looping video doesn't keep the graphics card busy. Settings ›
  Wallpaper turns this off.
- **Screen brightness keys:** Hyprland doesn't act on them by itself, so bind
  them to the island (the pill shows the change either way):

  ```lua
  hl.bind("XF86MonBrightnessUp",   island("brightnessUp"),   { repeating = true, locked = true })
  hl.bind("XF86MonBrightnessDown", island("brightnessDown"), { repeating = true, locked = true })
  ```

## Optional integrations

Each one stays invisible until what it needs is there, and each has a page in
Settings with its setup steps behind a button.

- **Tailscale**: Hub › Tailscale (and a Control tile) shows only if `tailscale`
  is installed. Connect/disconnect, your devices (copy IP or name), exit nodes
  including Mullvad servers grouped by country, LAN access, DNS, routes,
  Shields Up, advertising as an exit node, saving Taildrop files. A pill card
  says which exit node you're on, and warns if it goes offline.
- **Spotify**: play/pause/art work through MPRIS as before. With the Spicetify
  bridge you also get the heart, synced lyrics in the pill, Canvas behind the
  media card and Up Next. Setup: Settings › Media › Spotify › How to Set Up.

## Compositor support

| | Hyprland | MangoWM | other |
|---|---|---|---|
| Island, lock, screensaver, wallpaper | ✓ | ✓ | ✓ |
| ALT+TAB window switcher | ✓ | ✓ | ✓ |
| Workspace / tag in the pill | ✓ | ✓ (via `mmsg -w`) | – |
| Island follows the focused display | ✓ | ✓ | follows the active window |
| `island:` global shortcuts | ✓ | use `bind=…spawn` | – |
| Login screen runs in it | ✓ | ✓ | – |

All compositor-specific code is in `island/services/Compositor.qml` and
`island/compositor/`.

## Lock safety

The lock loads separately from the island. If your Quickshell build can't load
it, locking runs the Fallback Lock command instead (Settings → Lock & Saver).
Stuck Lock on that page explains how to recover from a tty. Test once while
you can still reach a tty (Ctrl+Alt+F2).

## Layout

```
island/
  shell.qml          entry point + IPC commands
  theme/             colours, sizes, the pill shape table
  services/          audio, media, notifications, network, settings, compositor
  compositor/        Hyprland and MangoWM backends (loaded at runtime)
  components/        Card, buttons, sliders, toggles, fields
  island/            the window and the morphing pill (views/, hub/, settings/)
  desktop/           wallpaper layer
  media/             video + backdrop pieces
  lock/              lock screen, screensaver, idle timers
  accent/            wallpaper colour picker
  scripts/           recording, screenshots
greeter/
  shell/             the login screen (Quickshell) + its compositor configs
  bin/               island-greeter-sync
  system/            OpenRC service, polkit rule
  install.sh
```

The icon font in `island/assets/fonts` is Material Symbols (Apache 2.0).
