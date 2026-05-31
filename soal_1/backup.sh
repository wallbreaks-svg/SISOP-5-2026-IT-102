#!/bin/bash
set -e

TIMESTAMP=$(date +"%d%m%Y-%H%M%S")
BACKUP_NAME="farewell_backup_${TIMESTAMP}.zip"
OUTPUT="osboot/${BACKUP_NAME}"

FILES=()
[ -f "osboot/bzImage" ]      && FILES+=("osboot/bzImage")
[ -f "osboot/single.gz" ]    && FILES+=("osboot/single.gz")
[ -f "osboot/multi.gz" ]     && FILES+=("osboot/multi.gz")
[ -f "osboot/farewell.iso" ] && FILES+=("osboot/farewell.iso")

if [ ${#FILES[@]} -eq 0 ]; then
  echo "[-] No files to backup!"
  exit 1
fi

echo "[*] Backing up: ${FILES[*]}"
zip "$OUTPUT" "${FILES[@]}"

# Hapus file aslinya setelah dibackup
rm -f "${FILES[@]}"

echo "[+] Backup saved to: ${OUTPUT}"
