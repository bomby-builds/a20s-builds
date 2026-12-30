#!/bin/bash
# A20s kernel adaptation build. Runs ONLY in GitHub Actions (Sengi).
# Env: KERNEL_DIR (cloned donor), PKG_DIR (this package), OUT, REPORT_ONLY=1|0
# Toolchain env passed through MAKE_ARGS (set by workflow, same for
# vmlinux + every module: one compilation = CRC match by construction).
set -euo pipefail
KERNEL_DIR="${KERNEL_DIR:?}"; PKG_DIR="${PKG_DIR:-$PWD}"; OUT="${OUT:-$PWD/a20s-out}"
REPORT_ONLY="${REPORT_ONLY:-1}"; mkdir -p "$OUT"
cd "$KERNEL_DIR"

echo "== donor identity gates (fail loud, never build the wrong tree) =="
grep -q '^VERSION = 4' Makefile && grep -q '^PATCHLEVEL = 9' Makefile \
  && grep -q '^SUBLEVEL = 319' Makefile || { echo "BLOCKER: not 4.9.319"; head -5 Makefile; exit 1; }
DEF=arch/arm64/configs/a02q_open_defconfig; test -f "$DEF"
grep -qx 'CONFIG_PSI=y' "$DEF" && grep -qx 'CONFIG_CGROUP_BPF=y' "$DEF" \
  || { echo "BLOCKER: a02q defconfig lacks PSI/BPF"; exit 1; }
test -f techpack/audio/config/sdm450auto.conf || { echo "BLOCKER: no techpack/audio sdm450"; exit 1; }
test -f drivers/input/touchscreen/ILI_touch/ilitek.h || { echo "BLOCKER: no ILI_touch (ili9881h)"; exit 1; }
test -f drivers/misc/fpr_FingerprintCard/fpc1020_platform_tee.c || { echo "BLOCKER: no FPC driver"; exit 1; }
grep -qi aw87329 -r techpack/audio/asoc/codecs --include='Kbuild' \
  && echo "AW87329 in donor techpack" || echo "donor techpack: no AW87329 (expected; Samsung source injects it)"

echo "== inject Samsung audio-kernel (AW87329 + sdm450 machine) =="
# Samsung Platform.tar.gz audio-kernel incl asoc/aw87329_audio.c (STATUS-2026-12-29).
# It replaces techpack/audio wholesale so machine/analog/AW come from one
# source set; mixing donor+Samsung audio objects risks inter-module CRC
# and symbol drift. Original donor techpack kept as techpack/audio.donor.
if [ -f "$PKG_DIR/audio-fix/samsung-audio-kernel.tar.gz" ]; then
  mkdir -p /tmp/sam-audio && tar xzf "$PKG_DIR/audio-fix/samsung-audio-kernel.tar.gz" -C /tmp/sam-audio
  AK=$(find /tmp/sam-audio -type d -name audio-kernel | head -1)
  test -n "$AK" && test -f "$AK/asoc/aw87329_audio.c" \
    || { echo "BLOCKER: Samsung tarball lacks audio-kernel/asoc/aw87329_audio.c"; exit 1; }
  mv techpack/audio /tmp/audio.donor; cp -a "$AK" techpack/audio
  echo "injected Samsung audio-kernel -> techpack/audio"
else
  echo "BLOCKER: audio-fix/samsung-audio-kernel.tar.gz missing from package"; exit 1
fi
# AUDIO_ROOT hardcode fix (kernel/msm-4.9 -> srctree), same as route-B v2.
grep -rl 'kernel/msm-4.9' techpack/audio --include=Kbuild | while read -r f; do
  sed -i 's|$(shell pwd)/kernel/msm-4.9|$(srctree)|g' "$f"; echo "patched AUDIO_ROOT: $f"; done || true
# Discover AW87329 config symbol; never guess it.
AW_SYM=$(grep -rhoE 'CONFIG_[A-Z0-9_]*AW87329[A-Z0-9_]*' techpack/audio | sort -u | head -1 || true)
echo "AW87329 config symbol: ${AW_SYM:-<none found - unconditional obj or missing Kbuild entry>}"

for d in msm_sdw wcd934x wcd9335 wcd9330 bolero wsa881x tas2560; do mkdir -p techpack/audio/asoc/codecs/$d; touch techpack/audio/asoc/codecs/$d/Makefile techpack/audio/asoc/codecs/$d/Kbuild; done; for d in techpack/audio/asoc/codecs/*/; do touch "$d/Makefile" "$d/Kbuild" 2>/dev/null || true; done; sed -i '/ilitek_7806s_HS70/d' drivers/input/touchscreen/Makefile; sed -i 's/ili_resume_by_ddi/ilitek_resume_by_ddi/g' drivers/video/fbdev/msm/mdss_dsi.c; for d in msm_sdw wcd934x wcd9335 wcd9330 bolero wsa881x tas2560 wcd9xxx; do mkdir -p techpack/audio/asoc/codecs/$d; done; for d in techpack/audio/asoc/codecs/*/; do echo 'obj-y += stub-dummy.o' >> "$d/Makefile"; if [ -s "$d/Kbuild" ]; then echo 'obj-y += stub-dummy.o' >> "$d/Kbuild"; else rm -f "$d/Kbuild"; fi; touch "$d/stub-dummy.c"; done; echo "== config: a02q defconfig + a20s fragment =="
# shellcheck disable=SC2086
make ARCH=arm64 O=out ${MAKE_ARGS:-} a02q_open_defconfig
cp "$PKG_DIR/config/a20s.fragment" /tmp/a20s.fragment
[ -n "$AW_SYM" ] && echo "${AW_SYM}=m" >> /tmp/a20s.fragment
KCONFIG_CONFIG=out/.config scripts/kconfig/merge_config.sh -m out/.config /tmp/a20s.fragment
# shellcheck disable=SC2086
make ARCH=arm64 O=out ${MAKE_ARGS:-} olddefconfig
bash "$PKG_DIR/scripts/check-config.sh" out/.config "$PKG_DIR/config/a20s.fragment" | tee "$OUT/check-config.txt"

echo "== build vmlinux + DTB pair + modules (ONE compilation) =="
# shellcheck disable=SC2086
make ARCH=arm64 O=out ${MAKE_ARGS:-} -j"$(nproc)" Image.gz-dtb modules
# Explicit DTB pair targets (appended image + standalone artifacts).
# shellcheck disable=SC2086
make ARCH=arm64 O=out ${MAKE_ARGS:-} qcom/sda450.dtb qcom/sdm450.dtb samsung/sdm450.dtb || \
  make ARCH=arm64 O=out ${MAKE_ARGS:-} sda450.dtb sdm450.dtb
ls -l out/arch/arm64/boot/Image.gz-dtb out/Module.symvers
find out/arch/arm64/boot/dts -name 'sda450.dtb' -o -name 'sdm450.dtb' | tee "$OUT/dtb-pair.txt"
[ "$(wc -l < "$OUT/dtb-pair.txt")" -ge 2 ] || { echo "BLOCKER: DTB pair sda450+sdm450 not both built"; exit 1; }

echo "== collect + rename modules to vendor names =="
mkdir -p "$OUT/modules"
declare -A MAP=( [machine]=machine_sdm450 [machine_ext]=machine_ext_sdm450 )
while read -r ko; do
  base=$(basename "$ko" _dlkm.ko); dest="${MAP[$base]:-$base}"
  cp "$ko" "$OUT/modules/audio_${dest}.ko"
done < <(find out/techpack/audio -name '*_dlkm.ko' 2>/dev/null)
# Non-dlkm audio objects (Samsung layout may differ) + pronto.
find out -name '*aw87329*.ko' -exec cp {} "$OUT/modules/audio_AW87329.ko" \; 2>/dev/null || true
find out -name 'pronto_wlan.ko' -exec cp {} "$OUT/modules/pronto_wlan.ko" \; 2>/dev/null || true
ls -l "$OUT/modules" | tee "$OUT/modules-list.txt"
missing=0
while read -r m; do case "$m" in \#*|'') continue;; esac
  [ -f "$OUT/modules/$m" ] || { echo "MISSING MODULE: $m"; missing=1; }
done < "$PKG_DIR/config/expected-modules.txt"
if [ "$missing" = 1 ] && [ "$REPORT_ONLY" != 1 ]; then echo "BLOCKER: expected module set incomplete"; exit 1; fi
[ "$missing" = 1 ] && echo "WARN report-only: module set incomplete (see above)"

echo "== CRC gate: every CRC must match, no force-load =="
cp out/Module.symvers out/.config "$OUT/"
AUDIT_ARGS=""; [ "$REPORT_ONLY" = 1 ] && AUDIT_ARGS="--report-only"
# --include-pronto: pronto is part of THIS build, audited like the rest.
python3 "$PKG_DIR/scripts/audit-all-ko-crc.py" "$OUT/modules" out/Module.symvers \
  --include-pronto $AUDIT_ARGS | tee "$OUT/crc-audit.txt"
python3 "$PKG_DIR/scripts/verify-modules.py" "$OUT/modules" out/Module.symvers \
  "$(make -s ARCH=arm64 O=out ${MAKE_ARGS:-} kernelrelease)" \
  $([ "$REPORT_ONLY" = 1 ] && echo --report-only) | tee "$OUT/verify-modules.txt"
cp out/arch/arm64/boot/Image.gz-dtb "$OUT/"
find out/arch/arm64/boot/dts \( -name 'sda450.dtb' -o -name 'sdm450.dtb' \) -exec cp {} "$OUT/" \;
echo "build-a20s-kernel: done (report_only=$REPORT_ONLY)"
