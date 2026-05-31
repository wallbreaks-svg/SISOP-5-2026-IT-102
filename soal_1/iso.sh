#!/bin/bash
set -e

ISO_DIR="iso_build"
OUTPUT="osboot/farewell.iso"

mkdir -p osboot

# Cek file yang dibutuhkan
[ -f "osboot/bzImage" ]   || { echo "[-] bzImage not found! Run kernel.sh first"; exit 1; }
[ -f "osboot/single.gz" ] || { echo "[-] single.gz not found! Run single.sh first"; exit 1; }
[ -f "osboot/multi.gz" ]  || { echo "[-] multi.gz not found! Run multi.sh first"; exit 1; }

# Buat struktur ISO
rm -rf "$ISO_DIR"
mkdir -p "$ISO_DIR/boot/grub"

# Copy kernel dan filesystem
cp osboot/bzImage  "$ISO_DIR/boot/"
cp osboot/single.gz "$ISO_DIR/boot/"
cp osboot/multi.gz  "$ISO_DIR/boot/"

# Buat GRUB config dengan boot menu
cat > "$ISO_DIR/boot/grub/grub.cfg" << 'GRUB'
set timeout=10
set default=0

menuentry "Farewell Party - Single User" {
    linux /boot/bzImage quiet
    initrd /boot/single.gz
}

menuentry "Farewell Party - Multi User" {
    linux /boot/bzImage quiet
    initrd /boot/multi.gz
}
GRUB

# Build ISO pakai grub-mkrescue
grub-mkrescue -o "$OUTPUT" "$ISO_DIR" 2>/dev/null
rm -rf "$ISO_DIR"

echo "[+] Done! Output: ${OUTPUT}"
