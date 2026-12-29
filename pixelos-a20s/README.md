# PixelOS 17 QPR2 for Galaxy A20s (SM-A207M) - build package

Alex: "create an org, get that 16vcpu and compile pixelos already".
This is the package; org creation / repo transfer / Blacksmith install
and pushing are parent-agent browser steps. Nothing pushed/compiled here.

## Verified PixelOS facts (2026-12-29)
- Manifest: https://github.com/PixelOS-AOSP/android_manifest.git
  branch `seventeen-qpr2`, `--git-lfs`, android-17.0.0_r2, SPL 2026-12-05.
- Build: `lunch custom_a20s-cp4a-userdebug` (or `breakfast a20s userdebug`),
  `m pixelos -j$(nproc --all)`. Zip: out/target/product/a20s/PixelOS_*.zip.
  NOTE: product is `custom_a20s`, NOT `pixelos_a20s` - that is the
  seventeen-qpr2 convention (custom_<codename>-cp4a-<type>).
- Common config: `vendor/custom/config/common_full_phone.mk`.
  `vendor/aosp/config/...` was pre-17 PixelOS; do not use it.
  prepare-tree.sh hard-checks the vendor/custom path after sync.
- QPR2 gotchas from PixelOS guide: gnu++23, stricter Soong variants
  (missing variant for vendor modules), lmkd needs CONFIG_PSI or
  black screen, older kernels may need BPF backports (4.9!),
  Siso default + ccache/GOMEMLIMIT tuning for 64GB runners.

## Layout / push plan (org repo, e.g. <org>/a20s-builds)
- `pixelos-a20s/` -> repo root `pixelos-a20s/` (this folder)
- `.github/workflows/pixelos-a20s.yml` -> repo `.github/workflows/`
  (GITHUB_TOKEN cannot push workflow files; move via web UI as before)
- Requires existing `vendor-build/device/samsung/a20s` (device base)
  and `a20s-kernel/port.sh` (kernel fallback) in same repo.
- Blacksmith app installed on the ORG; runs-on
  `blacksmith-16vcpu-ubuntu-2404` (16c/64GB/750GB).
  Free: 3000 2vCPU-min/mo ~= 375 min at 16vCPU. One full build
  attempt may eat most of a month's free minutes - ccache matters.

## Device adaptation
- `device/samsung/a20s/custom_a20s.mk` + AndroidProducts overlay,
  copied over vendor-build device tree at inject time.
- Flags before common inherit: 720 bootanim, arm64 GApps, live
  wallpapers/recorder/call-recording/face-unlock OFF (3GB RAM, size).
- BoardConfig/device.mk unchanged from vendor build: multilib 64_32,
  VNDK31/target-level 5, sepolicy 31.0 placeholder, permissive,
  A-only SAR, system 6606028800 / vendor 566231040 / product 58720256,
  kernel kernel/samsung/a20s + a20s_infinityx_defconfig, DTB pair.
- Kernel: workflow inputs repo/branch (default
  bomby-muse/android_kernel_samsung_a20s @ a20s-infinityx-4.9;
  update URL after org transfer). Fallback: FP3 lineage-22.2 +
  GalaxyA20s Samsung + a20s-kernel/port.sh (wakelock shim included)
  + seeded defconfig with CONFIG_PSI=y. SMEM fix is in port/bootstrap
  path - verify present in fallback (port.sh alone may not apply it;
  check drivers/soc/qcom/socinfo.c return after SMEM_ID_VENDOR2 log).

## Risks (first run will be iterative)
1. **Product partition 56MiB**: PixelOS GApps/product apps will almost
   certainly overflow product.img. Likely fixes: repartition bigger
   product/system, or product-in-system config, or trim GApps.
   build-pixelos.sh prints OK/OVERFLOW per image; it does not hide it.
2. **System 6300MiB**: PixelOS+GApps system+system_ext is big;
   may need trimming/repartition. Same gate prints sizes.
3. **HIDL on A17**: audio/camera/cas/widevine/omx 32-bit HIDL,
   VNDK31 snapshot may be absent in QPR2 tree, hwservicemanager/FCM
   retention per-HAL must-test. Compiled != booting.
4. **Sepolicy placeholder + permissive cmdline**: not enforcing-ready.
5. **Kernel 4.9**: PSI (lmkd), BPF backports, gnu++23 HAL fixes,
   AW87329 amp missing, boot.img Samsung trailer signing is a manual
   packaging step (zip boot.img is NOT directly flashable as-is).
6. **Blobs**: HALs-only first run without donor vendor.img URL =
   no RIL/camera/GPU/Widevine/fingerprint. Supply blob URL for real use.
7. **Blacksmith minutes**: sync+build at 16vCPU; if it runs >375min
   free tier exhausts (no card = stops, not bills). Consider 8vCPU
   for iteration, 16vCPU for full builds.
