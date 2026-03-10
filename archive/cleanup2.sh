#!/bin/sh
set -e

echo "=== Deleting partitions 4 (MSFT reserved) and 5 (Windows) ==="
sgdisk -d 5 /dev/mmcblk1
sgdisk -d 4 /dev/mmcblk1
sgdisk -p /dev/mmcblk1

echo ""
echo "=== Setting up p2 as swap ==="
mkswap -L SWAP /dev/mmcblk1p2
swapon /dev/mmcblk1p2
SWAP_UUID=$(blkid -s UUID -o value /dev/mmcblk1p2)
echo "Swap UUID: $SWAP_UUID"
grep -q swap /etc/fstab || echo "UUID=$SWAP_UUID none swap sw 0 0" >> /etc/fstab

echo ""
echo "=== Expanding p3 to fill freed space ==="
# Delete p3 and recreate with same start, max end
START=$(sgdisk -i 3 /dev/mmcblk1 | grep 'First sector' | awk '{print $3}')
echo "p3 current start: $START"
sgdisk -d 3 -n 3:${START}:0 -t 3:8300 /dev/mmcblk1

echo ""
echo "=== Rereading partition table ==="
partprobe /dev/mmcblk1 2>/dev/null || blockdev --rereadpt /dev/mmcblk1 2>/dev/null || true
sleep 1

echo ""
echo "=== Resizing ext4 filesystem ==="
resize2fs /dev/mmcblk1p3

echo ""
echo "=== Final state ==="
sgdisk -p /dev/mmcblk1
echo ""
df -h /
echo ""
free -h
echo ""
cat /etc/fstab
echo ""
echo "=== Done! ==="
