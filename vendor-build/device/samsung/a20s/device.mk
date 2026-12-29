# A20s device makefile - Infinity-X vendor bring-up.
PRODUCT_SHIPPING_API_LEVEL := 28
PRODUCT_TARGET_VNDK_VERSION := 31
# 720x1560, density 280
PRODUCT_AAPT_CONFIG := normal
PRODUCT_AAPT_PREF_CONFIG := xhdpi
TARGET_SCREEN_WIDTH := 720
TARGET_SCREEN_HEIGHT := 1560
# Rootdir / fstab / init (copies in rootdir/, shipped inside vendor.img)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/fstab.qcom:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.qcom \
    $(LOCAL_PATH)/rootdir/etc/init/init.a20s.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/init.a20s.rc \
    $(LOCAL_PATH)/rootdir/etc/init/init.a20s.usb.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/init.a20s.usb.rc \
    $(LOCAL_PATH)/rootdir/etc/ueventd.qcom.rc:$(TARGET_COPY_OUT_VENDOR)/etc/ueventd.qcom.rc
# ACTUAL compiled HALs (Alex: "i wanted an actual vendor").
# Source: hardware/qcom-caf/msm8953/{audio,display,media}
# @ lineage-24.0-caf-msm8953 (added by local-manifests/a20s-vendor.xml)
# + AOSP/Lineage HAL services in the Infinity-X 17 tree.
# Package names follow xiaomi-msm8953-common lineage-22.2 msm8953.mk;
# Samsung config (mixer/audio policy/sensors) still to be ported from
# stock - compiled != working until on-device iteration.
# 32-bit: audio/camera/cas/widevine/omx HIDL HALs are 32-bit; multilib
# 64_32 in BoardConfig.mk is mandatory, do not make this 64-only.
PRODUCT_PACKAGES += \
    android.hardware.audio@6.0-impl \
    android.hardware.audio.effect@6.0-impl \
    android.hardware.audio.service \
    android.hardware.bluetooth.audio-impl \
    android.hardware.soundtrigger@2.3-impl \
    audio.primary.msm8953 \
    audio.bluetooth.default \
    audio.r_submix.default \
    audio.usb.default \
    sound_trigger.primary.msm8953 \
    android.hardware.camera.provider@2.4-impl \
    android.hardware.camera.provider@2.4-service \
    android.hardware.graphics.allocator@2.0-impl \
    android.hardware.graphics.allocator@2.0-service \
    android.hardware.graphics.composer@2.1-passthrough \
    android.hardware.graphics.composer@2.1-service \
    gralloc.msm8953 \
    hwcomposer.qcom \
    android.hardware.graphics.mapper@2.0-impl \
    libOmxCore \
    android.hardware.bluetooth@1.0-service \
    android.hardware.wifi-service \
    wpa_supplicant \
    hostapd \
    android.hardware.gnss@2.1-service \
    android.hardware.health@2.1-service \
    android.hardware.usb@1.3-service.basic \
    android.hardware.light-service.lineage \
    android.hardware.vibrator-service.legacy \
    android.hardware.thermal@2.0-service.mock \
    android.hardware.power-service.lineage-libperfmgr \
    android.hardware.sensors@1.0-service \
    android.hardware.gatekeeper@1.0-service.software \
    android.hardware.keymaster@4.0-service \
    android.hardware.cas@1.2-service \
    android.hardware.atrace@1.0-service
# Still proprietary blobs (proprietary-files.txt, donor vendor.img):
# QCRIL/RIL/QMI/IMS, camera.msm8953+chromatix, Adreno EGL/Vulkan,
# Widevine L1, QSEECom/TZ, fingerprint HAL, WCNSS/BT firmware, cnss-daemon.
# proprietary-files.txt pruned 2026-12-29 (see proprietary-removed.txt)
# so blob copies cannot overwrite the compiled binaries above.
PRODUCT_PROPERTY_OVERRIDES += \
    ro.sf.lcd_density=280 \
    sys.usb.controller=7000000.dwc3 \
    persist.sys.usb.config=adb
$(call inherit-product-if-exists, vendor/samsung/a20s/a20s-vendor.mk)

# QCOM CAF soong namespaces (LOS24 msm8953 audio/display/media + common)
PRODUCT_SOONG_NAMESPACES += \
    hardware/qcom-caf/msm8953 \
    hardware/qcom-caf/common \
    $(LOCAL_PATH)
# Removed dead LOS24 packages: memtrack HIDL (AIDL apex only), media.omx
# service, drm@1.3 clearkey (blob/AIDL elsewhere), configstore (gone),
# dumpstate HIDL (gone). Thermal mock + gatekeeper software + keymaster
# generic are compile placeholders, NOT hardware-correct - replace with
# qti/blob services when donor blobs land. Wifi AIDL service needs
# supplicant/hostapd AIDL wiring checked on device.
