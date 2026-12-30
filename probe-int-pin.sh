#!/bin/sh
# Can pin 77 deliver real touch interrupts with a weaker pull-up? (README, Phase 15)
#
# For each pull-up setting, with bit 7 clear, this counts interrupts for 5 s
# hands off and 5 s while you touch the screen.
#   working pin : close to 0 hands off, many while touching
#   dead pin    : 0 and 0
#   stuck pin   : hundreds in both (this is what fix_gpio_pad.sh gives you)
#
# Touch may stop working while this runs (about 50 s). The original register value
# is written back on exit, Ctrl-C and SIGTERM. After a crash or kill -9, reboot.
# Needs: root, devmem or devmem2, and iomem=relaxed on STRICT_DEVMEM kernels.
# Fujitsu Q506 only: the address is hard-coded.
set -u
ADDR=0xFED9D810
SECS=${SECS:-5}
IRQS=${IRQS:-/proc/interrupts}
DMI=${DMI:-/sys/class/dmi/id/product_name}

rd() {
    case $TOOL in
        devmem) devmem $ADDR 32 ;;
        *) devmem2 $ADDR w | awk 'END { print $NF }' ;;
    esac
}
wr() {
    case $TOOL in
        devmem) devmem $ADDR 32 "$1" ;;
        *) devmem2 $ADDR w "$1" >/dev/null ;;
    esac
}
count() { awk '/04F3200A/ { for (i = 2; $i ~ /^[0-9]+$/; i++) n += $i } END { print n + 0 }' "$IRQS"; }
window() { a=$(count); sleep "$SECS"; b=$(count); echo $((b - a)); }

grep -q "^FARQ0600" "$DMI" 2>/dev/null || { echo "Not a Fujitsu Q506 (FARQ0600x). Nothing was touched." >&2; exit 1; }
if command -v devmem >/dev/null; then TOOL=devmem
elif command -v devmem2 >/dev/null; then TOOL=devmem2
else echo "Install devmem2 first." >&2; exit 1; fi
grep -q 04F3200A "$IRQS" || { echo "No 04F3200A touchscreen interrupt here. Wrong tablet, or driver not bound." >&2; exit 1; }

die() { echo "$1" >&2; exit 1; }
# do two values agree on every field the pin driver knows, plus bit 7?
same() { [ -n "$1" ] && [ -n "$2" ] && [ $(($1 & 0xF0FF8780)) -eq $(($2 & 0xF0FF8780)) ]; }
restore() {
    wr "$orig"; now=$(rd)
    if same "$now" "$orig"; then echo "Restored: $now"
    else echo "RESTORE FAILED: register is '$now', should be $orig. Reboot now." >&2; exit 1; fi
}

orig=$(rd)
case $orig in 0x????????) ;; *) die "Could not read the register (got '$orig'). Root? iomem=relaxed?" ;; esac
# interrupt 5, pull-up 0xD, GPIO input; only bit 7 and undefined or read-only bits may differ
[ $((orig & 0xFFFF8F00)) -eq $((0x50D08200)) ] || die "Unexpected register value $orig. Nothing was written."
trap restore EXIT
trap 'exit 130' INT TERM HUP

echo "Original: $orig"
for t in D:as-shipped C:1k A:5k 9:20k; do
    # keep everything except the pull-up (bits 20-23) and bit 7
    new=$(printf '0x%08X' $(((orig & 0xFF0FFF7F) | (0x${t%%:*} << 20))))
    wr "$new"; now=$(rd)
    same "$now" "$new" || die "Write failed: wanted $new, register reads '$now'."
    echo; echo "Pull-up ${t#*:} (0x${t%%:*}), register $now"
    echo "  HANDS OFF"; off=$(window)
    echo "  >>> TOUCH AND DRAG NOW"; on=$(window)
    if [ "$off" -eq 0 ] && [ "$on" -eq 0 ]; then v="dead"
    elif [ "$off" -le 5 ] && [ "$on" -gt 20 ]; then v="CANDIDATE: now check that touch really works"
    elif [ "$off" -gt 100 ]; then v="stuck or noisy"
    else v="inconclusive"; fi
    echo "  hands off: $off   touching: $on   -> $v"
done
