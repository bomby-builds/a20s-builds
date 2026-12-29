# Infinity-X A20s ACTUAL compiled vendor — feasibility (2026-12-29)

Alex: "i wanted an actual vendor". Previous v0.1/v0.2 vendor was assembled
from stock blobs, not compiled. This package is the route to a vendor.img
whose HALs/services are compiled from source on GitHub Actions
(bomby-muse/a20s-builds), blobs only where closed-source is unavoidable.
NOT pushed, NOT compiled yet. First run will be iterative.

## Verdict

- Full Infinity-X 17 sync + full ROM build on a standard GitHub-hosted
  runner: **NO** (disk/RAM/time).
- Infinity-X 17 shallow + trimmed sync, `lunch infinity_a20s-userdebug`,
  `m vendorimage` only, on a **public** repo runner: **borderline YES**,
  with disk cleanup + swap + aggressive remove-project trimming.
  Binding constraints are RAM (16 GB) and the 6 h job cap, not disk.
- Fallback if Soong analysis OOMs / sync too big: same device tree in a
  LineageOS 22.2 (Android 15) tree, where msm8953-common/FP3 are proven,
  then package the vendor for the Infinity-X GSI. HAL source is the same
  CAF code either way; Infinity-X 17 adds no msm8953 HAL source of its own.

## Infinity-X source facts (verified 2026-12-29)

- Manifest: https://github.com/ProjectInfinity-X/manifest, branch **`17`**
  = Android 17 (4.x line). default.xml: AOSP remote pinned
  `refs/tags/android-17.0.0_r1`, default revision `refs/heads/lineage-24.0`,
  1067 projects in default.xml alone, plus snippets/infinity.xml +
  snippets/lineage.xml. vendor/infinity, build/make, build/soong, art,
  bionic, frameworks/* are Infinity-X forks; most of the tree is
  LineageOS/AOSP.
- Documented init (project GSI guide, branch swapped 15 -> 17):
  `repo init --depth=1 --no-repo-verify --git-lfs -u
  https://github.com/ProjectInfinity-X/manifest -b 17
  -g default,-mips,-darwin,-notdefault`
  then `repo sync -c --no-clone-bundle --no-tags --optimized-fetch
  --prune --force-sync`.
- No Infinity-X-published sync size / RAM requirement found. Upstream:
  AOSP guidance 400 GB free (250 GB checkout + 150 GB build), 64 GB RAM
  (https://source.android.com/docs/setup/start); LineageOS 21+ wiki:
  400 GB / 64 GB. Shallow+trimmed modern trees land far below that, but
  nobody publishes a reliable minimal-manifest number — treat 65-90 GB
  sync as a planning estimate, not a promise.
- GSI product `infinity_gsi-userdebug` + `m systemimage` is documented;
  device product `infinity_<device>-userdebug` is the standard pattern
  (our local AndroidProducts.mk already declares infinity_a20s).
- `m vendorimage` / `m <module>` are standard targets, BUT Soong still
  analyses the whole synced tree first: HAL-only saves compile time and
  out/ size, not most of the checkout or analysis RAM (one A17 full-tree
  measurement: soong_build analysis peak ~42.6 GiB — anecdote, but the
  direction is real). Trimming projects is what actually helps.

## GitHub-hosted runner limits (public repo = bomby-muse/a20s-builds)

- ubuntu-latest/22.04/24.04 public: **4 vCPU, 16 GB RAM**, documented
  14 GB SSD guaranteed, but measured ~90-95 GB free on the 150 GB disk
  (Nov 2026 measurements; not guaranteed — workflow gates on `df -h`).
  Private repos get 2 vCPU/8 GB/~14 GB free: do NOT make the repo private.
- Job limit **6 h**. Artifact quota on Free account: 500 MB total —
  publish vendor.img via **GitHub Release**, not upload-artifact
  (workflow does this; small logs can be artifacts).
- Actions cache: 10 GB/repo — ccache capped at 8 GB compressed if used.
- free-disk-space action reclaims up to ~31-36 GB (Android SDK, .NET,
  Haskell, toolcache, docker images) -> ~120 GB usable planning figure.
- Larger runners: org Team/Enterprise only, billed even public;
  16c/64 GB/600 GB = $0.042/min (~$15/6 h job) is the meaningful step up
  if Alex ever wants it. Not available to a personal Free account.
- Swapfile 12-16 GB (costs disk, prevents Soong OOM-kill; thrashing is
  slow but survivable at low -j).

## msm8953 HAL source reality

- CAF audio/display/media are still maintained in LineageOS manifests:
  hardware/qcom-caf/msm8953/{audio,display,media} ->
  LineageOS/android_hardware_qcom_{audio,display,media}, branches
  lineage-22.2/23.0/23.2/**24.0**-caf-msm8953 all verified present
  2026-12-29 (HTTP 200). lineage-24.0 matches Infinity-X 17's default
  revision — this is the key enabler: the HAL source can live in the
  Infinity-X 17 tree.
- xiaomi-msm8953-devs/android_device_xiaomi_msm8953-common has
  lineage-21 and lineage-22.2 branches; its msm8953.mk is the reference
  package list (audio@6.0-impl/service, audio.primary.msm8953,
  camera.provider@2.4, allocator@2.0, composer@2.1 + hwcomposer.qcom,
  gralloc.msm8953, memtrack, drm clearkey, gnss@2.0-qti, health qti...).
  FP3 (SDM632, same family) is official LineageOS 22.2 / Android 15.
- No maintained A20s device tree exists upstream (recovery trees only).
  Our device/samsung/a20s (in this package) is the tree; Samsung-specific
  config (audio policy/mixer, sensors, fingerprint, panel) must come
  from stock, not Xiaomi common.
- HIDL on Android 17 system: deprecated since A13, not removed; needs
  hwservicemanager + libhidl + legacy VNDK APEX in the GSI/system and
  FCM entries for the old versions. TrebleDroid A15 GSI precedent exists
  (A20s wiki page: permissive/modified sepolicy). A16/17 HIDL client
  retention per-HAL is **must-test**, especially audio/camera/radio/
  sensors/graphics. Keep VINTF target-level 5 / VNDK 31 honest; raising
  it forces AIDL HALs the blobs don't provide.
- VNDK note: stock A20s (A11) is VNDK30-era; our vendor declares 31
  (A12) matching the vendor-copied interface libs. In an A17 tree,
  BOARD_VNDK_VERSION := 31 requires the v31 snapshot under
  prebuilts/vndk — workflow checks and warns; if absent, options are
  vendor-copy interface libs (as v0.2 did) or build in lineage-22.2 tree.
  Do NOT copy xiaomi-common's `BOARD_VNDK_VERSION := current`.

## Compiled vs blob split (the honest list)

Compiled from source in this build:
- CAF audio: audio.primary.msm8953, audio@6.0-impl/effect, soundtrigger
- CAF display: gralloc.msm8953, hwcomposer.qcom, allocator@2.0,
  composer@2.1, memtrack
- CAF media/OMX core+components, media.omx@1.0 service
- camera.provider@2.4 legacy wrapper, bluetooth@1.0 HCI service,
  wifi@1.0 service + wpa_supplicant/hostapd, usb@1.1, health, light,
  vibrator, thermal (QTI source), power (libperfmgr/QTI), sensors
  multihal, gatekeeper/keymaster wrappers, drm clearkey, cas wrapper,
  gnss wrapper, configstore, dumpstate, atrace, renderscript stub
- init/rootdir/fstab/sepolicy/VINTF/props from our device tree

Unavoidably proprietary (from stock donor, proprietary-files.txt):
- QCRIL/RIL + QMI/IMS/netmgr, modem firmware
- camera.msm8953 core, mm-qcamera-daemon, chromatix/sensor/actuator libs
- Adreno EGL/GLES/Vulkan/OpenCL + GPU firmware (Freedreno = different stack)
- Widevine L1, QSEECom/TZ applets, keymaster/gatekeeper TZ side
- fingerprint HAL + algorithm, Samsung sensor/NFC/charging libs
- WCNSS/BT firmware+NV, cnss-daemon, ADSP/Venus firmware, ACDB calibration

Blob donor: workflow input `blob_vendor_img_url` — a vendor.img (e.g.
our v0.2 vendor or stock) to extract proprietary-files.txt entries from.
Without it the build produces a HALs-only vendor that will not boot
fully (no RIL/camera/GPU). Blobs are NOT committed to the repo.

## Chosen route (what the workflow does)

1. Public runner, free-disk-space, 16 GB swap, df gate.
2. repo init Infinity-X 17 depth=1, groups default,-mips,-darwin,
   -notdefault,-cts,-vts; local manifest (local-manifests/a20s-vendor.xml)
   removes cts/test/google/goldfish/car/chromium-prebuilt projects and
   adds qcom-caf msm8953 audio/display/media @ lineage-24.0-caf-msm8953.
3. Inject device/samsung/a20s from this repo (vendor-build/device/).
4. Optional blob extraction from donor vendor.img -> vendor/samsung/a20s.
5. lunch infinity_a20s-userdebug; m vendorimage -j4 (ALLOW_MISSING_
   DEPENDENCIES=true first runs, then tighten).
6. Verify: vendor.img <= 540 MiB, file_contexts/xattrs present, HAL
   binaries are freshly built (timestamps), DT_NEEDED closure report.
7. Publish vendor.img + build log to a GitHub Release (not artifact).

## Risks / first-run expectations

- Sync may still exceed disk or take >2 h of the 6 h budget; trimming
  list will need iteration (soong errors name the missing project).
- Soong analysis on 16 GB RAM + swap: slow, possible OOM; fallback is
  lineage-22.2 tree (smaller, proven msm8953) or paid larger runner.
- CAF lineage-24.0-caf-msm8953 in an A17 tree is unproven for Samsung
  kernel interfaces (audio/display kernel headers, AW87329 amp still
  missing in kernel — speaker may stay dead regardless of HAL source).
- Compiled HALs != working HALs: Samsung audio routing/mixer, sensor
  config, fingerprint, panel timings all need on-device iteration.
- Sepolicy in device tree is placeholder-grade: permissive only.
- UNTESTED until Alex flashes it with an Infinity-X 64_32 GSI.

## Files in this package

- .github/workflows/infinityx-a20s-vendor.yml — the Actions workflow
- local-manifests/a20s-vendor.xml — remove/add projects
- scripts/prepare-tree.sh — sync + inject device tree + blobs
- scripts/build-vendor.sh — lunch + m vendorimage + verify
- device/samsung/a20s/ — device tree (compiled-HAL package list)
- FEASIBILITY.md — this file

Push layout for bomby-muse/a20s-builds: workflow to
.github/workflows/, the rest under vendor-build/ (workflow paths assume
that). Do not push blobs.
