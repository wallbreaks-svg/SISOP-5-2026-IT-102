# SISOP-5-2026-IT-102

Laporan Resmi Praktikum Sistem Operasi Modul 5 2026

Achmad Rifqy Aqila
5027251102

---

# Soal 1 - Farewell Party

## Struktur Folder

```
soal_1/
  ├── .config             # config kernel linux
  ├── backup.sh           # script backup hasil build
  ├── hello_fuse.c        # source code program FUSE
  ├── iso.sh              # script buat bikin bootable ISO
  ├── kernel.sh           # script compile linux kernel
  ├── multi.sh            # script buat bikin multi-user filesystem
  ├── osboot/             # folder hasil build
  │   └── farewell_backup_[DDMMYYYY-HHMMSS].zip
  ├── qemu.sh             # script buat jalanin qemu
  └── single.sh           # script buat bikin single-user filesystem
```

---

## Requirements

Install dependencies berikut sebelum menjalankan script:

```bash
sudo apt update
sudo apt install -y \
  build-essential bc bison flex libssl-dev libelf-dev \
  wget curl git cpio gzip \
  qemu-system-x86 \
  grub-pc-bin grub-common xorriso \
  busybox-static \
  libfuse-dev gcc \
  zip unzip
```

---

## Cara Menjalankan

### 1. Compile Kernel
```bash
bash kernel.sh
```

### 2. Build Single-User Filesystem
```bash
sudo bash single.sh
```

### 3. Build Multi-User Filesystem
```bash
sudo bash multi.sh
```

### 4. Build Bootable ISO
```bash
sudo bash iso.sh
```

### 5. Boot OS
```bash
./qemu.sh --single   # Boot single-user langsung
./qemu.sh --multi    # Boot multi-user langsung
./qemu.sh --all      # Boot dari ISO dengan GRUB menu
```

> Untuk keluar dari QEMU: tekan `Ctrl+A` lalu `X`

### 6. Backup
```bash
sudo bash backup.sh
```

---

## Penjelasan Script

### kernel.sh

Script ini bertugas mendownload dan mengcompile Linux kernel 6.1.1.

```bash
KERNEL_VERSION="6.1.1"
KERNEL_DIR="linux-${KERNEL_VERSION}"
KERNEL_TAR="${KERNEL_DIR}.tar.xz"
OUTPUT="osboot/bzImage"
```
Mendefinisikan variabel versi kernel, nama folder, nama file tar, dan path output.

```bash
wget "https://cdn.kernel.org/pub/linux/kernel/v6.x/${KERNEL_TAR}"
```
Download source code kernel dari kernel.org.

```bash
if [ -f "../.config" ]; then
  cp ../.config .config
  make olddefconfig
else
  make defconfig
fi
```
Jika ada file `.config` custom maka digunakan, jika tidak maka generate konfigurasi default dengan `defconfig`.

```bash
make -j$(nproc) bzImage
```
Compile kernel menggunakan semua core CPU (`nproc`) untuk mempercepat proses. Output berupa `bzImage` yaitu kernel Linux yang sudah dikompresi.

```bash
scripts/config --disable CONFIG_WERROR
scripts/config --enable CONFIG_FUSE_FS
make olddefconfig
```
Menonaktifkan `CONFIG_WERROR` agar warning tidak dianggap error saat compile, dan mengaktifkan `CONFIG_FUSE_FS` agar kernel support FUSE.

---

### single.sh

Script ini membuat single-user initramfs filesystem.

```bash
WORK="single_rootfs"
OUTPUT="osboot/single.gz"
```
Mendefinisikan nama folder kerja sementara dan path output.

```bash
mkdir -p "$WORK"/{bin,dev,proc,sys,etc,tmp,root}
```
Membuat struktur direktori standar Linux sesuai spesifikasi.

```bash
BUSYBOX=$(which busybox)
cp "$BUSYBOX" "$WORK/bin/busybox"
for applet in $(./busybox --list); do
  ln -sf busybox "$applet" 2>/dev/null || true
done
```
Copy binary BusyBox ke filesystem lalu buat symlink untuk setiap applet (perintah) yang tersedia seperti `ls`, `cat`, `mkdir`, dll. BusyBox adalah program tunggal yang menggabungkan banyak utilitas Unix standar.

```bash
sudo mknod -m 666 "$WORK/dev/null"    c 1 3
sudo mknod -m 666 "$WORK/dev/tty"     c 5 0
sudo mknod -m 666 "$WORK/dev/console" c 5 1
```
Membuat device nodes yang dibutuhkan kernel. `mknod` membuat file device dengan tipe karakter (`c`) dan major:minor number tertentu. Ini diperlukan agar program bisa berinteraksi dengan hardware.

```bash
cat > "$WORK/init" << 'INIT'
#!/bin/sh
mount -t proc none /proc
mount -t sysfs none /sys
mount -t devtmpfs none /dev 2>/dev/null || true
hostname farewell
exec /bin/sh
INIT
```
Membuat script `init` yang dijalankan pertama kali saat kernel boot. Script ini:
- Mount `/proc` untuk informasi proses
- Mount `/sys` untuk informasi sistem
- Mount `/dev` untuk device files
- Set hostname menjadi `farewell`
- Jalankan shell langsung sebagai root

```bash
find . | cpio -H newc -o 2>/dev/null | gzip > "../${OUTPUT}"
```
Pack seluruh isi folder menjadi initramfs format `cpio` lalu dikompresi dengan `gzip`. Format ini yang dikenali kernel Linux sebagai initial RAM filesystem.

---

### multi.sh

Script ini membuat multi-user filesystem dengan manajemen user dan permission.

```bash
mkdir -p "$WORK"/home/{henn,hann,viii,kids}
```
Membuat home directory untuk setiap user.

```bash
cat > "$WORK/etc/passwd" << 'PASSWD'
root:x:0:0:root:/root:/bin/sh
henn:x:1001:1001:henn:/home/henn:/bin/sh
...
PASSWD
```
Membuat file `/etc/passwd` yang berisi informasi user. Format setiap baris: `username:password:UID:GID:info:home:shell`. Password berisi `x` karena password hash disimpan di `/etc/shadow`.

```bash
ROOT_HASH=$(openssl passwd -1 "root123")
cat > "$WORK/etc/shadow" << SHADOW
root:${ROOT_HASH}:19000:0:99999:7:::
SHADOW
```
Generate password hash menggunakan `openssl passwd -1` (MD5) dan simpan di `/etc/shadow`. File ini hanya bisa dibaca oleh root (permission 640).

```bash
cat > "$WORK/etc/profile" << 'PROFILE'
#!/bin/sh
cat /etc/farewell_banner.txt
echo ""
echo "Welcome, $(whoami)."
PROFILE
```
Script `/etc/profile` dijalankan otomatis saat user login. Menampilkan ASCII art banner Farewell Party dan pesan welcome dengan nama user yang login menggunakan `whoami`.

```bash
cat > "$WORK/init" << 'INIT'
#!/bin/sh
mount -t proc none /proc
...
while true; do
  /bin/login
done
INIT
```
Init script untuk multi-user menjalankan `/bin/login` dalam loop, sehingga setelah logout akan kembali ke prompt login.

```bash
sudo chown -R 1001:1001 "$WORK/home/henn"
sudo chmod 700 "$WORK/root"
sudo chmod 1777 "$WORK/tmp"
```
Set ownership dan permission sesuai spesifikasi:
- Home directory dimiliki oleh user yang bersangkutan (UID 1001-1004)
- `/root` hanya bisa diakses root (700 = rwx------)
- `/tmp` bisa diakses semua user dengan sticky bit (1777 = rwxrwxrwt)

---

### iso.sh

Script ini membuat bootable ISO menggunakan GRUB bootloader.

```bash
mkdir -p "$ISO_DIR/boot/grub"
cp osboot/bzImage  "$ISO_DIR/boot/"
cp osboot/single.gz "$ISO_DIR/boot/"
cp osboot/multi.gz  "$ISO_DIR/boot/"
```
Membuat struktur folder ISO dan copy file-file yang dibutuhkan.

```bash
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
```
Membuat konfigurasi GRUB dengan 2 menu entry. `linux` menentukan kernel yang digunakan, `initrd` menentukan initial ramdisk (filesystem) yang diload. `timeout=10` artinya GRUB akan auto boot setelah 10 detik.

```bash
grub-mkrescue -o "$OUTPUT" "$ISO_DIR"
```
Membuat file ISO bootable dari folder yang sudah disiapkan menggunakan `grub-mkrescue`.

---

### qemu.sh

Script ini menjalankan OS di QEMU virtual machine.

```bash
QEMU_OPTS="-m 512M -nographic -serial mon:stdio -netdev user,id=net0,hostfwd=tcp::2222-:22 -device virtio-net-pci,netdev=net0"
```
Opsi QEMU:
- `-m 512M`: alokasi RAM 512MB
- `-nographic`: tanpa GUI, output ke terminal
- `-serial mon:stdio`: redirect serial port ke terminal
- `-netdev user`: gunakan user-mode networking (NAT)
- `-device virtio-net-pci`: network card virtual menggunakan driver virtio

```bash
# --single dan --multi
qemu-system-x86_64 $QEMU_OPTS \
  -kernel "$KERNEL" \
  -initrd "$SINGLE" \
  -append "console=ttyS0 rdinit=/init"
```
Boot langsung dengan kernel dan initrd tanpa perlu ISO. Parameter kernel:
- `console=ttyS0`: output kernel ke serial port (ttyS0)
- `rdinit=/init`: program pertama yang dijalankan kernel adalah `/init`

```bash
# --all
qemu-system-x86_64 \
  -m 512M \
  -cdrom "$ISO" \
  -boot d \
  -nographic \
  -serial mon:stdio
```
Boot dari ISO seperti CD-ROM. `-boot d` artinya boot dari CD-ROM (drive D).

```bash
stty sane
```
Setelah QEMU exit, `stty sane` dijalankan untuk mengembalikan terminal ke kondisi normal karena QEMU mode nographic mengubah setting terminal.

---

### backup.sh

Script ini membuat backup semua file hasil build.

```bash
TIMESTAMP=$(date +"%d%m%Y-%H%M%S")
BACKUP_NAME="farewell_backup_${TIMESTAMP}.zip"
```
Generate nama file backup dengan timestamp format DDMMYYYY-HHMMSS menggunakan perintah `date`.

```bash
FILES=()
[ -f "osboot/bzImage" ]      && FILES+=("osboot/bzImage")
[ -f "osboot/single.gz" ]    && FILES+=("osboot/single.gz")
[ -f "osboot/multi.gz" ]     && FILES+=("osboot/multi.gz")
[ -f "osboot/farewell.iso" ] && FILES+=("osboot/farewell.iso")
```
Cek file mana saja yang ada menggunakan `-f` (file exists), lalu masukkan ke array `FILES` menggunakan `&&` (AND operator).

```bash
zip "$OUTPUT" "${FILES[@]}"
rm -f "${FILES[@]}"
```
Zip semua file ke dalam satu archive, lalu hapus file aslinya setelah dibackup.

---

### hello_fuse.c

Program FUSE sederhana yang membuat virtual filesystem dengan satu file `/hello`.

```c
#define FUSE_USE_VERSION 26
#include <fuse.h>
```
Mendefinisikan versi FUSE API yang digunakan (versi 26) dan include header FUSE.

```c
static const char *hello_str = "Hello from FUSE!\n";
static const char *hello_path = "/hello";
```
Mendefinisikan konten file virtual dan path-nya.

```c
static int hello_getattr(const char *path, struct stat *stbuf) {
    if (strcmp(path, "/") == 0) {
        stbuf->st_mode = S_IFDIR | 0755;  // directory
    } else if (strcmp(path, hello_path) == 0) {
        stbuf->st_mode = S_IFREG | 0444;  // regular file, read-only
        stbuf->st_size = strlen(hello_str);
    }
}
```
Callback `getattr` dipanggil kernel saat butuh informasi tentang file/direktori (seperti perintah `stat`). Di sini kita definisikan `/` sebagai direktori dan `/hello` sebagai file read-only.

```c
static int hello_readdir(const char *path, void *buf, fuse_fill_dir_t filler, ...) {
    filler(buf, ".", NULL, 0);
    filler(buf, "..", NULL, 0);
    filler(buf, hello_path + 1, NULL, 0);  // "hello"
}
```
Callback `readdir` dipanggil saat perintah `ls` dijalankan. Kita daftarkan `.`, `..`, dan `hello` sebagai isi direktori.

```c
static int hello_read(const char *path, char *buf, size_t size, off_t offset, ...) {
    memcpy(buf, hello_str + offset, size);
    return size;
}
```
Callback `read` dipanggil saat file dibaca (seperti perintah `cat`). Kita copy string `"Hello from FUSE!\n"` ke buffer dengan mempertimbangkan offset.

```c
static struct fuse_operations hello_oper = {
    .getattr = hello_getattr,
    .readdir = hello_readdir,
    .open    = hello_open,
    .read    = hello_read,
};

int main(int argc, char *argv[]) {
    return fuse_main(argc, argv, &hello_oper, NULL);
}
```
Mendaftarkan semua callback ke struct `fuse_operations` lalu jalankan FUSE dengan `fuse_main`. FUSE akan otomatis handle mounting dan komunikasi dengan kernel.

---

## Internet Access

Setup network di dalam OS setelah boot:

```sh
ip addr add 10.0.2.15/24 dev eth0
ip link set eth0 up
ip route add default via 10.0.2.2
echo "nameserver 8.8.8.8" > /etc/resolv.conf
```

Penjelasan:
- `ip addr add 10.0.2.15/24 dev eth0`: set IP address ke eth0
- `ip link set eth0 up`: aktifkan interface eth0
- `ip route add default via 10.0.2.2`: set default gateway (IP gateway QEMU user networking)
- `echo "nameserver 8.8.8.8" > /etc/resolv.conf`: set DNS server

Test koneksi:
```sh
wget http://example.com
```

> Note: `ping` tidak bisa digunakan karena QEMU user networking memblok ICMP, tapi `wget` (TCP) berjalan normal.

---

## Package Manager (`party`)

Package manager `party` berbasis binary `apk` dari Alpine Linux v3.18 yang di-rename menjadi `party`. Bypass TLS verification menggunakan flag `--allow-untrusted` dan repository HTTP.

```sh
# Update package list
party --allow-untrusted update

# Install package
party --allow-untrusted add <package>

# Contoh install nano
party --allow-untrusted add nano
```

---

## FUSE

```sh
# Install FUSE library
party --allow-untrusted add fuse

# Jalankan program FUSE
mkdir -p /mnt/hello
/bin/hello_fuse /mnt/hello

# Test
ls /mnt/hello        # output: hello
cat /mnt/hello/hello # output: Hello from FUSE!
```

---

## Spesifikasi OS

### Single-User

| Item | Keterangan |
|---|---|
| User | root only |
| Direktori | bin/, dev/, proc/, sys/, etc/, tmp/, root/ |
| Access | root bisa akses apapun |

### Multi-User

#### Users & Password

| User | Password |
|---|---|
| root | root123 |
| henn | henn123 |
| hann | hann123 |
| viii | viii123 |
| kids | kids123 |

#### Access Control

| User | Access |
|---|---|
| root | Akses penuh ke semua direktori |
| henn | Full akses /home/*, gabisa akses /root |
| hann | Full akses /home/{hann,viii,kids}, gabisa akses /root & /home/henn |
| viii | Full akses /home/{viii,kids}, gabisa akses /root & /home/{henn,hann} |
| kids | Full akses /home/kids, gabisa akses /root & /home/{henn,hann,viii} |
| All | Read & execute only, full akses /tmp |