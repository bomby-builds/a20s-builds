#!/bin/bash
# Build LineageOS for A20s. Env: WORK, OUT_DIR, BUILD_TYPE
set -euxo pipefail
WORK="${WORK:-$HOME/lineage}"
OUT_DIR="${OUT_DIR:-$GITHUB_WORKSPACE/out-lineage}"
BUILD_TYPE="${BUILD_TYPE:-userdebug}"
cd "$WORK"
df -h .; free -h
export USE_CCACHE=1
export CCACHE_DIR="${CCACHE_DIR:-$HOME/.ccache}"
export CCACHE_MAXSIZE="${CCACHE_MAXSIZE:-20G}"
export ALLOW_MISSING_DEPENDENCIES="${ALLOW_MISSING_DEPENDENCIES:-true}"
# 64GB runner: keep soong analysis in RAM (LineageOS CI guidance)
export GOMEMLIMIT="${GOMEMLIMIT:-24GiB}"
sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0 || true

# shellcheck disable=SC1091
source build/envsetup.sh
# 24.0 lunch: cp2a release config; fall back to space form / plain
lunch "lineage_a20s-cp2a-$BUILD_TYPE" || lunch lineage_a20s cp2a "$BUILD_TYPE" || lunch "lineage_a20s-$BUILD_TYPE"
# Alex: kernel+vendor only (pair with GSI), not full ROM.
# bootimage+vendorimage together so .ko vermagic/CRC match kernel.
BUILD_TARGET="${BUILD_TARGET:-boot_vendor}"
if [ "$BUILD_TARGET" = "boot_vendor" ]; then
  mka bootimage vendorimage  # dtboimage dropped: stock dtbo reused untouched
else
  m bacon -j"$(nproc)" || m otapackage -j"$(nproc)"
fi

mkdir -p "$OUT_DIR"
OUT="out/target/product/a20s"
ls -lh "$OUT" | head -50
cp "$OUT"/lineage-*.zip "$OUT_DIR/" 2>/dev/null || \
  cp "$OUT"/*-ota-*.zip "$OUT_DIR/" 2>/dev/null || \
  echo "WARNING: no OTA zip found"
for img in boot.img vendor.img system.img product.img; do
  [ -f "$OUT/$img" ] && cp "$OUT/$img" "$OUT_DIR/" || true
done
# Partition fit gates (Alex repartition: system 6519, vendor 540, product 56 MiB)
python3 - "$OUT" <<'PY'
import os,sys
limits={"system.img":6836580352,"vendor.img":566231040,"product.img":58720256,"boot.img":67108864}
for name,limit in limits.items():
    p=os.path.join(sys.argv[1],name)
    if os.path.exists(p):
        s=os.path.getsize(p)
        print(f"{name}: {s} / {limit} {'OK' if s<=limit else 'OVERFLOW'}")
PY
(cd "$OUT_DIR" && sha256sum ./* > SHA256SUMS.txt) || true
ls -lh "$OUT_DIR"; df -h .
echo "build-lineage done (UNTESTED, boot.img needs Samsung trailer signing)"
