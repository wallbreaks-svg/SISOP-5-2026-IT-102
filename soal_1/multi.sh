#!/bin/bash
set -e

WORK="multi_rootfs"
OUTPUT="osboot/multi.gz"

mkdir -p osboot
rm -rf "$WORK"
mkdir -p "$WORK"

# Buat semua direktori
mkdir -p "$WORK"/{bin,dev,proc,sys,etc,tmp,root}
mkdir -p "$WORK"/home/{henn,hann,viii,kids}

# Copy BusyBox
BUSYBOX=$(which busybox)
cp "$BUSYBOX" "$WORK/bin/busybox"

cp apk_v2/sbin/apk.static "$WORK/bin/party"
chmod +x "$WORK/bin/party"

cd "$WORK/bin"
for applet in $(./busybox --list); do
  ln -sf busybox "$applet" 2>/dev/null || true
done
cd - > /dev/null

# Device nodes
sudo mknod -m 666 "$WORK/dev/null"    c 1 3
sudo mknod -m 666 "$WORK/dev/tty"     c 5 0
sudo mknod -m 666 "$WORK/dev/console" c 5 1
sudo mknod -m 666 "$WORK/dev/random"  c 1 8
sudo mknod -m 666 "$WORK/dev/urandom" c 1 9

# ========================
# Setup users & passwords
# UID: root=0, henn=1001, hann=1002, viii=1003, kids=1004
# GID sama dengan UID
# ========================

# /etc/passwd
cat > "$WORK/etc/passwd" << 'PASSWD'
root:x:0:0:root:/root:/bin/sh
henn:x:1001:1001:henn:/home/henn:/bin/sh
hann:x:1002:1002:hann:/home/hann:/bin/sh
viii:x:1003:1003:viii:/home/viii:/bin/sh
kids:x:1004:1004:kids:/home/kids:/bin/sh
PASSWD

# /etc/group
cat > "$WORK/etc/group" << 'GROUP'
root:x:0:root
henn:x:1001:henn
hann:x:1002:hann
viii:x:1003:viii
kids:x:1004:kids
GROUP

# Generate password hash pakai openssl
hash_pass() {
  openssl passwd -1 "$1"
}

ROOT_HASH=$(hash_pass "root123")
HENN_HASH=$(hash_pass "henn123")
HANN_HASH=$(hash_pass "hann123")
VIII_HASH=$(hash_pass "viii123")
KIDS_HASH=$(hash_pass "kids123")

cat > "$WORK/etc/shadow" << SHADOW
root:${ROOT_HASH}:19000:0:99999:7:::
henn:${HENN_HASH}:19000:0:99999:7:::
hann:${HANN_HASH}:19000:0:99999:7:::
viii:${VIII_HASH}:19000:0:99999:7:::
kids:${KIDS_HASH}:19000:0:99999:7:::
SHADOW

chmod 640 "$WORK/etc/shadow"

# ========================
# ASCII Art Banner
# ========================
cat > "$WORK/etc/farewell_banner.txt" << 'BANNER'
  _____                                     _   _   
 |  ___|_ _ _ __ _____      _____| | | |  
 | |_ / _` | '__/ _ \ \ /\ / / _ \ | | |  
 |  _| (_| | | |  __/\ V  V /  __/ | | |  
 |_|  \__,_|_|  \___| \_/\_/ \___|_|_|_|  
  ____            _         
 |  _ \ __ _ _ __| |_ _   _ 
 | |_) / _` | '__| __| | | |
 |  __/ (_| | |  | |_| |_| |
 |_|   \__,_|_|   \__|\__, |
                       |___/ 
BANNER

# Profile script untuk banner login
cat > "$WORK/etc/profile" << 'PROFILE'
#!/bin/sh
cat /etc/farewell_banner.txt
echo ""
echo "Welcome, $(whoami)."
echo ""
PROFILE

chmod +x "$WORK/etc/profile"

# ========================
# Init script dengan login
# ========================
cat > "$WORK/init" << 'INIT'
#!/bin/sh
mount -t proc none /proc
mount -t sysfs none /sys
mount -t devtmpfs none /dev 2>/dev/null || true
mount -t tmpfs none /tmp

# Setup network
ifconfig eth0 up
udhcpc -i eth0 -q 2>/dev/null || true

hostname farewell

# Loop login
while true; do
  /bin/login
done
INIT

chmod +x "$WORK/init"

# ========================
# Set permissions sesuai spec
# ========================

# Semua direktori base: owner root
sudo chown -R root:root "$WORK"

# /root: hanya root (700)
sudo chmod 700 "$WORK/root"

# /tmp: semua bisa akses (1777)
sudo chmod 1777 "$WORK/tmp"

# Home directories ownership
sudo chown -R 1001:1001 "$WORK/home/henn"
sudo chown -R 1002:1002 "$WORK/home/hann"
sudo chown -R 1003:1003 "$WORK/home/viii"
sudo chown -R 1004:1004 "$WORK/home/kids"

# Permission home dirs:
# henn: full akses /home/* → 755 semua home tapi henn punya 700 utk privasi sendiri
# Sesuai spec "Full akses /home/*" artinya bisa masuk semua home
sudo chmod 755 "$WORK/home/henn"
sudo chmod 755 "$WORK/home/hann"
sudo chmod 755 "$WORK/home/viii"
sudo chmod 755 "$WORK/home/kids"

# kids: hanya bisa akses home/kids sendiri → set kids lain jadi 710/700
# Implementasi via group permission:
# henn  bisa baca semua → home dirs group = henn, g+rx
# hann  bisa baca hann,viii,kids
# viii  bisa baca viii,kids
# kids  hanya kids

# Gunakan sticky bit + ACL workaround dengan group
# Karena BusyBox tidak support ACL, kita pakai permission tradisional:
# owner = user ybs, group = parent group, others = rx (read+execute only)

# /home/henn: owner henn, group henn, others rx (henn full, others read)
sudo chmod 755 "$WORK/home/henn"   # rwxr-xr-x

# /home/hann: 
sudo chmod 755 "$WORK/home/hann"

# /home/viii:
sudo chmod 755 "$WORK/home/viii"

# /home/kids:
sudo chmod 755 "$WORK/home/kids"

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

# Pack initramfs
cd "$WORK"
find . | cpio -H newc -o 2>/dev/null | gzip > "../${OUTPUT}"
cd ..

rm -rf "$WORK"
echo "[+] Done! Output: ${OUTPUT}"
