# Empty audio modules — diagnosis + v3 fix (2026-12-29)

Run: bomby-builds/a20s-builds 52650366365, artifact coloros-audio-route-b-v2.
24 .ko, every .text/.data/.bss = 0, 8-ish symbols, depends= empty,
exactly 1 CRC each (module_layout=00a13bb8), total CRC symbols = 24.
CRC audit "0 mismatches" was vacuous. No audio_AW87329.ko, no boot.img.

## Root cause (verified, not guessed)

The script that actually ran is NOT the local v2 script. The copy in
bomby-builds/a20s-builds `coloros-audio-route-b-v2/audio-fix/
build-audio-techpack-v2.sh` (sha256 7b916172…) had grown huge one-liner
hacks during browser iterations. One of them rewrote
`#ifdef CONFIG_X` → `#if IS_ENABLED(CONFIG_X)` in every techpack
.c/.h with, in effect:

    [open(p,'w').write(re.sub(..., open(p).read())) for ... in os.walk(...)]

Python evaluates `open(p,'w')` first — truncating the file to 0 bytes —
and only then evaluates the argument `open(p).read()`, which reads the
now-empty file. Every .c/.h under techpack/audio was emptied before
compiling.

Evidence in the artifact .ko files matches exactly:
- FILE symbols for every constituent object (platform_dlkm.ko lists all
  20 platform .c files, machine_dlkm.ko lists msm8952.c) — the composite
  object lists were correct and the objects were compiled and linked.
- 0 DW_TAG_subprogram in .debug_info, .text=0: each translation unit
  preprocessed to nothing (only kernel header types in debug info).
- Module lists were otherwise right: PLATFORM_OBJS had exactly the 20
  base objects, no dolby/qti_pp/hwdep objects (those CONFIGs were not
  in the fragment).

So Kbuild/obj-m/subdir traversal was NOT the failure. The objects were
selected, compiled, and linked — from empty sources.

## Secondary bugs in the v2 package (local + remote)

1. Local v2 script/workflow could never have produced the artifact:
   - Audio CONFIGs (SND_SOC_SDM450, SND_SOC_QDSP6V2, …) are not Kconfig
     symbols anywhere in TestKernel (techpack is stub-only). Appending
     them to out/.config + olddefconfig drops them; the grep gate would
     exit. The remote script fixed this by generating
     techpack/audio/Kconfig and sourcing it from sound/Kconfig.
   - MAKE_ARGS was never set by the workflow, so `make modules` would
     use host gcc with CONFIG_CROSS_COMPILE="". Remote script hardcoded
     the cross/clang vars from build_kernel.sh.
   - Samsung audio-kernel/Makefile has no SDM450 branch (only
     SDM845/SDM670/SDXPOORWILLS): it never includes
     config/sdm450auto_n9.conf nor force-includes sdm450autoconf_n9.h.
     The donor in-tree techpack Makefile does both for ARCH_SDM450.
     With Kconfig =m, C code only sees CONFIG_X_MODULE, hence the
     IS_ENABLED rewrite (correct idea, destructive implementation).
   - asoc/codecs/Kbuild obj-y += wcd934x/ msm_sdw/ when KERNEL_BUILD=1,
     but neither subdir exists in Samsung source. Remote script deleted
     the wcd934x line and stubbed msm_sdw.
   - soc/pinctrl-wcd.c includes "core.h"/"pinctrl-utils.h"
     (drivers/pinctrl), but Samsung source ships zero-byte placeholder
     headers at soc/core.h + soc/pinctrl-utils.h that shadow them for
     quote-includes (include/soc/internal.h is a third genuine
     zero-byte placeholder). Remote script worked around it by
     prepending relative includes; v3 deletes the two placeholders
     (asserted zero-byte first) and adds -I drivers/pinctrl.
   - Copying Kbuild→Makefile everywhere was a no-op: scripts/
     Makefile.build gives Kbuild precedence over Makefile.
2. AW87329 missing: CONFIG_SND_SOC_AW87329 was in neither the .config
   fragment nor the generated Kconfig list, even though Samsung source
   has asoc/aw87329_audio.c and config/sdm450auto_n9.conf sets it =m.
   Stock audio_analog_cdc.ko imports aw87329_audio_kspk/off, so the
   set could never load complete.
3. Sub-object symbols missing (DOLBY_DS2/LICENSE, QTI_PP, SND_HWDEP_
   ROUTING, DTS_SRS_TM, SND_SOC_WCD_MBHC_LEGACY, …): platform/q6/mbhc
   would have been missing objects stock has (stock platform imports
   adm_dolby_dap_send_params, msm_dts_srs_tm_* from q6).
4. No boot.img/Image in artifact; kernel/out/.config silently skipped
   by upload-artifact (dotfile). No kernel to be "matched" with.
5. Gates checked module count only — empty modules passed.

## v3 package (this directory)

- build-audio-techpack-v3.sh: clean rewrite incorporating the remote
  script's working fixes safely:
  - source-integrity gate: .c/.h byte total before/after edits, any
    zero-byte or shrinking source fails the build;
  - IS_ENABLED rewrite reads fully before writing;
  - full sdm450auto_n9.conf symbol set (42 symbols) incl.
    SND_SOC_AW87329=m, minus WCD_DSP_GLINK (stock ships no wglink
    module, not in modules.load); symbols already defined in tree
    Kconfigs (REGMAP_SWR, MSM_CDC_PINCTRL, MSM_AVTIMER, …) are not
    redefined; every symbol asserted =m after olddefconfig;
  - sdm450autoconf_n9.h force-include via LINUXINCLUDE (stock
    external-build mechanism);
  - wcd934x/ + msm_sdw/ stub Makefiles, drivers/pinctrl include path
    for soc/, codecs sibling include path — no source deletions;
  - toolchain vars reconstructed exactly as build_kernel.sh;
  - hard gates: exactly 25 expected audio_*.ko (24 + AW87329),
    every .text > 0, every module >1 CRC, total CRC symbols > 100
    (stock total 1487; smallest stock module audio_stub.ko: .text=92,
    5 CRCs).
- audit-all-ko-crc.py: same classification as v2 plus .text/CRC-count/
  AW87329 gates; empty-module and total-CRC gates are not downgraded
  by --report-only in the workflow (asserted from audit output).
- pack-boot.py: boot.img header v1, page 2048, board SRPSF13B002,
  no ramdisk, kernel_addr 0x80008000, tags 0x81e00000, proven cmdline
  (all verified against infinityx-a20s/boot.img), SEANDROIDENFORCE
  trailer, padded to 67108864B. SignerVer02/AVBf cannot be forged —
  pair only with existing proven vbmeta/dtbo.
- .github/workflows/coloros-audio-techpack-v3.yml: Samsung source
  required (AW87329 gate), kernel build, module build, boot.img pack,
  CRC audit, artifact coloros-audio-route-b-v3 with audio-out/,
  boot.img, kernel-image.bin, crc-audit.txt, sha256sums.txt,
  kernel-config.txt (renamed .config), Module.symvers.
  report_only=true first run downgrades only CRC mismatch/missing.

## Parent push/run steps (browser/GitHub UI; no PC transfer/publishing)

1. Push this package to bomby-builds/a20s-builds preserving paths
   (coloros-audio-route-b-v3/audio-fix/… incl. samsung-audio-kernel.
   tar.gz, private repo — Samsung source), workflow to
   .github/workflows/coloros-audio-techpack-v3.yml via web UI if the
   GitHub App push is rejected for workflows.
2. Actions → coloros-audio-techpack-v3 → Run workflow:
   runner sengi-basic-8-ubuntu-2404, report_only=true, boot_cmdline
   empty (proven default).
3. Artifact must show: 25 .ko incl. audio_AW87329.ko, every .text>0,
   TOTAL symbols in the hundreds/thousands (not 24), empty=0,
   boot.img 67108864B. Fix any compile errors in the package and
   re-run report-only; do not inject/flash report-only output.
4. When clean: re-dispatch report_only=false, then inject modules +
   boot together, e2fsck/size/labels, hash-verify. Untested on
   hardware until Alex flashes. Revert = previous proven boot/vendor.
