#!/bin/bash
# Route B v2: rebuild SDM450 techpack audio vs TestKernel (GSI_PROFILE=1 kept).
# Env: KERNEL_DIR (built, out/ exists), TECHPACK_SRC (techpack/audio), OUT.
# Optional: MAKE_ARGS (toolchain vars exactly as kernel build used).
set -euo pipefail
KERNEL_DIR="${KERNEL_DIR:?}"; TECHPACK_SRC="${TECHPACK_SRC:?}"; OUT="${OUT:-$PWD/audio-out}"
mkdir -p "$OUT"
test -f "$KERNEL_DIR/out/Module.symvers" || { echo "kernel not built first (GSI_PROFILE=1)"; exit 1; }
test -f "$TECHPACK_SRC/config/sdm450auto.conf" || { echo "not SDM450 techpack: $TECHPACK_SRC"; ls "$TECHPACK_SRC"; exit 1; }
grep -rqi aw87329 "$TECHPACK_SRC" && echo "AW87329 source present" \
  || echo "WARN: no AW87329 source (expected for mirror; Samsung zip preferred)"

rm -rf "$KERNEL_DIR/techpack/audio"
mkdir -p "$KERNEL_DIR/techpack"
cp -a "$TECHPACK_SRC" "$KERNEL_DIR/techpack/audio"
# In-tree Kbuild hardcodes AUDIO_ROOT=$(pwd)/kernel/msm-4.9/techpack/audio; fix.
grep -rl 'kernel/msm-4.9' "$KERNEL_DIR/techpack/audio" --include=Kbuild | while read -r f; do
  sed -i 's|$(shell pwd)/kernel/msm-4.9|$(srctree)|g' "$f"; echo "patched AUDIO_ROOT: $f"
done

# Config fragment: sdm450auto.conf is all =y (built-in); modules need =m.
# Only the 23 mirror-covered modules; no aw8864/fs16xx/tfa98xx/dolby extras.
cat >> "$KERNEL_DIR/out/.config" <<'EOF'
CONFIG_SND_SOC_SDM450=m
CONFIG_SND_SOC_EXT_CODEC_SDM450=m
CONFIG_SND_SOC_QDSP6V2=m
CONFIG_SND_SOC_MSM_QDSP6V2_INTF=m
CONFIG_MSM_QDSP6V2_CODECS=m
CONFIG_MSM_QDSP6_APRV2=m
CONFIG_MSM_QDSP6_NOTIFIER=m
CONFIG_MSM_ADSP_LOADER=m
CONFIG_MSM_ULTRASOUND=m
CONFIG_SND_SOC_CPE=m
CONFIG_SND_SOC_WCD_CPE=m
CONFIG_SND_SOC_ANALOG_CDC=m
CONFIG_SND_SOC_DIGITAL_CDC_LEGACY=m
CONFIG_SND_SOC_WCD9335=m
CONFIG_SND_SOC_WCD9XXX_V2=m
CONFIG_WCD9XXX_CODEC_CORE=m
CONFIG_SND_SOC_WCD_MBHC=m
CONFIG_SND_SOC_WSA881X=m
CONFIG_SND_SOC_WSA881X_ANALOG=m
CONFIG_SND_SOC_MSM_HDMI_CODEC_RX=m
CONFIG_SND_SOC_MSM_STUB=m
CONFIG_PINCTRL_WCD=m
CONFIG_SOUNDWIRE=m
CONFIG_SOUNDWIRE_WCD_CTRL=m
EOF
cd "$KERNEL_DIR"; MAKE_ARGS="CROSS_COMPILE=$KERNEL_DIR/toolchain/gcc/linux-x86/aarch64/aarch64-linux-android-4.9/bin/aarch64-linux-android- REAL_CC=$KERNEL_DIR/toolchain/llvm-arm-toolchain-ship/10.0/bin/clang CLANG_TRIPLE=aarch64-linux-gnu- DTC_EXT=$KERNEL_DIR/tools/dtc CONFIG_BUILD_ARM64_DT_OVERLAY=y LOCALVERSION="; echo "MAKE_ARGS=$MAKE_ARGS"
# shellcheck disable=SC2086
find techpack -maxdepth 3 -name 'Kconfig*' | sort || true; grep -RhoE 'CONFIG_[A-Z0-9_]+' techpack --include='Kbuild' | sort -u || true; grep -R -n -A3 -E '^config (SND_SOC_SDM450|SND_SOC_QDSP6V2|SND_SOC_WCD9335|SOUNDWIRE)$' techpack --include='Kconfig*' | head -n 200 || true; grep -R -l -E 'depends on.*(ARCH_QCOM|ARCH_MSM)' techpack --include='Kconfig*' | xargs -r sed -i -E '/depends on.*(ARCH_QCOM|ARCH_MSM)/d' || true; grep -q 'techpack/audio/Kconfig' sound/Kconfig || echo 'source "techpack/audio/Kconfig"' >> sound/Kconfig; grep -q 'techpack/audio' Makefile || echo 'obj-$(CONFIG_SND_SOC_SDM450) += techpack/audio/' >> Makefile; [ -f techpack/audio/Kconfig ] || printf 'config %s
	tristate "%s"
' SND_SOC_SDM450 SND_SOC_SDM450 SND_SOC_EXT_CODEC_SDM450 SND_SOC_EXT_CODEC_SDM450 SND_SOC_QDSP6V2 SND_SOC_QDSP6V2 SND_SOC_MSM_QDSP6V2_INTF SND_SOC_MSM_QDSP6V2_INTF MSM_QDSP6V2_CODECS MSM_QDSP6V2_CODECS MSM_QDSP6_APRV2 MSM_QDSP6_APRV2 MSM_QDSP6_NOTIFIER MSM_QDSP6_NOTIFIER MSM_ADSP_LOADER MSM_ADSP_LOADER MSM_ULTRASOUND MSM_ULTRASOUND SND_SOC_CPE SND_SOC_CPE SND_SOC_WCD_CPE SND_SOC_WCD_CPE SND_SOC_ANALOG_CDC SND_SOC_ANALOG_CDC SND_SOC_DIGITAL_CDC_LEGACY SND_SOC_DIGITAL_CDC_LEGACY SND_SOC_WCD9335 SND_SOC_WCD9335 SND_SOC_WCD9XXX_V2 SND_SOC_WCD9XXX_V2 WCD9XXX_CODEC_CORE WCD9XXX_CODEC_CORE SND_SOC_WCD_MBHC SND_SOC_WCD_MBHC SND_SOC_WSA881X SND_SOC_WSA881X SND_SOC_WSA881X_ANALOG SND_SOC_WSA881X_ANALOG SND_SOC_MSM_HDMI_CODEC_RX SND_SOC_MSM_HDMI_CODEC_RX SND_SOC_MSM_STUB SND_SOC_MSM_STUB PINCTRL_WCD PINCTRL_WCD SOUNDWIRE SOUNDWIRE SOUNDWIRE_WCD_CTRL SOUNDWIRE_WCD_CTRL > techpack/audio/Kconfig; cat techpack/audio/Kconfig; python3 -c "import os,shutil; [shutil.copy(os.path.join(r,'Kbuild'),os.path.join(r,'Makefile')) for r,d,f in os.walk('techpack') if 'Kbuild' in f and 'Makefile' not in f]"; python3 -c "import os; [open(os.path.join(r,'Makefile'),'a').close() for r,d,f in os.walk('techpack') if 'Makefile' not in f]"; mkdir -p techpack/audio/asoc/codecs/msm_sdw; touch techpack/audio/asoc/codecs/msm_sdw/Makefile; python3 -c "import os,re; [os.makedirs(os.path.join(r,m.group(1)),exist_ok=True) or open(os.path.join(r,m.group(1),'Makefile'),'a').close() for r,d,fs in os.walk('techpack') for fn in fs if fn in ('Kbuild','Makefile') for m in re.finditer(r'obj-[^=]*\+=\s*([A-Za-z0-9_.-]+)/',open(os.path.join(r,fn),errors='ignore').read())]"; python3 -c "import os,re; [open(p,'w').write(re.sub(r'#ifdef (CONFIG_[A-Z0-9_]+)',r'#if IS_ENABLED(\1)',open(p,errors='ignore').read())) for r,d,fs in os.walk('techpack') for fn in fs if fn.endswith(('.h','.c')) for p in [os.path.join(r,fn)]]"; ls drivers/pinctrl/core.h drivers/pinctrl/pinctrl-utils.h || true; grep -q 'drivers/pinctrl/core.h' techpack/audio/soc/pinctrl-wcd.c || { printf '%s
' '#include "../../../drivers/pinctrl/core.h"' '#include "../../../drivers/pinctrl/pinctrl-utils.h"' | cat - techpack/audio/soc/pinctrl-wcd.c > /tmp/pw.c && mv /tmp/pw.c techpack/audio/soc/pinctrl-wcd.c; }; grep -q 'asoc/codecs -I' techpack/audio/asoc/codecs/Makefile || echo 'ccflags-y += -I$(srctree)/techpack/audio/asoc/codecs -I$(srctree)/techpack/audio/include -I$(srctree)/techpack/audio/asoc' >> techpack/audio/asoc/codecs/Makefile; ls -la techpack/audio/asoc/codecs/wcd934x/ || true; grep -n wcd934x techpack/audio/asoc/codecs/Kbuild techpack/audio/asoc/codecs/Makefile || true; sed -i '1i #include <linux/of.h>' techpack/audio/soc/pinctrl-wcd.c; head -n 5 techpack/audio/soc/pinctrl-wcd.c; find techpack -name 'wcd934x*' | sort; grep -R -n 'wcd934x_' techpack/audio/asoc/codecs --include='*.c' --include='*.h' | head -n 50 || true; sed -i '/wcd934x\//d' techpack/audio/asoc/codecs/Kbuild techpack/audio/asoc/codecs/Makefile; find techpack -name Makefile | sort; make ARCH=arm64 O=out ${MAKE_ARGS:-} olddefconfig
grep -E '^CONFIG_(SND_SOC_SDM450|SND_SOC_QDSP6V2)=' out/.config || \
  { echo "BLOCKER: audio configs dropped by olddefconfig (missing Kconfig symbols/deps)"; exit 1; }
# shellcheck disable=SC2086
find techpack -maxdepth 3 -name 'Kconfig*' | sort || true; grep -RhoE 'CONFIG_[A-Z0-9_]+' techpack --include='Kbuild' | sort -u || true; grep -R -n -A3 -E '^config (SND_SOC_SDM450|SND_SOC_QDSP6V2|SND_SOC_WCD9335|SOUNDWIRE)$' techpack --include='Kconfig*' | head -n 200 || true; grep -R -l -E 'depends on.*(ARCH_QCOM|ARCH_MSM)' techpack --include='Kconfig*' | xargs -r sed -i -E '/depends on.*(ARCH_QCOM|ARCH_MSM)/d' || true; grep -q 'techpack/audio/Kconfig' sound/Kconfig || echo 'source "techpack/audio/Kconfig"' >> sound/Kconfig; grep -q 'techpack/audio' Makefile || echo 'obj-$(CONFIG_SND_SOC_SDM450) += techpack/audio/' >> Makefile; [ -f techpack/audio/Kconfig ] || printf 'config %s
	tristate "%s"
' SND_SOC_SDM450 SND_SOC_SDM450 SND_SOC_EXT_CODEC_SDM450 SND_SOC_EXT_CODEC_SDM450 SND_SOC_QDSP6V2 SND_SOC_QDSP6V2 SND_SOC_MSM_QDSP6V2_INTF SND_SOC_MSM_QDSP6V2_INTF MSM_QDSP6V2_CODECS MSM_QDSP6V2_CODECS MSM_QDSP6_APRV2 MSM_QDSP6_APRV2 MSM_QDSP6_NOTIFIER MSM_QDSP6_NOTIFIER MSM_ADSP_LOADER MSM_ADSP_LOADER MSM_ULTRASOUND MSM_ULTRASOUND SND_SOC_CPE SND_SOC_CPE SND_SOC_WCD_CPE SND_SOC_WCD_CPE SND_SOC_ANALOG_CDC SND_SOC_ANALOG_CDC SND_SOC_DIGITAL_CDC_LEGACY SND_SOC_DIGITAL_CDC_LEGACY SND_SOC_WCD9335 SND_SOC_WCD9335 SND_SOC_WCD9XXX_V2 SND_SOC_WCD9XXX_V2 WCD9XXX_CODEC_CORE WCD9XXX_CODEC_CORE SND_SOC_WCD_MBHC SND_SOC_WCD_MBHC SND_SOC_WSA881X SND_SOC_WSA881X SND_SOC_WSA881X_ANALOG SND_SOC_WSA881X_ANALOG SND_SOC_MSM_HDMI_CODEC_RX SND_SOC_MSM_HDMI_CODEC_RX SND_SOC_MSM_STUB SND_SOC_MSM_STUB PINCTRL_WCD PINCTRL_WCD SOUNDWIRE SOUNDWIRE SOUNDWIRE_WCD_CTRL SOUNDWIRE_WCD_CTRL > techpack/audio/Kconfig; cat techpack/audio/Kconfig; python3 -c "import os,shutil; [shutil.copy(os.path.join(r,'Kbuild'),os.path.join(r,'Makefile')) for r,d,f in os.walk('techpack') if 'Kbuild' in f and 'Makefile' not in f]"; python3 -c "import os; [open(os.path.join(r,'Makefile'),'a').close() for r,d,f in os.walk('techpack') if 'Makefile' not in f]"; mkdir -p techpack/audio/asoc/codecs/msm_sdw; touch techpack/audio/asoc/codecs/msm_sdw/Makefile; python3 -c "import os,re; [os.makedirs(os.path.join(r,m.group(1)),exist_ok=True) or open(os.path.join(r,m.group(1),'Makefile'),'a').close() for r,d,fs in os.walk('techpack') for fn in fs if fn in ('Kbuild','Makefile') for m in re.finditer(r'obj-[^=]*\+=\s*([A-Za-z0-9_.-]+)/',open(os.path.join(r,fn),errors='ignore').read())]"; python3 -c "import os,re; [open(p,'w').write(re.sub(r'#ifdef (CONFIG_[A-Z0-9_]+)',r'#if IS_ENABLED(\1)',open(p,errors='ignore').read())) for r,d,fs in os.walk('techpack') for fn in fs if fn.endswith(('.h','.c')) for p in [os.path.join(r,fn)]]"; ls drivers/pinctrl/core.h drivers/pinctrl/pinctrl-utils.h || true; grep -q 'drivers/pinctrl/core.h' techpack/audio/soc/pinctrl-wcd.c || { printf '%s
' '#include "../../../drivers/pinctrl/core.h"' '#include "../../../drivers/pinctrl/pinctrl-utils.h"' | cat - techpack/audio/soc/pinctrl-wcd.c > /tmp/pw.c && mv /tmp/pw.c techpack/audio/soc/pinctrl-wcd.c; }; grep -q 'asoc/codecs -I' techpack/audio/asoc/codecs/Makefile || echo 'ccflags-y += -I$(srctree)/techpack/audio/asoc/codecs -I$(srctree)/techpack/audio/include -I$(srctree)/techpack/audio/asoc' >> techpack/audio/asoc/codecs/Makefile; ls -la techpack/audio/asoc/codecs/wcd934x/ || true; grep -n wcd934x techpack/audio/asoc/codecs/Kbuild techpack/audio/asoc/codecs/Makefile || true; sed -i '1i #include <linux/of.h>' techpack/audio/soc/pinctrl-wcd.c; head -n 5 techpack/audio/soc/pinctrl-wcd.c; find techpack -name 'wcd934x*' | sort; grep -R -n 'wcd934x_' techpack/audio/asoc/codecs --include='*.c' --include='*.h' | head -n 50 || true; sed -i '/wcd934x\//d' techpack/audio/asoc/codecs/Kbuild techpack/audio/asoc/codecs/Makefile; find techpack -name Makefile | sort; make ARCH=arm64 O=out ${MAKE_ARGS:-} modules -j"$(nproc)"

# Rename *_dlkm.ko -> vendor audio_*.ko names
declare -A MAP=( [machine]=machine_sdm450 [machine_ext]=machine_ext_sdm450 )
count=0
while read -r ko; do
  base=$(basename "$ko" _dlkm.ko); dest="${MAP[$base]:-$base}"
  cp "$ko" "$OUT/audio_${dest}.ko"; count=$((count+1))
done < <(find out/techpack/audio -name '*_dlkm.ko')
ls -l "$OUT"; echo "built $count modules (expect 23 mirror + AW87329 separate = 24)"
[ "$count" -ge 23 ] || { echo "BLOCKER: fewer than 23 audio modules built"; exit 1; }
