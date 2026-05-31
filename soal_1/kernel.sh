#!/bin/bash
set -e

KERNEL_VERSION="6.1.1"
KERNEL_DIR="linux-${KERNEL_VERSION}"
KERNEL_TAR="${KERNEL_DIR}.tar.xz"
OUTPUT="osboot/bzImage"

mkdir -p osboot

# Download kernel
if [ ! -f "$KERNEL_TAR" ]; then
  echo "[*] Downloading Linux kernel ${KERNEL_VERSION}..."
  wget "https://cdn.kernel.org/pub/linux/kernel/v6.x/${KERNEL_TAR}"
fi

# Extract
if [ ! -d "$KERNEL_DIR" ]; then
  echo "[*] Extracting..."
  tar -xf "$KERNEL_TAR"
fi

cd "$KERNEL_DIR"

# Copy config jika ada
if [ -f "../.config" ]; then
  cp ../.config .config
  make olddefconfig
else
  make defconfig
fi

# Compile
echo "[*] Compiling kernel (ini butuh waktu lama)..."
make -j$(nproc) bzImage

# Copy output
cp arch/x86/boot/bzImage "../${OUTPUT}"
echo "[+] Done! Output: ${OUTPUT}"
