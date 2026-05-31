#!/bin/bash
set -e

WORK="single_rootfs"
OUTPUT="osboot/single.gz"

mkdir -p osboot

# Cleanup
rm -rf "$WORK"
mkdir -p "$WORK"

# Buat direktori sesuai spec
mkdir -p "$WORK"/{bin,dev,proc,sys,etc,tmp,root}

# Copy BusyBox
BUSYBOX=$(which busybox)
cp "$BUSYBOX" "$WORK/bin/busybox"

cp apk_v2/sbin/apk.static "$WORK/bin/party"
chmod +x "$WORK/bin/party"

# Install semua applet BusyBox
cd "$WORK/bin"
for applet in $(./busybox --list); do
  ln -sf busybox "$applet" 2>/dev/null || true
done
cd - > /dev/null

# Buat device nodes
sudo mknod -m 666 "$WORK/dev/null"    c 1 3
sudo mknod -m 666 "$WORK/dev/tty"     c 5 0
sudo mknod -m 666 "$WORK/dev/console" c 5 1
sudo mknod -m 666 "$WORK/dev/random"  c 1 8
sudo mknod -m 666 "$WORK/dev/urandom" c 1 9

# Set permission tmp
chmod 1777 "$WORK/tmp"

# Buat init script
cat > "$WORK/init" << 'INIT'
#!/bin/sh
mount -t proc none /proc
mount -t sysfs none /sys
mount -t devtmpfs none /dev 2>/dev/null || true

# Setup network
ifconfig eth0 up
udhcpc -i eth0 -q 2>/dev/null || true

hostname farewell
echo "Welcome to Farewell Party OS (Single User)"
exec /bin/sh

# Set hostname
hostname farewell

echo "Welcome to Farewell Party OS (Single User)"

# Login sebagai root langsung
exec /bin/sh
INIT

chmod +x "$WORK/init"

# Set ownership root
sudo chown -R root:root "$WORK"
sudo chmod 700 "$WORK/root"

# Setup apk database structure
mkdir -p "$WORK/lib/apk/db"
mkdir -p "$WORK/etc/apk/keys"
mkdir -p "$WORK/var/cache/apk"
touch "$WORK/lib/apk/db/installed"
touch "$WORK/lib/apk/db/lock"
touch "$WORK/lib/apk/db/triggers"
touch "$WORK/lib/apk/db/world"
touch "$WORK/etc/apk/world"
echo "http://dl-cdn.alpinelinux.org/alpine/v3.18/main" > "$WORK/etc/apk/repositories"
echo "x86_64" > "$WORK/etc/apk/arch"

# Copy hello_fuse program
cp hello_fuse "$WORK/bin/hello_fuse"
chmod +x "$WORK/bin/hello_fuse"

# Pack jadi initramfs
cd "$WORK"
find . | cpio -H newc -o 2>/dev/null | gzip > "../${OUTPUT}"
cd ..

# Cleanup
rm -rf "$WORK"

echo "[+] Done! Output: ${OUTPUT}"
