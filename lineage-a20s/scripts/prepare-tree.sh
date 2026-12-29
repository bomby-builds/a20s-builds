#!/bin/bash
# Prepare LineageOS 24.0 tree for A20s full ROM build.
# Env: WORK, REPO_ROOT (org a20s-builds checkout containing
# vendor-build/ + lineage-a20s/), BLOB_VENDOR_IMG_URL (optional),
# KERNEL_REPO_URL, KERNEL_BRANCH
set -euxo pipefail
WORK="${WORK:-$HOME/lineage}"
REPO_ROOT="${REPO_ROOT:-$GITHUB_WORKSPACE}"
KERNEL_REPO_URL="${KERNEL_REPO_URL:-https://github.com/bomby-muse/android_kernel_samsung_a20s}"
KERNEL_BRANCH="${KERNEL_BRANCH:-a20s-infinityx-4.9}"
mkdir -p "$WORK" && cd "$WORK"
df -h .; free -h; nproc

if ! command -v repo >/dev/null; then
  mkdir -p "$HOME/bin"
  curl -s https://storage.googleapis.com/git-repo-downloads/repo > "$HOME/bin/repo"
  chmod a+x "$HOME/bin/repo"
  export PATH="$HOME/bin:$PATH"
fi
git config --global user.email "bomby@muse.ai"
git config --global user.name "bomby-muse"

repo init --depth=1 --no-repo-verify --git-lfs \
  -u https://github.com/LineageOS/android.git \
  -b lineage-24.0 \
  -g default,-mips,-darwin,-notdefault,-cts,-vts
mkdir -p .repo/local_manifests
cp "$REPO_ROOT/lineage-a20s/local-manifests/a20s-lineage.xml" \
   .repo/local_manifests/a20s-lineage.xml
repo sync -c --no-clone-bundle --no-tags --optimized-fetch --prune \
  --force-sync -j16
df -h .; du -sh . || true

# Sanity: LineageOS common config path
test -f vendor/lineage/config/common_full_phone.mk || {
  echo "ERROR: vendor/lineage/config/common_full_phone.mk missing - manifest changed?"
  ls vendor/ || true; exit 1; }
# AUDIT-24 fix: VNDK deprecated since A15; BOARD_VNDK_VERSION=31 in the
# GSI-vendor device tree breaks/empties in a full A17 build. Vendor is
# built with system here, so use current VNDK + current sepolicy vers.
# VINTF target-level stays 5 (HIDL HALs); see AUDIT-24.md.
sed -i 's/^BOARD_VNDK_VERSION := 31/BOARD_VNDK_VERSION := current/' device/samsung/a20s/BoardConfig.mk || true
sed -i 's/^PRODUCT_TARGET_VNDK_VERSION := 31/PRODUCT_TARGET_VNDK_VERSION := current/' device/samsung/a20s/BoardConfig.mk device/samsung/a20s/device.mk || true
sed -i '/^BOARD_SEPOLICY_VERS := 31.0/d' device/samsung/a20s/BoardConfig.mk || true
grep -E 'BOARD_VNDK|PRODUCT_TARGET_VNDK|SEPOLICY_VERS' device/samsung/a20s/BoardConfig.mk device/samsung/a20s/device.mk || true
ls prebuilts/vndk/ || true
[ -d prebuilts/vndk/v31 ] || echo "WARNING: no prebuilts/vndk/v31 (BOARD_VNDK_VERSION=31)"

# Inject device tree: vendor-build base + PixelOS overlay on top
mkdir -p device/samsung
rm -rf device/samsung/a20s
cp -r "$REPO_ROOT/vendor-build/device/samsung/a20s" device/samsung/a20s
cp -r "$REPO_ROOT/lineage-a20s/device/samsung/a20s/." device/samsung/a20s/
# AUDIT-24 VNDK/sepolicy fix applied to the injected copy (see above)
sed -i 's/^BOARD_VNDK_VERSION := 31/BOARD_VNDK_VERSION := current/' device/samsung/a20s/BoardConfig.mk
sed -i 's/^PRODUCT_TARGET_VNDK_VERSION := 31/PRODUCT_TARGET_VNDK_VERSION := current/' device/samsung/a20s/BoardConfig.mk device/samsung/a20s/device.mk
sed -i '/^BOARD_SEPOLICY_VERS := 31.0/d' device/samsung/a20s/BoardConfig.mk
grep -E 'BOARD_VNDK|PRODUCT_TARGET_VNDK|SEPOLICY_VERS' device/samsung/a20s/BoardConfig.mk device/samsung/a20s/device.mk || true

# Kernel tree: bootstrapped branch, else FP3+Samsung+port fallback
mkdir -p kernel/samsung
if git clone --depth 1 -b "$KERNEL_BRANCH" "$KERNEL_REPO_URL" kernel/samsung/a20s; then
  echo "kernel: cloned $KERNEL_REPO_URL@$KERNEL_BRANCH"
else
  echo "WARNING: kernel branch $KERNEL_BRANCH unavailable, fallback port"
  git clone --depth 1 -b lineage-22.2 \
    https://github.com/LineageOS/android_kernel_fairphone_sdm632 kernel/samsung/a20s
  git clone --depth 1 \
    https://github.com/GalaxyA20s/android_kernel_samsung_a20s /tmp/samsung-kernel
  (cd kernel/samsung/a20s && bash "$REPO_ROOT/a20s-kernel/port.sh" /tmp/samsung-kernel)
  # SMEM fix + defconfig generation mirror kernel-tree bootstrap;
  # if a20s_infinityx_defconfig is absent, seed from FP3 defconfig.
  if [ ! -f kernel/samsung/a20s/arch/arm64/configs/a20s_infinityx_defconfig ]; then
    cp kernel/samsung/a20s/arch/arm64/configs/lineageos_FP3_defconfig \
       kernel/samsung/a20s/arch/arm64/configs/a20s_infinityx_defconfig
    cat >> kernel/samsung/a20s/arch/arm64/configs/a20s_infinityx_defconfig <<'EOF'
CONFIG_LOCALVERSION="-a20s-fresh"
CONFIG_PRONTO_WLAN=y
CONFIG_CGROUP_PIDS=y
CONFIG_DEVTMPFS=y
CONFIG_PSI=y
CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE_NAMES="qcom/sda450 qcom/sdm450"
EOF
  fi
fi
# A17 lmkd needs PSI or black screen. Warn, don't fail. Also seed PSI into cloned kernel defconfig if absent (AUDIT-24).
if ! grep -q '^CONFIG_PSI=y' kernel/samsung/a20s/arch/arm64/configs/a20s_infinityx_defconfig 2>/dev/null; then
  echo "CONFIG_PSI=y" >> kernel/samsung/a20s/arch/arm64/configs/a20s_infinityx_defconfig
  echo "seeded CONFIG_PSI=y (AUDIT-24)"
fi

# Optional proprietary blobs from donor vendor.img (same as vendor build)
if [ -n "${BLOB_VENDOR_IMG_URL:-}" ]; then
  curl -L "$BLOB_VENDOR_IMG_URL" -o /tmp/donor-vendor.img
  mkdir -p /tmp/donor-mnt vendor/samsung/a20s/proprietary
  sudo mount -o loop,ro /tmp/donor-vendor.img /tmp/donor-mnt
  while IFS= read -r f; do
    case "$f" in ''|'#'*) continue;; esac
    f="${f%%;*}"; f="${f#vendor/}"
    if [ -f "/tmp/donor-mnt/$f" ]; then
      mkdir -p "vendor/samsung/a20s/proprietary/$(dirname "$f")"
      cp -a "/tmp/donor-mnt/$f" "vendor/samsung/a20s/proprietary/$f"
    else echo "MISSING BLOB: $f"; fi
  done < device/samsung/a20s/proprietary-files.txt
  sudo umount /tmp/donor-mnt
  {
    echo "# Generated by prepare-tree.sh - do not commit blobs"
    echo "PRODUCT_COPY_FILES += \\"
    find vendor/samsung/a20s/proprietary -type f | sort | while read -r p; do
      rel="${p#vendor/samsung/a20s/proprietary/}"
      echo "    $p:\$(TARGET_COPY_OUT_VENDOR)/$rel \\"
    done
    echo ""
  } > vendor/samsung/a20s/a20s-vendor.mk
else
  echo "WARNING: no BLOB_VENDOR_IMG_URL - HALs-only, no RIL/camera/GPU blobs"
  mkdir -p vendor/samsung/a20s
  echo "# no blobs" > vendor/samsung/a20s/a20s-vendor.mk
fi
echo "prepare-tree done"
