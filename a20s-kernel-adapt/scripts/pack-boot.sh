#!/bin/bash
# Signed boot 64MiB plan (pack step). Inputs via env, defaults = proven
# A20s boot facts from NOTES.md (TestKernel boot: header v1, NO ramdisk
# SAR, board SRPSF13B002, SEANDROIDENFORCE + SignerVer02/AVBf trailer).
# VERIFY page size / offsets / cmdline against a stock boot.img unpack
# before first flash; they are workflow inputs, not asserted facts.
# Env: IMAGE_GZ_DTB, OUT_BOOT, MKBOOTIMG, PAGE_SIZE=2048, BOARD=SRPSF13B002,
#      CMDLINE (default: existing proven permissive cmdline must be passed
#      in by parent - deliberately no default, wrong cmdline = no boot)
set -euo pipefail
IMAGE_GZ_DTB="${IMAGE_GZ_DTB:?}"; OUT_BOOT="${OUT_BOOT:-boot.img}"
MKBOOTIMG="${MKBOOTIMG:-mkbootimg}"; PAGE_SIZE="${PAGE_SIZE:-2048}"
BOARD="${BOARD:-SRPSF13B002}"; CMDLINE="${CMDLINE:?pass proven cmdline explicitly}"
test -f "$IMAGE_GZ_DTB"
# Header v1, no ramdisk (SAR), no second/dtbo in boot (stock dtbo kept).
"$MKBOOTIMG" --kernel "$IMAGE_GZ_DTB" --header_version 1 \
  --pagesize "$PAGE_SIZE" --board "$BOARD" --cmdline "$CMDLINE" \
  --os_version 11.0.0 --os_patch_level 2023-06-01 -o "$OUT_BOOT.tmp"
# Samsung trailer: SEANDROIDENFORCE marker (bootloader checks presence
# on unlocked/SAR Samsung boots of this era). SignerVer02/AVBf signing
# CANNOT be forged here - vbmeta must stay as the existing proven
# (permissive/disabled-verity) set; do not flash this boot with stock
# enforcing vbmeta. See README "Boot signing plan".
printf 'SEANDROIDENFORCE' >> "$OUT_BOOT.tmp"
size=$(stat -c%s "$OUT_BOOT.tmp")
[ "$size" -le 67108864 ] || { echo "BLOCKER: boot $size > 64MiB partition"; exit 1; }
# Pad to exact 64MiB partition size (67108864) like stock images.
truncate -s 67108864 "$OUT_BOOT.tmp"; mv "$OUT_BOOT.tmp" "$OUT_BOOT"
[ "$(stat -c%s "$OUT_BOOT")" = 67108864 ] || { echo "BLOCKER: boot not 67108864B"; exit 1; }
sha256sum "$OUT_BOOT"; echo "pack-boot: OK 67108864B header-v1 board=$BOARD"
