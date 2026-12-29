#!/bin/bash
# Build A20s vendor.img from Infinity-X 17 tree. Env: WORK, OUT_DIR
set -euxo pipefail
WORK="${WORK:-$HOME/infinityx}"
OUT_DIR="${OUT_DIR:-$GITHUB_WORKSPACE/out-vendor}"
cd "$WORK"
df -h .; free -h

export USE_CCACHE=1
export CCACHE_DIR="${CCACHE_DIR:-$HOME/.ccache}"
export CCACHE_MAXSIZE="${CCACHE_MAXSIZE:-8G}"
# First runs: tolerate missing deps, then tighten once tree is proven.
export ALLOW_MISSING_DEPENDENCIES="${ALLOW_MISSING_DEPENDENCIES:-true}"

# shellcheck disable=SC1091
source build/envsetup.sh
lunch infinity_a20s-userdebug

# Vendor only. -j4 matches public runner vCPUs; soong analysis is the
# RAM risk, swap is set up by the workflow.
m vendorimage -j4

VENDOR_IMG="out/target/product/a20s/vendor.img"
ls -lh "$VENDOR_IMG"
# Partition is 540 MiB (Alex repartition); image must fit.
SIZE=$(stat -c%s "$VENDOR_IMG")
echo "vendor.img size: $SIZE"
if [ "$SIZE" -gt 566231040 ]; then
  echo "ERROR: vendor.img exceeds 540 MiB vendor partition"
  exit 1
fi

mkdir -p "$OUT_DIR"
cp "$VENDOR_IMG" "$OUT_DIR/vendor.img"
# Evidence HALs were compiled in this run, not copied blobs:
find out/target/product/a20s/vendor/bin/hw -type f -printf '%T@ %p\n' \
  | sort -n > "$OUT_DIR/hal-binaries.txt" || true
ls out/target/product/a20s/vendor/lib/hw/ \
   out/target/product/a20s/vendor/lib64/hw/ >> "$OUT_DIR/hal-binaries.txt" || true
sha256sum "$OUT_DIR/vendor.img" | tee "$OUT_DIR/vendor.img.sha256"
df -h .
echo "build-vendor done"
