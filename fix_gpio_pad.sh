#!/bin/sh
# Fix GPIO pad for ELAN touchscreen — Fujitsu Q506
# Sets bit 7 of Cherry Trail Southeast community pin 77's pad register.
# Requires: iomem=relaxed kernel parameter, root, /dev/mem
#
# Bit 7 (Gpio_Light_Mode) is cleared on this pin, putting the pad into
# "light mode" — a low-power state that disables interrupt delivery from
# the ELAN touch controller. This is by design: Intel's UEFI reference
# code marks this bit as NA (leave for OS driver) for touchscreen interrupt
# pins. Windows' GPIO driver sets it during init; Linux's pinctrl-cherryview
# doesn't — it has no definition for bit 7. Setting bit 7 disables light
# mode (active-low), restoring full GPIO operation. Confirmed via GRUB
# memrw: the BIOS value is 0x50D08201 (bit 7=0) on cold boot.
#
# Auto-detects the best available backend:
#   1. busybox devmem  (busybox applet, if enabled)
#   2. devmem2         (standalone package)
#   3. dd + od         (universal fallback, works on any POSIX system)

ADDR=0xFED9D810   # SE_BASE(0xFED98000) + PAD_OFFSET(0x5810) for pin 77
BIT7=0x80

# --- Backend detection ---

mem_read() {
    if [ "$BACKEND" = "devmem" ]; then
        devmem $ADDR 32
    elif [ "$BACKEND" = "devmem2" ]; then
        devmem2 $ADDR w 2>/dev/null | tail -1 | awk '{print $NF}'
    else
        hex=$(dd if=/dev/mem bs=4 count=1 skip=$((ADDR / 4)) 2>/dev/null | od -An -tx4 | tr -d ' \n')
        [ -n "$hex" ] && printf '0x%s' "$hex"
    fi
}

mem_write() {
    if [ "$BACKEND" = "devmem" ]; then
        devmem $ADDR 32 "$1"
    elif [ "$BACKEND" = "devmem2" ]; then
        devmem2 $ADDR w "$1" > /dev/null
    else
        _val=$((${1}))
        printf "$(printf '\\%03o\\%03o\\%03o\\%03o' \
            $((_val & 0xFF)) $(((_val >> 8) & 0xFF)) \
            $(((_val >> 16) & 0xFF)) $(((_val >> 24) & 0xFF)))" |
            dd of=/dev/mem bs=4 seek=$((ADDR / 4)) count=1 conv=notrunc 2>/dev/null
    fi
}

if devmem $ADDR 32 >/dev/null 2>&1; then
    BACKEND=devmem
elif command -v devmem2 >/dev/null 2>&1; then
    BACKEND=devmem2
else
    BACKEND=dd
fi
echo "Using backend: $BACKEND"

# --- Read ---

val=$(mem_read)
if [ -z "$val" ]; then
    echo "ERROR: Failed to read $ADDR. Is iomem=relaxed set? Are you root?" >&2
    exit 1
fi

bit7_set=$(( val & BIT7 ))
printf 'Before: padcfg0=0x%08x bit7=%d\n' "$val" "$(( bit7_set > 0 ))"

if [ "$bit7_set" -ne 0 ]; then
    echo "Bit 7 already set, nothing to do."
    exit 0
fi

# --- Write ---

# Set bit 7 — disable Gpio_Light_Mode (active-low: 1 = normal operation)
new=$(( val | BIT7 ))
printf 'Writing: padcfg0=0x%08x bit7=%d\n' "$new" "$(( (new & BIT7) > 0 ))"

mem_write $(printf '0x%08x' "$new")

# --- Verify ---

val=$(mem_read)
printf 'Verify:  padcfg0=0x%08x bit7=%d\n' "$val" "$(( (val & BIT7) > 0 ))"
if [ $(( val & BIT7 )) -eq 0 ]; then
    echo "ERROR: Bit 7 still not set after write!" >&2
    exit 1
fi
echo "Done!"
