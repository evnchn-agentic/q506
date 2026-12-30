#!/bin/sh
# Fix GPIO pad for ELAN touchscreen — Fujitsu Q506
# Sets bit 7 of Cherry Trail Southeast community pin 77's pad register.
# Requires: iomem=relaxed kernel parameter, root, /dev/mem
#
# This is a workaround, not a repair. On the tablet we tested, the pin's input
# reads a constant value: with bit 7 (Gpio_Light_Mode) clear, as the
# BIOS leaves it (0x50D08201), it reads high and no interrupts arrive.
# With bit 7 set it reads low, which an active-low interrupt sees as
# "always firing", so the kernel polls the panel ~500 times a second.
# See README Phase 15.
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

# Set bit 7 — the input now reads low, so the kernel polls the panel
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
