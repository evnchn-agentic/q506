#!/usr/bin/env python3
"""Scan Southeast community MMIO to find all pad config registers."""
import mmap, struct, os

SE_BASE = 0xFED98000
TARGET = 0x50d08201  # Known padcfg0 value for pin 77

fd = os.open("/dev/mem", os.O_RDONLY | os.O_SYNC)
mm = mmap.mmap(fd, 0x8000, mmap.MAP_SHARED, mmap.PROT_READ,
               offset=SE_BASE)

print("Scanning 0x4400-0x5000 for valid pad registers:")
found_target = False
for off in range(0x4400, 0x5000, 4):
    val = struct.unpack('<I', mm[off:off+4])[0]
    if val != 0xffffffff and val != 0x00000000:
        pmode = (val >> 9) & 7
        print("  0x%04x: 0x%08x  PMODE=%d%s" % (off, val, pmode,
              " *** TARGET ***" if val == TARGET else ""))
        if val == TARGET:
            found_target = True

if not found_target:
    print("\nTarget 0x%08x not found. Scanning 0x0000-0x8000:" % TARGET)
    for off in range(0, 0x8000, 4):
        val = struct.unpack('<I', mm[off:off+4])[0]
        if val == TARGET:
            print("  FOUND at offset 0x%04x!" % off)
            found_target = True

mm.close()
os.close(fd)
