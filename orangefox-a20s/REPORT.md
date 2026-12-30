# OrangeFox R12.1 for Galaxy A20s (SM-A207M) — UNTESTED, NOT YET COMPILED

## Audit: shashankx86/android_device_samsung_a20s @ twrp-11 (9d9f332)
- twrpdtgen-generated omni tree: omni_a20s.mk + vendor/omni, add_lunch_combo only.
  Not fox_12.1-ready (needs twrp_a20s.mk + vendor/twrp/config/common.mk).
- Kernel prebuilt Image.gz-dtb: 4.9.227-perf, gzip whole-file, **no appended DTB**
  (no d00dfeed). Rejected — A20s needs appended DTB pair.
- dtbo.img 91,047B: same payload header as Alex stock dtbo dump (8MiB padded+signed),
  trimmed. Kept.
- No crypto/keymaster/gatekeeper blobs, no TW_INCLUDE_CRYPTO. Stock TWRP also
  cannot decrypt A20s /data. Not faked.
- recovery.fstab: physical partitions, no odm/persist/vbmeta/external_sd. Extended.
- BoardConfig: recovery size omitted, no brightness/download-mode flags. Fixed.
- init.recovery.qcom.rc: panel0-backlight 200, usb configfs, bootdevice symlink. Kept.

## OrangeFox R12.1 requirements (live wiki, 2026-12-30)
- fox_12.1 manifest via gitlab OrangeFox/sync orangefox_sync.sh --branch 12.1,
  >=45GB disk. Separate recovery partition: lunch twrp_a20s-eng && mka adbd recoveryimage.
- FOX_* vars in vendorsetup.sh (not .mk), FOX_BUILD_DEVICE=a20s,
  OF_FORCE_PREBUILT_KERNEL=1, OF_DISABLE_MIUI_SPECIFIC_FEATURES/FOX_VANILLA_BUILD
  (non-MIUI), OF_DEFAULT_KEYMASTER_VERSION set, LZMA for size.
- Output: out/target/product/a20s/OrangeFox-unofficial-a20s.img

## Port made (device/samsung/a20s/)
- twrp_a20s.mk, AndroidProducts lunch choices, device.mk health HAL.
- Kernel: proven fresh 4.9.337 Image.gz + appended sda450/sdm450 DTB pair
  extracted from InfinityX/Heronix boot.img (kernel 12,424,376B,
  sha256 fd7efc50509fca9b4f9e8652e1f254ccf893a18b520450c0e2b1b1f17068fe62,
  DTBs at 11720568/12072472). This kernel booted on A20s.
- dtbo: trimmed stock dtbo (recovery_dtbo in header v1, BOARD_INCLUDE_RECOVERY_DTBO).
- fstab: + /odm(oem) /persist /vbmeta /external_sd /usb_otg. Vendor accounted
  as physical /vendor + /vendor_image; no vendor blobs needed in recovery ramdisk.
  fstab/dtb/dtbo/kernel all explicit above.
- BoardConfig: recovery/boot 67108864, header v1, base 0x80000000, page 2048,
  ramdisk/tags offsets from orig tree, SAR A-only, TW_HAS_DOWNLOAD_MODE,
  brightness 255/200, screen 720x1560, crypto off honestly.
- Signing: scripts/sign-recovery.py = SEANDROIDENFORCE + SignerVer02 512B +
  AVBf footer padded to exactly 64MiB (same as proven A20s boot signing).

## Compile status
NOT compiled yet. Workflow .github/workflows/orangefox-a20s.yml ready for
Sengi (sengi-basic-8-ubuntu-2404): sync fox_12.1, inject tree, lunch, mka
recoveryimage, sign, verify 64MiB/ANDROID!/AVBf, upload artifact.
Needs: push package to bomby-builds/a20s-builds (browser/bootstrap, GITHUB_TOKEN
cannot push workflows) + Alex approval to spend Sengi credits (~45GB sync +
build, est. well under 2h cap). VM compile not used per Alex rule.
Risks: fox_12.1 minimal manifest vs 4.9 kernel/old HALs, health@2.1 availability,
ramdisk size with LZMA, decryption absent, touch/display in recovery unproven
with this kernel (panel ili9881h in kernel, dtbo stock).
Revert: reflash current TWRP recovery.img. Do not flash until compiled+verified.

## Update 2026-12-30: normal tree + /data decrypt attempt (UNTESTED, not compiled)
Alex: "fix data decrypt and make it a normal tree that tree is abnormal".
- Normal fox_12.1 layout: README, twrp.dependencies, sectioned BoardConfig,
  device.mk (health + qcom_decrypt/qcom_decrypt_fbe + 32-bit linker/HIDL),
  twrp_a20s.mk, AndroidProducts, vendorsetup, recovery/root/{init,ueventd,vendor}.
  twrpdtgen omni_a20s.mk/vendor-omni gone from the shipped tree.
- Stock crypto audit (A207M A11 A207MUBS4CWF1, vendor.img + a02q blobs):
  keymaster@4.0-service-qti, gatekeeper@1.0-service-qti, qseecomd,
  vendor.qti.hardware.qseecom@1.0 — all **32-bit ARM**, interpreter
  /system/bin/linker. No 64-bit KM/GK anywhere in vendor lib64.
  No metadata/keydata/keyrefuge partition in GPT; port fstabs carry no
  fileencryption (encryption stripped for ports). Stock Samsung qcom of
  this era = FBE v1 with ICE (encryptable=ice/fileencryption=ice), keys in
  /data/misc/vold, no metadata encryption. So: TW_INCLUDE_CRYPTO=true,
  TW_INCLUDE_CRYPTO_FBE=true, BOARD_USES_QCOM_FBE_DECRYPTION=true,
  TW_USE_FSCRYPT_POLICY=1, TW_FORCE_KEYMASTER_VER/TW_KEYMASTER_VER=4.0,
  BOARD_USES_METADATA_PARTITION=false, TW_INCLUDE_FBE_METADATA_DECRYPT=false.
  PLATFORM_VERSION=11, security patch 2022-03-01 (stock vendor patch) so KM
  key binding is not rejected by a 2099/16.1 spoof.
- Blobs extracted with full DT_NEEDED closure (1.1MB) into
  recovery/root/vendor/{bin,bin/hw,lib,lib/hw}: qseecomd, KM4, GK, qseecom
  service+impl, libqtikeymaster4, libQSEEComAPI, libkeymaster{utils,deviceutils},
  libdrmfs, libdiag, HIDL KM3/4/4.1+GK+qseecom interfaces. System libs
  (libhidlbase/libcrypto/libbase/...) must come from recovery build — 32-bit
  variants are the main compile risk in fox_12.1 arm64 ramdisk.
- init.recovery.qcom.rc: mount persist+apnhlos firmware, start qseecomd on fs,
  keymaster-4-0+gatekeeper-1-0 on listeners registered; ueventd /dev/qseecom
  0660 system:drmrpc, /dev/ion.
- recovery.fstab /data: fileencryption=ice;encryptable=ice.
- Honest limits: decrypt is wired, not proven. Failure modes: 32-bit HALs may
  not run in arm64 recovery ramdisk without 32-bit linker/HIDL; Samsung KM may
  refuse keys under custom recovery (vbmeta/Knox binding); ColorOS/GSI data
  encrypted with different policy will not decrypt with stock flags. Needs
  compile + hardware test on stock-encrypted /data; logcat/recovery.log +
  `getprop ro.crypto.*` from stock would confirm ICE vs aes-256-xts.
