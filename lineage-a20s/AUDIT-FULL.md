# Full audit — LineageOS 24 A20s vendor+kernel package (2026-12-29)

No Sengi/Actions runs used. Evidence: real lineage-24.0 manifest
(default.xml + snippets/lineage.xml, raw GitHub), shallow LOS24 clones
of hardware/interfaces, hardware/qcom-caf/common, vendor/lineage,
CAF msm8953 audio/display/media @ lineage-24.0-caf-msm8953.

Verdict: sync should now pass; first run will most likely die at
Soong analysis (missing/renamed HAL modules, QCOM namespace/config),
then sepolicy/VINTF, then kernel compile. Boot is a separate, later
problem (blobs, VNDK, 4.9 kernel).

## Fixes applied locally in this audit

1. **Sync groups**: `repo init -g default,msm8953,...` (was
   `default,qcom,msm8953`). `qcom` group syncs EVERY CAF platform
   (sm8150…sm8850 audio/display/media/agm/pal…) — disk/time blowup
   on Sengi 136GB free. But msm8953 display + qcom-caf/common are
   `groups="qcom"` only in LOS24 manifest, so local manifest now
   remove-project (name+path) + re-adds just those two. Audio/media
   are `groups="qcom,msm8953"` and sync via msm8953 group.
   Duplicate CAF entries already removed before this audit.
2. **GOMEMLIMIT 46GiB → 24GiB** in build-lineage.sh (Sengi = 32GB
   RAM; 46GiB was Blacksmith-64GB tuning, would OOM/thrash).
3. **bacon jobs `-j16` → `-j$(nproc)`** (Sengi = 8 vCPU).
4. **Partition gates + BoardConfig system size** updated to new
   layout: system 6519MiB = 6836580352 B (cache stolen), vendor
   540MiB, product 56MiB, boot 64MiB.
5. **Workflow timeout 360 → 120 min** (Sengi free job cap is 2h;
   360 was meaningless) and release notes system size corrected.

Syntax validated: bash -n both scripts, XML manifest+VINTF parse,
workflow YAML parse.

## PRODUCT_PACKAGES audit (42 names, device.mk)

Verified present in LOS24 clones (module definition found):
audio@6.0-impl, audio.effect@6.0-impl, audio.service,
bluetooth.audio-impl (AIDL), soundtrigger@2.3-impl,
camera.provider@2.4-impl/-service, allocator@2.0-impl/-service,
composer@2.1-service, mapper@2.0-impl, hwcomposer.qcom,
libOmxCore, health@2.1-service, sensors@1.0-service,
cas@1.2-service, atrace@1.0-service. (16)

Present in tree but NOT under requested name / renamed:
- composer@2.1-impl → only `-service` + `-passthrough` exist.
- memtrack@1.0-impl/-service → HIDL memtrack gone, AIDL only
  (hardware/interfaces/memtrack/aidl). Also qcom-caf/common/memtrack.
- wifi@1.0-service → AIDL `android.hardware.wifi-service` now;
  HIDL wifi 1.0–1.6 interfaces exist, service does not.
- light-service / vibrator-service → only `.example` in
  interfaces; real ones are device/lineage HALs
  (e.g. `android.hardware.light-service.lineage` in
  hardware/lineage/interfaces — not verified cloned).
- dumpstate@1.1-service-lazy → HIDL dumpstate gone, AIDL example only.
- configstore@1.1-service → hardware/interfaces/configstore
  directory does not exist in LOS24. Dead.
- usb@1.1-service.wahoo → wahoo (Pixel) service, not in LOS24
  interfaces (usb@1.0-service / AIDL example exist).
- drm@1.3-service.clearkey → not in interfaces/drm (1.0 service
  variants + AIDL); clearkey service lives elsewhere (frameworks/av
  or vendor) — unverified, likely renamed AIDL.
- media.omx@1.0-service → not found in interfaces/media.
- gnss@2.1-service-qti, bluetooth@1.0-service-qti,
  thermal@2.0-service.qti, power-service-qti,
  gatekeeper@1.0-service-qti, keymaster@4.0-service-qti →
  qti-suffixed services come from vendor/qcom/opensource/* or
  device-common trees. LOS24 manifest has those repos only for
  newer platforms (kaanapali/lanai groups, not synced). For
  msm8953 these were in xiaomi/msm8953-common-era trees.
  **Not in synced tree → missing.**
- audio.primary.msm8953, audio.bluetooth/r_submix/usb.default,
  sound_trigger.primary.msm8953, gralloc.msm8953 → CAF audio/
  display Makefiles generate platform-suffixed modules via
  TARGET_BOARD_PLATFORM + soong config; not literal names in
  Android.bp. Plausible IF QCOM config is wired (see below),
  otherwise missing.

Mitigation already in package: ALLOW_MISSING_DEPENDENCIES=true.
That downgrades missing PRODUCT_PACKAGES to warnings in Soong
analysis — build proceeds with HALs absent. It does NOT save
missing dependencies of present modules.

## Ranked blockers

1. **QCOM CAF wiring missing in BoardConfig/device.mk.**
   No `include hardware/qcom-caf/common/BoardConfigQcom.mk`, no
   TARGET_ENFORCES_QSSI, no PRODUCT_SOONG_NAMESPACES for
   hardware/qcom-caf/msm8953. BoardConfigQcom.mk maps msm8953 →
   UM_3_18 (or UM_4_9_LEGACY with QSSI) HAL family and sets soong
   configs; without it CAF audio/display/media modules are
   invisible/misconfigured → audio.primary/gralloc/hwcomposer
   missing or wrong variant. This is the most likely first
   Soong failure after sync. Fix needs care (QSSI on/off changes
   HAL family) — not blind-applied; decide before run:
   msm8953 + 4.9 kernel + vendor-only ⇒ TARGET_ENFORCES_QSSI=true
   is the LOS24-era convention for legacy UM platforms.
2. **~15 dead/renamed HAL package names** (above). With
   ALLOW_MISSING_DEPENDENCIES they warn, not fail — but vendor
   then ships without wifi/light/vibrator/thermal/power/
   gatekeeper/keymaster/gnss/bluetooth/configstore/dumpstate/
   memtrack services. Compile ≠ usable vendor. Rename to AIDL/
   lineage variants where they exist, drop configstore/dumpstate/
   memtrack HIDL, source qti services from an msm8953-common
   tree or blobs.
3. **Sepolicy placeholder.** sepolicy/ has only contexts +
   vendor_sepolicy.cil (171B, no .te rules), plat_sepolicy_vers
   31.0. BOARD_VENDOR_SEPOLICY_DIRS points there; prepare drops
   BOARD_SEPOLICY_VERS but plat_sepolicy_vers.txt still says
   31.0 and VINTF sepolicy version 31.0. A17 policy compile may
   fail on version/context types (hal_configstore_* type may not
   exist in A17 plat policy — configstore is gone). Permissive
   cmdline saves runtime, not compile. Likely failure #2/#3.
4. **VINTF mismatch.** manifest.xml target-level=5, sepolicy
   31.0; declares HALs not in packages (fingerprint/radio/
   tetheroffload/vendor.qti.* = blob-only, absent without donor)
   and omits packaged HALs (audio, camera, cas, soundtrigger,
   omx, thermal, vibrator, dumpstate, light is AIDL v1 declared
   but package name unverified). compatibility_matrix declares
   vendor-ndk/system-sdk 31 only. In a full LOS24 build, vintf
   assembly/checks (assemble_vintf, checkvintf) can fail the
   build; paired with a GSI, target-level 5 vs framework matrix
   level 7+ risks hwservicemanager refusing HALs. Fix: regenerate
   manifest from actual packages+blobs, sepolicy version current.
5. **Kernel branch state unverified.** prepare clones
   bomby-builds/android_kernel_samsung_a20s@a20s-infinityx-4.9;
   bootstrap created it, but wakelock shim (port.sh:38) may
   postdate bootstrap — branch may lack include/linux/wakelock.h
   → fingerprint driver compile error (the exact run-#1 kernel
   failure). PSI seeded by prepare if absent. DTB pair
   (sda450+sdm450) in fragment; SMEM fix in apply-smem-fix.py but
   prepare-tree.sh does NOT run it on the cloned-branch path
   (only fallback port path mentions it) — if branch lacks SMEM
   fix, kernel panics at socinfo ~0.32s. Verify branch contents
   (wakelock.h, socinfo return, defconfig PSI/DTB names) before
   spending a run; re-bootstrap with force if stale.
   Kernel fallback path is broken: `$REPO_ROOT/a20s-kernel/port.sh`
   — repo layout is vendor-build/+lineage-a20s/, no a20s-kernel/
   (port.sh lives in kernel-tree/scripts/). Fallback would fail.
6. **dtboimage target.** BOARD_DTBOIMG_PARTITION_SIZE set but no
   BOARD_KERNEL_DTBO / dtbo config; `mka bootimage vendorimage
   dtboimage` likely fails on dtboimage, fallback reruns
   boot+vendor (wastes time, Sengi 2h cap). Stock dtbo is reused
   anyway — drop dtboimage from target.
7. **Boot image not flashable as built.** No BOARD_MKBOOTIMG_ARGS,
   BOARD_INCLUDE_DTB_IN_BOOTIMG=true with Image.gz-dtb (double
   DTB risk), no Samsung trailer signing in build. boot.img from
   mka needs manual repack/sign (known, documented). Also
   BOARD_CACHEIMAGE_* still defined though cache partition is
   being deleted — harmless unless cacheimage built.
8. **Blobs absent by default.** blob_vendor_img_url empty ⇒
   HALs-only vendor: no RIL/QCRIL, camera core, Adreno, Widevine,
   fingerprint, WCNSS/BT firmware, cnss-daemon, qseecomd.
   Will not boot a GSI to usable state. With donor: 1816 blob
   entries copied via PRODUCT_COPY_FILES (prepare script);
   A11 blobs vs A17 libs DT_NEEDED closure risk; blob loop
   strips `vendor/` prefix and `;` suffix but proprietary-files
   entries have no dst mapping — files land at same relative
   path, OK. Generated a20s-vendor.mk trailing backslash on
   last entry is fine. mount loop needs sudo on runner (ok).
9. **Prepare script order/paths.** First sed block runs before
   device inject on nonexistent device/samsung/a20s — all lines
   `|| true`, harmless dead code; second block after inject does
   the real VNDK/sepolicy patch. WORK=/home/runner/lineage from
   workflow env (Sengi user is runner — verified in sengi-test).
   REPO_ROOT defaults to GITHUB_WORKSPACE. Kernel clone into
   kernel/samsung/a20s: if LOS24 sync already created
   kernel/samsung (it doesn't by default) clone would fail into
   fallback. `repo sync -j16` on 8 vCPU: network-bound, fine.
   Disk gate 80GB: trimmed shallow sync estimate 65–90GB +
   out/ vendor-only; Sengi 136GB free — tight but plausible;
   ccache 50G maxsize + actions/cache restore adds pressure,
   consider CCACHE_MAXSIZE=20G for Sengi.
10. **Workflow.** Inputs OK (runner/build_target/kernel repo+
    branch/blob URL). Deps list missing erofs-utils, imagemagick,
    schedtool, squashfs-tools, xxd, python3-protobuf vs current
    LOS wiki list — vendorimage/bootimage may not need them,
    bacon might. Release step: `gh release create out-lineage/*`
    fails if out-lineage empty; notes still say "m bacon,
    Blacksmith" (stale text). actions/cache key includes run_id
    (always miss, restore-keys fallback works). No artifact
    upload on failure — failed run = log only, no partial out/.
    Add `if: always()` log/out artifact step before first run.
11. **Lunch target.** cp2a is correct LOS24 release config
    (android-17.0.0_r1, verified manifest + wiki). AndroidProducts
    lists lineage_a20s-cp2a-{userdebug,user,eng} + infinity.
    lineage_a20s.mk inherits core_64_bit + full_base_telephony +
    device.mk + common_full_phone — order OK. PRODUCT_SHIPPING_
    API_LEVEL 28 in device.mk vs A17: shipping API drives VNDK/
    sepolicy compat; 28 may trigger legacy checks/failures in
    A17 build (vendor interface freeze). Unverified — watch log.
12. **BoardConfig A17 vars.** BOARD_BUILD_SYSTEM_ROOT_IMAGE
    (deprecated, may error/warn), TARGET_USES_64_BIT_BINDER,
    BOARD_VENDORIMAGE_JOURNAL_SIZE, TARGET_KERNEL_CLANG_COMPILE
    (legacy; LOS24 kernel build uses prebuilt clang via
    TARGET_KERNEL_CLANG_VERSION/path — unset may pick wrong
    toolchain for 4.9), VENDOR_SECURITY_PATCH 2023-05-01 (old
    SPL vs A17 system may block boot/OTA checks). AB_OTA false,
    AVB false: fine for manual flash.

## Likely first Sengi run, in order

1. Sync: should pass now (groups fixed). Risk: display/common
   remove+re-add syntax, disk >136GB.
2. Soong analysis: QCOM namespace/config missing → CAF modules
   missing; dead HAL names warn (ALLOW_MISSING). Possible hard
   fail on missing deps of present modules.
3. Sepolicy compile: plat_sepolicy_vers 31 / dead context types.
4. VINTF assembly/check.
5. Kernel compile: wakelock.h if branch stale; toolchain pick.
6. Vendor image assembly: size gate 540MiB (HALs-only, likely
   fits; with blobs, watch), fs_config/labels absent.
7. Timeout: sync 20–40m + analysis/build 40–80m vs 120m cap —
   genuinely tight; ccache helps only reruns.

## Pre-run checklist (exact)

- [ ] Push updated lineage-a20s/ + vendor-build BoardConfig to
      bomby-builds/a20s-builds; confirm workflow file in
      .github/workflows/ matches (runner sengi, timeout 120).
- [ ] Verify kernel branch a20s-infinityx-4.9 contains
      include/linux/wakelock.h, SMEM socinfo fix,
      a20s_infinityx_defconfig with PSI + DTB pair names;
      re-bootstrap force if not.
- [ ] Decide QCOM wiring: add BoardConfigQcom include +
      TARGET_ENFORCES_QSSI + soong namespaces, or accept
      CAF-missing first run as a probe.
- [ ] Drop dtboimage from build target; CCACHE_MAXSIZE=20G.
- [ ] Add failure artifact/log upload step to workflow.
- [ ] Decide blob donor URL or accept HALs-only probe run.
- [ ] Confirm Sengi credits ≥ ~500 (one 2h 8vCPU run = 480
      credits at 4/min) before firing.
- [ ] Do NOT rerun blindly after failure: read first error,
      fix locally, then rerun (Alex: credits).

## Fixes applied 2026-12-29 (fix-everything pass, no runs)

- QCOM wiring: TARGET_ENFORCES_QSSI=true + include
  hardware/qcom-caf/common/BoardConfigQcom.mk in BoardConfig;
  PRODUCT_SOONG_NAMESPACES (msm8953, common, device) in device.mk;
  soong_namespace imports in Android.bp.
- Packages: composer@2.1-impl→-passthrough; bluetooth/gnss qti→generic
  @1.0/@2.1-service (verified in interfaces clone); wifi@1.0-service→
  wifi-service (AIDL); usb wahoo→usb@1.3-service.basic; light→
  light-service.lineage; vibrator→vibrator-service.legacy; thermal
  qti→thermal@2.0-service.mock (placeholder); power qti→
  power-service.lineage-libperfmgr; gatekeeper qti→
  gatekeeper@1.0-service.software (placeholder); keymaster qti→
  keymaster@4.0-service. Removed dead: memtrack HIDL x2, media.omx
  service, drm@1.3 clearkey, configstore, dumpstate HIDL.
- VINTF manifest emptied to target-level 5 + sepolicy 31.0 only:
  packaged services ship vintf_fragments, duplicates fail
  assemble_vintf; blob HALs re-add as fragments with donor.
- Sepolicy: configstore/memtrack/capabilityconfigstore hwservice
  lines removed (dead types). plat_sepolicy_vers 31.0 kept
  consistent with VINTF; permissive cmdline remains.
- Kernel: prepare-tree.sh now writes wakelock shim if absent and
  runs apply-smem-fix.py on both cloned/fallback paths; fallback
  port.sh path fixed to kernel-tree/scripts/port.sh; kernel repo
  default org URL. Dead first sed block removed.
- dtboimage dropped from build target (stock dtbo untouched);
  BOARD_DTBOIMG/CACHEIMAGE sizes removed; BOARD_INCLUDE_DTB_IN_BOOTIMG
  false (DTB pair already in Image.gz-dtb); BOARD_BUILD_SYSTEM_ROOT_IMAGE
  removed (deprecated). CCACHE_MAXSIZE 20G.
- Workflow: deps completed (erofs/imagemagick/schedtool/squashfs/xxd/
  python3-protobuf), stale Blacksmith text fixed, failure artifact step.
- Blob warning now explicit: HALs-only = probe, not bootable-usable.

Remaining risks (need run/hardware): CAF module generation under
QSSI/UM_4_9_LEGACY, thermal-mock/gatekeeper-software/keymaster-generic
not hardware-correct, wifi AIDL supplicant wiring, sepolicy compile
vs A17 plat, target-level 5 vs GSI matrix, kernel toolchain pick for
4.9, PRODUCT_SHIPPING_API_LEVEL 28 legacy checks, sync disk/time vs
Sengi 2h, boot.img Samsung signing manual, blobs absent by default.
Validated: bash -n, YAML, XML well-formed.
