#!/bin/bash
# Assert fragment survived olddefconfig. Usage: check-config.sh out/.config [fragment]
set -euo pipefail
CFG="${1:?out/.config}"; FRAG="${2:-config/a20s.fragment}"
fail=0
need() { grep -qx "$1" "$CFG" || { echo "MISSING/DROPPED: $1"; fail=1; }; }
neednot() { if grep -q "^$1=" "$CFG"; then echo "MUST BE OFF: $1=$(grep "^$1=" "$CFG")"; fail=1; fi; }
# GSI kept
for s in CONFIG_PSI=y CONFIG_BPF=y CONFIG_BPF_SYSCALL=y CONFIG_CGROUP_BPF=y \
  CONFIG_OVERLAY_FS=y CONFIG_ANDROID_BINDER_IPC=y CONFIG_ASHMEM=y; do need "$s"; done
# ABI / no force-load
need CONFIG_MODVERSIONS=y; neednot CONFIG_MODULE_FORCE_LOAD
# A20s hardware
need CONFIG_TOUCHSCREEN_ILI=y; need CONFIG_FPR_FPC=y; need CONFIG_FB_MSM_MDSS=y
need CONFIG_ARCH_SDM450=y; need CONFIG_PRONTO_WLAN=m
need 'CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE_NAMES="sda450.dtb sdm450.dtb"'
# Audio modules flipped to =m (spot-check anchors; full set gated by .ko list)
for s in CONFIG_SND_SOC_MSM_QDSP6V2_INTF=m CONFIG_SND_SOC_WCD_MBHC=m; do need "$s"; done # SDM450/ANALOG_CDC/APRV2 are techpack autoconf symbols, not Kconfig
for s in CONFIG_SND_SOC_FS16XX CONFIG_SND_SOC_TFA98XX CONFIG_SND_SMARTPA_AW8864 CONFIG_SND_SOC_AW87359; do neednot "$s"; done
# Stock clocks: fragment must not touch freq/opp/voltage
if grep -iE 'CONFIG_.*(FREQ|OPP|OVERCLOCK|VOLTAGE)' "$FRAG" | grep -v '^#'; then
  echo "BLOCKER: fragment touches clocks (stock clocks only)"; fail=1; fi
[ "$fail" = 0 ] && echo "check-config: OK" || { echo "check-config: FAILED"; exit 1; }
