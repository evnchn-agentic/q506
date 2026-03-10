#!/usr/bin/env python3
"""Fix GPIO pad for ELAN touchscreen interrupt - pin 77, Southeast community."""
import mmap, struct, os

SE_BASE = 0xFED98000
PAD_OFFSET = 0x5810  # Pin 77: family 5 base 0x5800 + index 2 * 8

fd = os.open("/dev/mem", os.O_RDWR | os.O_SYNC)
mm = mmap.mmap(fd, 0x8000, mmap.MAP_SHARED, mmap.PROT_READ | mmap.PROT_WRITE,
               offset=SE_BASE)

padcfg0 = struct.unpack('<I', mm[PAD_OFFSET:PAD_OFFSET+4])[0]
padcfg1 = struct.unpack('<I', mm[PAD_OFFSET+4:PAD_OFFSET+8])[0]
pmode = (padcfg0 >> 9) & 0x7
print("Before: padcfg0=0x%08x padcfg1=0x%08x PMODE=%d" % (padcfg0, padcfg1, pmode))

if pmode == 0:
    print("Already in GPIO mode, nothing to do.")
else:
    new = padcfg0 & ~(0x7 << 9)  # Clear PMODE to 0
    new |= (1 << 7)              # GPIOTXDIS=1 (input only)
    new &= ~(1 << 8)             # GPIORXDIS=0 (enable input)
    print("Writing: padcfg0=0x%08x PMODE=%d" % (new, (new >> 9) & 7))
    struct.pack_into('<I', mm, PAD_OFFSET, new)
    v = struct.unpack('<I', mm[PAD_OFFSET:PAD_OFFSET+4])[0]
    print("Verify: padcfg0=0x%08x PMODE=%d" % (v, (v >> 9) & 7))

mm.close()
os.close(fd)
print("Done!")
