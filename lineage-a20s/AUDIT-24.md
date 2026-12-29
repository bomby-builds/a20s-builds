# Audit vs LineageOS 24.0 / Android 17 (2026-12-29)

Alex chose lineage-24.0 over 22.2. Trees audited: vendor-build device
tree, kernel-tree package + port.sh, HAL/vendor assumptions.
Verdict up front: **it will probably not build clean on run #1.**
Expect Soong/HAL iteration. Boot chance is real but unproven: A17 on
4.9 kernel is precedented (Pixel 3a LOS24 boots, SELinux enforcing),
but that tree had years of device work; ours is a first compile.
22.2 would have been safer (FP3 official, HIDL/VNDK era matches);
24.0 trades safety for currency. Fixes below are applied in package.

## Blockers ranked

1. **HIDL HAL package names vs A17 tree (likely first failure).**
   device.mk requests HIDL services (audio@6.0, camera.provider@2.4,
   allocator@2.0, composer@2.1, wifi@1.0, gnss@2.1-qti, health@2.1,
   usb@1.1.wahoo, thermal@2.0.qti, sensors@1.0, gatekeeper/keymaster
   qti, drm@1.3.clearkey, cas@1.2, configstore@1.1, dumpstate@1.1,
   atrace@1.0, bluetooth@1.0-qti, media.omx@1.0). HIDL is deprecated
   since A13, frozen not removed: A17 still ships hwservicemanager +
   frozen .hal interfaces, but LOS24 dropped several HIDL HALs
   (Pixel 3a port notes) and framework compat matrix starts level 7.
   Some names above will simply not exist -> Soong missing-module
   errors. Mitigation in package: ALLOW_MISSING_DEPENDENCIES=true
   first run (build proceeds, missing HALs absent - boot may fail),
   then fix names from the error list. No blind renames applied:
   guessing AIDL names without the tree is how we got here.
2. **VNDK31 assumptions invalid in full A17 build (FIXED).**
   VNDK deprecated since A15, no VNDK APEX for new builds, build
   forces BOARD_VNDK_VERSION empty/current. Device tree had
   BOARD_VNDK_VERSION=31 + PRODUCT_TARGET_VNDK_VERSION=31 +
   BOARD_SEPOLICY_VERS=31.0 (GSI-vendor era). prepare-tree.sh now
   patches injected copy to `current` / drops sepolicy vers.
   prebuilts/vndk/v31 snapshot presence is moot for full build;
   vendor libs link current system libs - blob DT_NEEDED closure
   (stock A11 blobs vs A17 libs) is the real risk, untestable here.
   VINTF manifest target-level 5 kept (HIDL HALs); LOS24 framework
   matrix level 7+ may refuse/ignore - permissive + ALLOW_MISSING
   first, check vintf errors in log.
3. **Sepolicy placeholder.** vendor_sepolicy.cil has no real rules,
   plat_sepolicy_vers from GSI era, cmdline permissive. A17 policy
   version mismatch can fail build (neverallow/context compile) or
   boot. Package keeps permissive; if policy compile fails, first
   fix is regenerating contexts / dropping plat_sepolicy_vers.txt.
   Never enforcing-ready as-is.
4. **Kernel 4.9 vs A17 requirements.** PSI: lmkd needs CONFIG_PSI
   (black screen without) - fragment lacked it; prepare-tree now
   seeds CONFIG_PSI=y into defconfig. BPF: A17 assumes >=5.10 in
   places (netd/BPF programs, memfd, landlock etc.) - expect
   degraded networking/BPF failures, possible boot blockers.
   CGROUP_PIDS/DEVTMPFS present. AW87329 amp still missing
   (speaker dead), SMB1355/Type-C gaps. DTB pair + SMEM fix +
   wakelock shim present in port.sh/bootstrap. Stock clocks.
   Kernel branch a20s-infinityx-4.9 may not exist yet (bootstrap
   pending) - fallback FP3+Samsung+port in prepare-tree.
5. **qcom-caf msm8953 lineage-24.0: EXISTS** (verified in
   FEASIBILITY.md 2026-12-29, audio/display/media branches
   lineage-24.0-caf-msm8953). Local manifest adds them; LOS24
   manifest may already include caf projects at other paths -
   duplicate project/path errors possible on sync, fix by removing
   local entries if soong/repo complains.
6. **Lunch/common config (verified).** 24.0 = cp2a release:
   `lunch lineage_a20s-cp2a-userdebug` (space form also seen).
   Common: vendor/lineage/config/common_full_phone.mk.
   Manifest: LineageOS/android.git -b lineage-24.0 --git-lfs.
   No official LOS24 nightlies yet at audit time - pre-release
   churn expected. Tree size ~266GB full; shallow+trimmed on
   750GB Blacksmith disk is fine. Soong analysis needs the 64GB.
7. **Partition sizes.** No GApps: system 6300MiB should fit vanilla
   LOS24 (PixelOS GApps risk gone), product 56MiB still tight for
   product apps - build script prints OK/OVERFLOW gates, does not
   hide. Vendor 540MiB: compiled HALs + 1816 blobs, watch gate.
   Boot 64MiB + Samsung trailer signing manual after build.
8. **Blobs.** Without blob_vendor_img_url: HALs-only, no
   RIL/camera/GPU/Widevine/fingerprint - will not fully boot.
   With donor: A11 blobs vs A17 libs closure risk (see #2).
   soundtrigger compiled 2.3 vs blob 2.1 conflict still open.
   ueventd minimal (vs stock 381 rules), no fs_config, charger rc
   service names unverified - runtime bites, not build blockers.

## Likely first failures, in order
Soong missing HIDL modules -> sepolicy compile/context errors ->
caf duplicate projects -> product.img overflow -> kernel BPF/PSI
runtime. Each is fixable from logs; budget Blacksmith minutes:
~375min/mo free at 16vCPU, sync+first build may eat most of it.
Consider 8vCPU for iteration runs once ccache is warm.
