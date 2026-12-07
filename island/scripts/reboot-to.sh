#!/bin/sh
# Reboot once into another OS (e.g. Fedora for Fortnite), then back to normal.
#   reboot-to.sh check <pattern>   prints the matching boot entry's name, or nothing
#   reboot-to.sh go <pattern>      sets it as "boot next" and reboots
# <pattern> is matched (grep -E, any case) against the firmware boot entry
# names that `efibootmgr` lists. Only the NEXT boot changes: your normal boot
# order stays as it is, so the reboot after that goes back to your usual OS.
#
# Setting "boot next" needs root. Allow just efibootmgr without a password:
#   doas:  permit nopass <you> as root cmd efibootmgr      (/etc/doas.conf)
#   sudo:  <you> ALL=(root) NOPASSWD: /usr/bin/efibootmgr  (visudo)

mode=$1; pat=${2:-Fedora}

command -v efibootmgr >/dev/null 2>&1 || exit 3

# "Boot0003* Fedora<TAB>HD(...)" (or spaces before HD/PciRoot on older
# efibootmgr) -> "0003 Fedora"
entry=$(efibootmgr 2>/dev/null | awk -v pat="$pat" '
    /^Boot[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]/ {
        num = substr($0, 5, 4)
        name = substr($0, 9); sub(/^\*? +/, "", name)
        sub(/\t.*/, "", name)
        sub(/ +(HD|PciRoot|VenHw|VenMedia|BBS|FvVol|FvFile|MemoryMapped)\(.*/, "", name)
        if (tolower(name) ~ tolower(pat)) { print num " " name; exit }
    }')

[ -n "$entry" ] || exit 2
num=${entry%% *}
name=${entry#* }

if [ "$mode" = check ]; then
    printf '%s\n' "$name"
    exit 0
fi

[ "$mode" = go ] || exit 1

if command -v doas >/dev/null 2>&1; then root="doas -n"
elif command -v sudo >/dev/null 2>&1; then root="sudo -n"
else exit 4; fi

if ! $root efibootmgr --bootnext "$num" >/dev/null 2>&1; then
    command -v notify-send >/dev/null 2>&1 && notify-send -a Island \
        "Couldn't switch to $name" \
        "efibootmgr needs a no-password rule. Settings › Home › Power Menu › Other OS shows how."
    exit 5
fi

exec loginctl reboot
