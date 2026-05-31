#!/bin/bash

KERNEL="osboot/bzImage"
SINGLE="osboot/single.gz"
MULTI="osboot/multi.gz"
ISO="osboot/farewell.iso"

QEMU_OPTS="-m 512M -nographic -serial mon:stdio -netdev user,id=net0,hostfwd=tcp::2222-:22 -device virtio-net-pci,netdev=net0"

case "$1" in
  --single)
    echo "[*] Booting Single User..."
    qemu-system-x86_64 $QEMU_OPTS \
      -kernel "$KERNEL" \
      -initrd "$SINGLE" \
      -append "console=ttyS0 rdinit=/init"
    ;;
  --multi)
    echo "[*] Booting Multi User..."
    qemu-system-x86_64 $QEMU_OPTS \
      -kernel "$KERNEL" \
      -initrd "$MULTI" \
      -append "console=ttyS0 rdinit=/init"
    ;;
  --all)
    echo "[*] Booting from ISO..."
    qemu-system-x86_64 \
      -m 512M \
      -cdrom "$ISO" \
      -boot d \
      -nographic \
      -serial mon:stdio
    ;;
  *)
    echo "Usage: $0 [--single|--multi|--all]"
    exit 1
    ;;
esac
