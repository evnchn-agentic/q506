#!/bin/sh
# ARCHIVED: References the old Python fix script (fix_gpio_pad.py).
# Superseded by fix_gpio_pad.sh + fix-touchscreen-gpio boot service.
# Unbind touchscreen driver
echo i2c-04F3200A:00 > /sys/bus/i2c/drivers/i2c_hid_acpi/unbind 2>&1

# Fix GPIO pad
python3 /tmp/fix_gpio_pad.py 2>&1

# Rebind
sleep 1
echo i2c-04F3200A:00 > /sys/bus/i2c/drivers/i2c_hid_acpi/bind 2>&1
sleep 4

# Check
echo "DMESG:"
dmesg | tail -10
echo "IRQ:"
grep 04F3 /proc/interrupts
echo "GPIO:"
cat /sys/kernel/debug/gpio | grep gpio-77
echo "PINS:"
cat /sys/kernel/debug/pinctrl/INT33FF:03/pins | grep "pin 77"
