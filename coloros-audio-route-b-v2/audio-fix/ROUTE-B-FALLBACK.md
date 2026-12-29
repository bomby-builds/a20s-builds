# Route B fallback (2026-12-29): no Samsung mirror; SDM450 techpack mirror found
Alex: GSI_PROFILE=1 keep features, rebuild audio, every CRC match. No flash/publish.

## Search result (verified by sparse clone + text inspection)
- NO alternative mirror of SM-A207F_SEA_RR_Opensource.zip found (web + GitHub
  repo search). Only opensource.samsung.com listing (SM-A207F/SM-A207M,
  A207FXXS5CWF1/A207MUBS4CWF1), modal/attachId-gated. Parent browser still
  needed for the authoritative zip.
- All A20s kernel trees = techpack/stub only: GalaxyA20s/android_kernel_
  samsung_a20s@e8bedc9, shashankx86@47aa390, bigsuperstuff@17f42d5,
  farahabadi/android_kernel_samsung_sdm450 branch A207FXXU2BTH2@fc83fb7
  (stock import, stub), agx7p (a02q, stub), Galaxy-MSM8953 (no techpack).
- FOUND generic SDM450 techpack: ifoodplayer/android_kernel_samsung_sdm450
  branch lineage-20 @cae495d1cb5eb5ae029550f71d5fdac2e92ee916
  (A02s/A11 Samsung kernel + grafted QCOM/Huaqin techpack/audio).
  Has config/sdm450auto.conf + sdm450autoconf.h, asoc/msm8952.c
  (CONFIG_SND_SOC_SDM450 -> machine_dlkm), msm8952-slimbus.c
  (CONFIG_SND_SOC_EXT_CODEC_SDM450 -> machine_ext_dlkm).
  Stock audio_machine_sdm450.ko compatible=qcom,msm8952-audio-codec and
  machine_ext=qcom,msm8952-audio-slim-codec: same machine drivers.
- NO AW87329 anywhere public (web/GitHub/grep.app 429): that tree has
  aw8864/aw87359 config only, zero aw87329 strings. Samsung-only module.

## Coverage: 23/24 audio modules from mirror, rename *_dlkm.ko -> audio_*.ko
adsp_loader analog_cdc apr cpe_lsm digital_cdc hdmi machine(->machine_sdm450)
machine_ext(->machine_ext_sdm450) mbhc native pinctrl_wcd platform q6
q6_notifier stub swr swr_ctrl usf wcd9335 wcd9xxx wcd_core wcd_cpe
wsa881x wsa881x_analog. Missing: audio_AW87329 only.
mpq-adapter/mpq-dmx-hw-plugin NOT in audio techpack (video techpack);
separate hunt, do not claim CRC gate covers them until sourced.

## AW87329 concrete fallback (if Samsung zip lacks it / never arrives)
Stock ko interface (verified nm/strings on vendor set):
- compatible awinic,aw87329_pa, desc "awinic aw87329 pa driver", depends=
- exports: aw87329_audio_{kspk,drcv,abrcv,off}, aw87329_hw_{on,off,reset},
  aw87329_read_chipid, aw87329_{kspk,drcv,abrcv}_reg_val
- firmware: aw87329_{kspk,drcv,abrcv}.bin via request_firmware_nowait
  (must confirm present in vendor firmware dir before packaging)
- only consumer: audio_analog_cdc.ko imports aw87329_audio_{kspk,off}
  (machine_sdm450 does NOT import AW symbols; modules.dep edge is via analog)
Plan: reimplement minimal I2C driver (~0x2200B text in stock ko) from
disassembly of stock ko + AW87329 datasheet (I2C, RSTN GPIO aw87329_rst,
chipid read, reg_val tables = firmware .bin register sequences), export
same 4 audio_* symbols, patch sdm660_cdc analog_cdc to call kspk/off at
same DAPM points as stock (locate via stock analog_cdc disasm xrefs).
CRC match by construction (built vs TestKernel symvers, inter-module
CRCs from same build). Speaker/receiver modes kspk/drcv/abrcv preserved.

## Compile-ready inputs prepared (this dir)
- .github/workflows/coloros-audio-techpack-v2.yml: source_mode=
  sdm450-mirror (default, no Samsung URL needed) | samsung (URL input);
  pinned mirror commit; inject techpack BEFORE module build; fix
  AUDIO_ROOT hardcode (kernel/msm-4.9 -> srctree/techpack/audio);
  config fragment =m (sdm450auto.conf is =y, useless for .ko);
  rename map; classified CRC audit incl. inter-module; artifact always.
- build-audio-techpack-v2.sh: same logic standalone, fail-loud gates.
- Known unknowns to verify in first report-only run: TestKernel
  build_kernel.sh toolchain env + whether it regenerates out/.config
  (fragment merge point), techpack vs TestKernel header drift (4.9.227
  both, but backports), pronto rebuild source, mpq source.
Gate unchanged: kernel_mismatches=0 AND missing=0 AND inter-module CRC
mismatches=0 for all 24 (+pronto rebuilt same kernel), GSI_PROFILE=1,
AUDIO_ABI_COMPAT=0. report_only=true first run only.

## Blocker for parent
Push v2 workflow+script to bomby-builds/a20s-builds (or a20s kernel repo)
and dispatch on Sengi (Alex approved) — generic subagent cannot push/run.
In parallel parent browser: Samsung zip; if it contains AW87329 source,
prefer it over reimplementation (source_mode=samsung).
