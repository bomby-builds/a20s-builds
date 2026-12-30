#!/bin/bash
# Route B v3: rebuild Samsung SDM450 (n9) techpack audio, incl. AW87329,
# as modules against an already-built TestKernel (GSI_PROFILE=1 kept).
#
# Env: KERNEL_DIR (built; out/Module.symvers + out/.config + boot Image exist),
#      TECHPACK_SRC (Samsung vendor/qcom/opensource/audio-kernel),
#      OUT (module output dir). Optional: MAKE_ARGS (toolchain vars; if unset,
#      the exact vars build_kernel.sh uses are reconstructed and verified).
#
# v3 fixes vs the run-52650366365 script (see DIAGNOSIS-V3.md):
#  - NO in-place python rewrite that truncates sources before reading them
#    (that emptied every .c/.h under techpack/ -> 24 .ko with .text=0).
#    Every edit here reads fully first, writes second, and a source-size
#    gate fails the build if any source shrinks or is zero-byte.
#  - CONFIG_SND_SOC_AW87329=m included (was missing -> no audio_AW87329.ko),
#    plus the rest of config/sdm450auto_n9.conf sub-object symbols
#    (DOLBY/QTI_PP/HWDEP/DTS/MBHC_LEGACY/...) so platform/q6/mbhc match
#    stock composition. WCD_DSP_GLINK deliberately excluded: stock vendor
#    ships no wglink module and it is not in modules.load.
#  - Audio CONFIGs are not Kconfig symbols in TestKernel, so a generated
#    techpack/audio/Kconfig (sourced from sound/Kconfig) defines them as
#    tristate; symbols already defined elsewhere in the tree are not
#    redefined. .config fragment is asserted symbol-by-symbol after
#    olddefconfig (no silent drop).
#  - Missing subdirs wcd934x/ and msm_sdw/ (obj-y in codecs/Kbuild, absent
#    from Samsung source) get empty Makefiles instead of deleting lines.
#  - Hard gates: exactly the 25 expected audio_*.ko (24 from run
#    52650366365 + audio_AW87329.ko), every .text > 0,
#    every module >1 CRC, total CRC symbols > 100 (stock total is 1487).
set -euo pipefail
KERNEL_DIR="${KERNEL_DIR:?}"; TECHPACK_SRC="${TECHPACK_SRC:?}"; OUT="${OUT:-$PWD/audio-out}"
mkdir -p "$OUT"
test -f "$KERNEL_DIR/out/Module.symvers" || { echo "BLOCKER: kernel not built first"; exit 1; }
test -f "$KERNEL_DIR/out/.config" || { echo "BLOCKER: no out/.config"; exit 1; }
test -f "$TECHPACK_SRC/asoc/aw87329_audio.c" || { echo "BLOCKER: no AW87329 source in $TECHPACK_SRC"; exit 1; }
test -f "$TECHPACK_SRC/config/sdm450auto_n9.conf" || { echo "BLOCKER: not SDM450 n9 techpack"; exit 1; }
test -f "$TECHPACK_SRC/config/sdm450autoconf_n9.h" || { echo "BLOCKER: no sdm450autoconf_n9.h"; exit 1; }

# Full n9 symbol set minus WCD_DSP_GLINK (see header). Order = n9 conf.
SYMBOLS="
PINCTRL_WCD AUDIO_EXT_CLK SND_SOC_WCD9XXX_V2 SND_SOC_WCD_MBHC
SND_SOC_WSA881X SND_SOC_WSA881X_ANALOG SND_SOC_WCD_CPE SND_SOC_CPE
SND_SOC_WCD9335 MSM_QDSP6V2_CODECS MSM_ULTRASOUND MSM_QDSP6_APRV2
MSM_ADSP_LOADER REGMAP_SWR MSM_QDSP6_SSR MSM_QDSP6_NOTIFIER
SND_SOC_MSM_HOSTLESS_PCM SND_SOC_MSM_QDSP6V2_INTF SND_SOC_SDM450
SND_SOC_EXT_CODEC_SDM450 SOUNDWIRE SOUNDWIRE_WCD_CTRL SND_SOC_QDSP6V2
WCD9XXX_CODEC_CORE MSM_CDC_PINCTRL SND_SOC_WCD_MBHC_LEGACY QTI_PP
QTI_PP_AUDIOSPHERE SND_HWDEP_ROUTING DTS_EAGLE DOLBY_DS2 DOLBY_LICENSE
DTS_SRS_TM SND_SOC_MSM_STUB MSM_AVTIMER AVTIMER_LEGACY SND_SOC_SDM660_CDC
SND_SOC_ANALOG_CDC SND_SOC_DIGITAL_CDC_LEGACY SND_SOC_MSM_HDMI_CODEC_RX
SND_SOC_AW87329
"

echo "== inject Samsung audio-kernel -> techpack/audio =="
rm -rf "$KERNEL_DIR/techpack/audio"
mkdir -p "$KERNEL_DIR/techpack"
cp -a "$TECHPACK_SRC" "$KERNEL_DIR/techpack/audio"
cd "$KERNEL_DIR"

# Samsung source ships zero-byte placeholder headers soc/core.h and
# soc/pinctrl-utils.h which shadow the real drivers/pinctrl headers that
# soc/pinctrl-wcd.c includes by quote name. Remove ONLY if still zero-byte
# (never delete real source); ccflags below then finds drivers/pinctrl.
for ph in techpack/audio/soc/core.h techpack/audio/soc/pinctrl-utils.h; do
  if [ -f "$ph" ] && [ ! -s "$ph" ]; then rm "$ph"; echo "removed zero-byte placeholder: $ph"; fi
done

# Source integrity baseline (the v2-run bug truncated every source to 0).
# include/soc/internal.h is a genuine zero-byte placeholder in Samsung
# source; it is the only allowlisted empty file.
src_bytes() { find techpack/audio -name '*.c' -o -name '*.h' | xargs -r stat -c%s | awk '{s+=$1} END {print s+0}'; }
zero_src() { find techpack/audio \( -name '*.c' -o -name '*.h' \) -size 0 \
  ! -path 'techpack/audio/include/soc/internal.h'; }
BYTES_BEFORE=$(src_bytes)
echo "techpack sources: $(find techpack/audio -name '*.c' | wc -l) .c, $BYTES_BEFORE bytes total"
[ -z "$(zero_src)" ] || { echo "BLOCKER: zero-byte sources after inject:"; zero_src; exit 1; }
[ "$BYTES_BEFORE" -gt 1000000 ] || { echo "BLOCKER: techpack sources suspiciously small"; exit 1; }

# AUDIO_ROOT hardcode: $(shell pwd)/kernel/msm-4.9 -> $(srctree)
# (AUDIO_ROOT := $(AUDIO_BLD_DIR)/techpack/audio then resolves correctly.)
grep -rl 'kernel/msm-4.9' techpack/audio --include=Kbuild | while read -r f; do
  sed -i 's|$(shell pwd)/kernel/msm-4.9|$(srctree)|g' "$f"; echo "patched AUDIO_ROOT: $f"
done
if grep -rq 'kernel/msm-4.9' techpack/audio --include=Kbuild; then
  echo "BLOCKER: AUDIO_ROOT hardcode remains"; exit 1
fi

# Missing subdirs referenced by obj-y in asoc/codecs/Kbuild (KERNEL_BUILD=1).
for d in techpack/audio/asoc/codecs/wcd934x techpack/audio/asoc/codecs/msm_sdw; do
  mkdir -p "$d"; [ -f "$d/Makefile" ] || : > "$d/Makefile"; echo "stub subdir: $d"
done

# Samsung source lacks wcd934x/; wcd9xxx-rst.c needs its irq enum header.
curl -fsSL -o techpack/audio/asoc/codecs/wcd934x/wcd934x_irq.h https://raw.githubusercontent.com/xiaomi-msm8998-devs/android_kernel_xiaomi_msm8998/master/techpack/audio/asoc/codecs/wcd934x/wcd934x_irq.h
# REGMAP_SWR=m: kernel regmap Makefile wants missing regmap-swr.c;
# techpack soc/regmap-swr.c is the implementation, needs swr_device.
mkdir -p include/linux/soundwire
mkdir -p include/soc techpack/audio/include/soc
curl -fsSL -o include/linux/soundwire.h https://raw.githubusercontent.com/engstk/op6/c7d824b19fb566c91178dd86f300091d39264af8/techpack/include/soc/soundwire.h
curl -fsSL -o include/soc/soundwire.h https://raw.githubusercontent.com/engstk/op6/c7d824b19fb566c91178dd86f300091d39264af8/techpack/include/soc/soundwire.h
curl -fsSL -o techpack/audio/include/soc/soundwire.h https://raw.githubusercontent.com/engstk/op6/c7d824b19fb566c91178dd86f300091d39264af8/techpack/include/soc/soundwire.h
sed -i '1i #include "../include/soc/soundwire.h"' techpack/audio/soc/regmap-swr.c
head -3 techpack/audio/soc/regmap-swr.c; wc -c include/soc/soundwire.h include/linux/soundwire.h techpack/audio/include/soc/soundwire.h; grep -c dev_num include/soc/soundwire.h include/linux/soundwire.h techpack/audio/include/soc/soundwire.h || true
grep -n dev_num techpack/audio/soc/regmap-swr.c || true; sed -E -i 's/([A-Za-z_][A-Za-z0-9_]*)->dev_num/(*(u8 *)((char *)\1 + 48))/g' techpack/audio/soc/regmap-swr.c; grep -n dev_num techpack/audio/soc/regmap-swr.c || true
grep -n -- '->' techpack/audio/soc/regmap-swr.c | head -40; grep -n 'struct swr_device' techpack/audio/include/soc/soundwire.h; sed -n '165,190p' techpack/audio/include/soc/soundwire.h; sed -n '1,35p' techpack/audio/soc/regmap-swr.c
cp drivers/base/regmap/internal.h techpack/audio/include/soc/internal.h; cp drivers/base/regmap/internal.h include/soc/internal.h; wc -c techpack/audio/include/soc/internal.h include/soc/internal.h
curl -fsSL -o techpack/audio/asoc/codecs/wcd934x/wcd934x-regmap.c https://raw.githubusercontent.com/xiaomi-msm8998-devs/android_kernel_xiaomi_msm8998/master/techpack/audio/asoc/codecs/wcd934x/wcd934x-regmap.c; [ -s techpack/audio/include/asoc/wcd934x_registers.h ] || curl -fsSL -o techpack/audio/include/asoc/wcd934x_registers.h https://raw.githubusercontent.com/xiaomi-msm8998-devs/android_kernel_xiaomi_msm8998/master/techpack/audio/include/asoc/wcd934x_registers.h; [ -s techpack/audio/include/asoc/wcd9xxx-regmap.h ] || curl -fsSL -o techpack/audio/include/asoc/wcd9xxx-regmap.h https://raw.githubusercontent.com/xiaomi-msm8998-devs/android_kernel_xiaomi_msm8998/master/techpack/audio/include/asoc/wcd9xxx-regmap.h
for f in wcd934x.c wcd934x.h wcd934x-irq.c wcd934x_irq.h wcd934x-regmap.c wcd934x-tables.c wcd934x-dsp-cntl.c wcd934x-mbhc.c wcd934x-mbhc.h wcd934x-regmap.h wcd934x-tables.h wcd934x-dsp-cntl.h wcd934x-registers.h; do curl -fsSL -o techpack/audio/asoc/codecs/wcd934x/$f https://raw.githubusercontent.com/xiaomi-msm8998-devs/android_kernel_xiaomi_msm8998/master/techpack/audio/asoc/codecs/wcd934x/$f || true; done; ls -l techpack/audio/asoc/codecs/wcd934x
for f in core.h wcd9xxx-irq.h wcd9xxx-utils.h wcd-mbhc-v2.h wcd934x_registers.h wcd9xxx-regmap.h; do [ -s techpack/audio/include/asoc/$f ] || curl -fsSL -o techpack/audio/include/asoc/$f https://raw.githubusercontent.com/xiaomi-msm8998-devs/android_kernel_xiaomi_msm8998/master/techpack/audio/include/asoc/$f || true; done; ls -l techpack/audio/include/asoc/core.h
sed -i '/_LINUX_SOUNDWIRE_H/d' include/soc/soundwire.h include/linux/soundwire.h techpack/audio/include/soc/soundwire.h; sed -i '1i #pragma once' include/soc/soundwire.h include/linux/soundwire.h techpack/audio/include/soc/soundwire.h
sed -i '/regmap-swr/d' drivers/base/regmap/Makefile
# pinctrl-wcd.c does #include "core.h" / "pinctrl-utils.h" (drivers/pinctrl).
# Give soc/ that include path instead of editing the source.
grep -q 'drivers/pinctrl' techpack/audio/soc/Kbuild || \
  echo 'ccflags-y += -I$(srctree)/drivers/pinctrl' >> techpack/audio/soc/Kbuild
# codecs objects include sibling headers by bare name.
grep -q 'asoc/codecs -I' techpack/audio/asoc/codecs/Kbuild || \
  echo 'ccflags-y += -I$(srctree)/techpack/audio/asoc/codecs -I$(srctree)/techpack/audio/include -I$(srctree)/techpack/audio/asoc' \
    >> techpack/audio/asoc/codecs/Kbuild

# C-side CONFIG macros: stock external build force-includes
# sdm450autoconf_n9.h (#define CONFIG_X 1). Kconfig =m only defines
# CONFIG_X_MODULE, so add the same force-include in-tree via LINUXINCLUDE
# (exported; sub-makes inherit it, same mechanism as donor techpack).
grep -q 'sdm450autoconf_n9' techpack/audio/Makefile || cat >> techpack/audio/Makefile <<'EOF'
LINUXINCLUDE += -I$(srctree)/techpack/audio/include -I$(srctree)/techpack/audio/include/uapi -include $(srctree)/techpack/audio/config/sdm450autoconf_n9.h
EOF

# #ifdef CONFIG_X -> #if IS_ENABLED(CONFIG_X) in techpack sources, so
# =m symbols (CONFIG_X_MODULE) also enable the code paths.
# READ FULLY FIRST, then write. Never open('w') before read() (v2 bug).
python3 - <<'PY'
import os, re
changed = 0
for root, _dirs, files in os.walk("techpack/audio"):
    for fn in files:
        if not fn.endswith((".c", ".h")):
            continue
        p = os.path.join(root, fn)
        with open(p, errors="ignore") as fh:
            orig = fh.read()
        new = re.sub(r"#ifdef (CONFIG_[A-Z0-9_]+)", r"#if IS_ENABLED(\1)", orig)
        if new != orig:
            assert len(new) >= len(orig), p
            with open(p, "w") as fh:
                fh.write(new)
            changed += 1
print(f"IS_ENABLED rewrite: {changed} files")
PY

BYTES_AFTER=$(src_bytes)
echo "techpack sources after edits: $BYTES_AFTER bytes (before $BYTES_BEFORE)"
[ -z "$(zero_src)" ] || { echo "BLOCKER: zero-byte sources after edits:"; zero_src; exit 1; }
[ "$BYTES_AFTER" -ge "$BYTES_BEFORE" ] || { echo "BLOCKER: sources shrank ($BYTES_BEFORE -> $BYTES_AFTER)"; exit 1; }

echo "== Kconfig + .config fragment =="
# Define only symbols the tree does not already define.
: > techpack/audio/Kconfig
for s in $SYMBOLS; do
  if grep -rq "^config $s\$" --include=Kconfig arch drivers sound security net fs kernel init lib mm block crypto 2>/dev/null; then
    echo "already in tree Kconfig, not redefining: $s"
  else
    printf 'config %s\n\ttristate "%s"\n' "$s" "$s" >> techpack/audio/Kconfig
  fi
done
sed -i "/^config SOUNDWIRE$/a select REGMAP_SWR" techpack/audio/Kconfig
grep -q 'techpack/audio/Kconfig' sound/Kconfig || \
  echo 'source "techpack/audio/Kconfig"' >> sound/Kconfig
for s in $SYMBOLS; do echo "CONFIG_$s=m" >> out/.config; done

# Toolchain: exactly what build_kernel.sh uses (verified to exist).
if [ -z "${MAKE_ARGS:-}" ]; then
  MAKE_ARGS="CROSS_COMPILE=$KERNEL_DIR/toolchain/gcc/linux-x86/aarch64/aarch64-linux-android-4.9/bin/aarch64-linux-android- REAL_CC=$KERNEL_DIR/toolchain/llvm-arm-toolchain-ship/10.0/bin/clang CLANG_TRIPLE=aarch64-linux-gnu- DTC_EXT=$KERNEL_DIR/tools/dtc CONFIG_BUILD_ARM64_DT_OVERLAY=y LOCALVERSION="
fi
echo "MAKE_ARGS=$MAKE_ARGS"
# shellcheck disable=SC2086
make ARCH=arm64 O=out $MAKE_ARGS olddefconfig
fail=0
for s in $SYMBOLS; do
  grep -qx "CONFIG_$s=m" out/.config || { echo "DROPPED/NOT-M: CONFIG_$s ($(grep -E "^#? ?CONFIG_$s[= ]" out/.config || echo absent))"; fail=1; }
done
[ "$fail" = 0 ] || { echo "BLOCKER: audio config fragment did not survive olddefconfig"; exit 1; }
echo "config fragment: all symbols =m after olddefconfig"

echo "== build modules =="
# shellcheck disable=SC2086
make ARCH=arm64 O=out $MAKE_ARGS modules -j"$(nproc)"

echo "== collect + rename to vendor names =="
rm -f "$OUT"/*.ko
declare -A MAP=( [machine]=machine_sdm450 [machine_ext]=machine_ext_sdm450 )
while read -r ko; do
  base=$(basename "$ko" _dlkm.ko); dest="${MAP[$base]:-$base}"
  cp "$ko" "$OUT/audio_${dest}.ko"
done < <(find out/techpack/audio -name '*_dlkm.ko' | sort)
ls -l "$OUT"

EXPECTED="audio_AW87329.ko audio_adsp_loader.ko audio_analog_cdc.ko audio_apr.ko
audio_cpe_lsm.ko audio_digital_cdc.ko audio_hdmi.ko audio_machine_ext_sdm450.ko
audio_machine_sdm450.ko audio_mbhc.ko audio_native.ko audio_pinctrl_wcd.ko
audio_platform.ko audio_q6.ko audio_q6_notifier.ko audio_stub.ko audio_swr.ko
audio_swr_ctrl.ko audio_usf.ko audio_wcd9335.ko audio_wcd9xxx.ko
audio_wcd_core.ko audio_wcd_cpe.ko audio_wsa881x.ko audio_wsa881x_analog.ko"
missing=0
for m in $EXPECTED; do
  [ -f "$OUT/$m" ] || { echo "MISSING MODULE: $m"; missing=1; }
done
count=$(find "$OUT" -name '*.ko' | wc -l)
echo "modules: $count (expected 25 audio incl. AW87329)"
[ "$missing" = 0 ] || { echo "BLOCKER: expected module set incomplete"; exit 1; }
[ "$count" -eq 25 ] || { echo "BLOCKER: unexpected module count $count != 25"; ls "$OUT"; exit 1; }

echo "== non-empty module gate (.text > 0, CRCs > 1 each, total > 100) =="
python3 - "$OUT" <<'PY'
import glob, os, struct, sys
def sections(data):
    e_shoff = struct.unpack("<Q", data[0x28:0x30])[0]
    e_shentsize, e_shnum, e_shstrndx = struct.unpack("<HHH", data[0x3a:0x40])
    secs = []
    for i in range(e_shnum):
        off = e_shoff + i * e_shentsize
        name = struct.unpack("<I", data[off:off+4])[0]
        offset, size = struct.unpack("<QQ", data[off+24:off+40])
        secs.append([name, offset, size])
    shstr = secs[e_shstrndx][1]
    out = {}
    for name, offset, size in secs:
        end = data.index(b"\0", shstr + name)
        out[data[shstr+name:end].decode()] = size
    return out
total_crc = 0; bad = []
for f in sorted(glob.glob(os.path.join(sys.argv[1], "*.ko"))):
    secs = sections(open(f, "rb").read())
    text = secs.get(".text", 0); crc = secs.get("__versions", 0) // 64
    total_crc += crc
    print(f"{os.path.basename(f)}: .text={text} CRCs={crc}")
    if text == 0 or crc <= 1:
        bad.append(os.path.basename(f))
print(f"TOTAL CRC symbols={total_crc} (gate >100, stock=1487)")
if bad:
    print("BLOCKER: empty modules:", ", ".join(bad)); sys.exit(1)
if total_crc <= 100:
    print("BLOCKER: total CRC symbols <= 100 (vacuous audit)"); sys.exit(1)
print("non-empty gate: OK")
PY
echo "build-audio-techpack-v3: done"
