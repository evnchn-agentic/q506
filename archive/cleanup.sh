#!/bin/sh
set -e

echo "=== Cleaning up GRUB ==="
cp /tmp/40_custom /etc/grub.d/40_custom
chmod +x /etc/grub.d/40_custom
cat /etc/grub.d/40_custom

echo ""
echo "=== Cleaning up ESP ==="
# Remove Windows boot files and old DSDT
rm -rf /boot/efi/EFI/Microsoft
rm -f /boot/efi/dsdt_fixed.aml
ls -la /boot/efi/
ls -la /boot/efi/EFI/

echo ""
echo "=== Regenerating GRUB config ==="
grub-mkconfig -o /boot/grub/grub.cfg 2>&1

echo ""
echo "=== Deleting Windows and Microsoft reserved partitions ==="
# Delete p5 (Windows NTFS), p4 (Microsoft reserved)
echo -e "d\n5\nd\n4\nw\n" | fdisk /dev/mmcblk1

echo ""
echo "=== Setting up p2 as swap ==="
mkswap /dev/mmcblk1p2
SWAP_UUID=$(blkid -s UUID -o value /dev/mmcblk1p2)
echo "Swap UUID: $SWAP_UUID"

# Add swap to fstab if not already there
grep -q swap /etc/fstab || echo "UUID=$SWAP_UUID none swap sw 0 0" >> /etc/fstab
swapon /dev/mmcblk1p2
echo "Swap enabled"

echo ""
echo "=== Current partition table ==="
fdisk -l /dev/mmcblk1

echo ""
echo "=== Expanding Alpine partition (p3) ==="
# This needs to: delete p3, recreate it with same start but larger end, then resize2fs
# Get current start sector of p3
START=$(fdisk -l /dev/mmcblk1 | grep 'mmcblk1p3' | awk '{print $2}')
echo "p3 starts at sector $START"

# Delete p3 and recreate to fill remaining space
echo -e "d\n3\nn\n3\n${START}\n\nw\n" | fdisk /dev/mmcblk1

# Force kernel to re-read partition table
partprobe /dev/mmcblk1 2>/dev/null || true
# Alternative: use blockdev
blockdev --rereadpt /dev/mmcblk1 2>/dev/null || true

echo ""
echo "=== Resizing filesystem ==="
resize2fs /dev/mmcblk1p3

echo ""
echo "=== Final state ==="
fdisk -l /dev/mmcblk1
echo ""
df -h /
echo ""
free -h
echo ""
cat /etc/fstab

echo ""
echo "=== Done! ==="
