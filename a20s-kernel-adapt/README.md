# A20s kernel adaptation package (Task 2, Alex approved 2026-12-29)

Donor: `donor-remake/kernel-sdm450` — Linux 4.9.319, `a02q_open_defconfig`
(1666 CONFIGs, PSI=y, BPF/CGROUP_BPF=y, MODVERSIONS=y, zero `=m`),
techpack/audio with `config/sdm450auto.conf`, ARCH_HS50 + SEC_A02Q_PROJECT.
This package adapts it to Galaxy A20s (SM-A207M, SDM450) and compiles on
Sengi via GitHub Actions. Kernel source is NOT in this tarball; the
workflow clones it (inputs `kernel_repo`/`kernel_ref`, defaults
ifoodplayer/android_kernel_samsung_sdm450 @ lineage-20 — the tree the
local donor matches: LOCALVERSION "-ifoodplayer", sdm450 techpack) and
the build script identity-gates version/defconfig/techpack before
compiling, so a wrong clone fails loud instead of building silently.

## Adaptation (config/a20s.fragment, asserted by scripts/check-config.sh)
- GSI features kept/pinned: PSI, BPF, BPF_SYSCALL, CGROUP_BPF,
  NET_CLS_BPF, OVERLAY_FS, binder, ashmem, namespaces, seccomp.
- Touch: `CONFIG_TOUCHSCREEN_ILI=y` — A20s Ilitek ILI9881H
  (`drivers/input/touchscreen/ILI_touch/ilitek.h` ILI9881H_AD/AE).
  Donor HS50 touch (ILI_HS50/NOVA/HIMAX) kept for panel variants.
  Vendor must ship `ILITEK_ILI9881H_*.bin` firmware (vendor task).
- Panel: `FB_MSM_MDSS` + **stock A20s dtbo**. Donor has no ili9881h
  panel dtsi (only ili9882h hs50, ili9881c zql1695) — no invented
  timings; stock dtbo carries the panel node (proven pattern).
- Fingerprint: `CONFIG_FPR_FPC=y` built-in (FPC1511;
  `drivers/misc/fpr_FingerprintCard/fpc1020_platform_tee.c`, was unset
  in a02q). Egis not enabled.
- AW87329 amp: donor techpack has aw8864/aw87359 only, **no aw87329**.
  Build injects Samsung `audio-fix/samsung-audio-kernel.tar.gz`
  (Platform audio-kernel, `asoc/aw87329_audio.c`) as techpack/audio,
  discovers the AW87329 Kconfig symbol at build time (never guessed),
  flips audio to `=m`. A02q amps (fs16xx/tfa98xx/aw8864/aw87359) off.
- DTB pair: appended `sda450.dtb sdm450.dtb`
  (`CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE_NAMES`), both also built as
  standalone artifacts. First run: compare vs stock boot DTB set.
- Stock clocks only: fragment touches no freq/opp/voltage (gated).
- `CONFIG_PRONTO_WLAN=m` (vendor load order after WCNSS trigger).

## CRC gates (every CRC must match, no force-load)
One compilation builds vmlinux + all modules (24 audio + pronto,
`config/expected-modules.txt`). Gates, in order:
1. donor identity (4.9.319, PSI/BPF defconfig, techpack, ILI, FPC)
2. check-config.sh (no dropped fragment symbols, MODULE_FORCE_LOAD off)
3. DTB pair both built; expected module set complete
4. audit-all-ko-crc.py --include-pronto: kernel_mismatches=0, missing=0
5. verify-modules.py: vermagic == kernelrelease for every .ko,
   module_layout uniform and == Module.symvers, no blanked __versions
`report_only=true` (first dispatch) downgrades 3–5 to reports so the
artifact + full mismatch list always upload. Never ship report-only
output; never blank __versions / MODVERSIONS=n / force-load (v0.5 hang).
Not covered: mpq-adapter/mpq-dmx-hw-plugin (video techpack) — vendor
must drop/rebuild stock mpq or they CRC-reject on this kernel.

## Boot signing plan (64MiB)
`scripts/pack-boot.sh`, only when `boot_cmdline` input is given:
header v1, no ramdisk (SAR), board SRPSF13B002, Image.gz-dtb kernel,
SEANDROIDENFORCE trailer, padded/truncated to exactly 67108864 bytes
(size-gated, sha256 printed). Samsung SignerVer02/AVBf cannot be
forged: keep the existing proven vbmeta/dtbo set (stock dtbo 8MiB,
single entry) and do not pair this boot with stock enforcing vbmeta.
Page size (2048 default), os_version/patch level and cmdline MUST be
verified against a stock/proven boot.img unpack before first flash —
cmdline has no default on purpose.

## Parent push/run steps (browser/GitHub UI)
1. Push this package to **bomby-builds/a20s-builds** (private: it
   contains Samsung audio-kernel source) preserving paths:
   `.github/workflows/a20s-kernel-sengi.yml`, `config/`, `scripts/`,
   `patches/`, `audio-fix/samsung-audio-kernel.tar.gz`, `README.md`.
   (Muse GitHub App cannot push workflows — Alex/parent browser adds
   the workflow file via GitHub web UI if push is rejected.)
2. Actions → a20s-kernel-sengi → Run workflow: runner
   `sengi-basic-8-ubuntu-2404`, kernel_repo/ref defaults,
   **report_only=true**, boot_cmdline empty (first run).
3. Read artifact `a20s-kernel-adapt`: kernel-rev.txt (donor identity),
   check-config.txt, dtb-pair.txt, modules-list.txt, crc-audit.txt,
   verify-modules.txt. Fix any MISSING MODULE / AW87329 symbol /
   DTB-target failure in the package, re-push, re-run report-only.
4. When report-only is clean (25/25 modules, 0 mismatches/missing,
   uniform module_layout): re-dispatch report_only=false with the
   proven boot_cmdline to get gated boot.img (67108864B) + modules.
5. Flash boot + matching vendor modules together (never mix with
   stock audio/pronto .ko); revert = previous proven boot.img.
   Untested on hardware until Alex flashes.
