#!/usr/bin/env python3
# ARCHIVED: Uses incorrect bit-field layout from Phase 6 (PMODE at [11:9]).
# Phase 12 established the correct CHV layout: PMODE at [19:16], bit 7 is
# Gpio_Light_Mode (not GPIOTXDIS). See README.md Phase 12 for details.
padcfg0 = 0x50d08201
padcfg1 = 0x04c00044

print("padcfg0 = 0x%08x" % padcfg0)
print("padcfg1 = 0x%08x" % padcfg1)

# Cherry Trail padcfg0 fields:
print("  GPIOTXSTATE = %d" % (padcfg0 & 1))
print("  GPIORXSTATE = %d (current input value)" % ((padcfg0 >> 1) & 1))
print("  GPIOTXDIS = %d (1=output disabled)" % ((padcfg0 >> 7) & 1))
print("  GPIORXDIS = %d (1=input disabled)" % ((padcfg0 >> 8) & 1))
print("  PMODE = %d (0=GPIO, 1-3=native func)" % ((padcfg0 >> 9) & 0x7))
print("  INTSEL = %d (APIC routing)" % ((padcfg0 >> 20) & 0xF))
print("  RXINV = %d (1=invert input)" % ((padcfg0 >> 24) & 1))
print("  RXEVCFG = %d (0=level,1=edge,2=disabled,3=disabled)" % ((padcfg0 >> 25) & 0x3))

# Cherry Trail padcfg1 fields:
# Bits [13:10] = TERM (pull-up/down selection)
# 0=none, 1=20k down, 2=5k down, 4=none, 5=20k up, 6=5k up, 8=1k, 9=1k, 10=native
term = (padcfg1 >> 10) & 0xF
print("  TERM = %d" % term)
term_names = {0: "none", 1: "20k pulldown", 2: "5k pulldown", 4: "none",
              5: "20k pullup", 6: "5k pullup", 9: "1k pullup", 10: "native"}
print("  TERM meaning: %s" % term_names.get(term, "unknown"))
print("  IOSSTATE = %d" % (padcfg1 & 0xF))
print("  IOST = %d" % ((padcfg1 >> 4) & 0x3))
