# LineageOS 24.0 for Galaxy A20s (SM-A207M) - build package

Alex chose Lineage (boot chance over design), then lineage-24.0
(Android 17) over 22.2. Read AUDIT-24.md first: run #1 will likely
need Soong/HAL iteration. Nothing pushed/compiled here.

- Manifest: LineageOS/android.git -b lineage-24.0 --git-lfs
- Lunch: lineage_a20s-cp2a-userdebug (cp2a = 24.0 release config)
- Build: m bacon (fallback otapackage), vanilla, no GApps
- Common: vendor/lineage/config/common_full_phone.mk
- CAF HALs: hardware/qcom-caf/msm8953 @ lineage-24.0-caf-msm8953
- Runner: blacksmith-16vcpu-ubuntu-2404 (org repo + Blacksmith app)
- Kernel: workflow inputs repo/branch, default
  bomby-muse/android_kernel_samsung_a20s @ a20s-infinityx-4.9
  (update after org transfer; FP3+Samsung+port.sh fallback)
- Push layout: lineage-a20s/ -> repo root, workflow ->
  .github/workflows/ (web-UI move, token cannot push workflows).
  Requires vendor-build/device + a20s-kernel/port.sh in same repo.
- Audit fixes applied: VNDK/sepolicy-vers patch at inject,
  CONFIG_PSI seed, ALLOW_MISSING_DEPENDENCIES first run,
  partition fit gates 6300/540/56 MiB, sha256sums, Release publish.
