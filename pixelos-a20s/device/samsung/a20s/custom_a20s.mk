# PixelOS 17 QPR2 product for Galaxy A20s (SM-A207M).
# Convention verified 2026-12-29 from PixelOS building guide:
#   lunch custom_a20s-cp4a-userdebug   (or: breakfast a20s userdebug)
#   m pixelos
# Common config is vendor/custom/... on seventeen-qpr2
# (vendor/aosp/... was the pre-17 PixelOS path - do not use it).
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)
$(call inherit-product, device/samsung/a20s/device.mk)

# PixelOS flags must be set BEFORE inheriting common config.
# 720x1560 panel: 720 boot animation, no live wallpapers / recorder
# (3GB RAM, 6300MiB system + 56MiB product - GApps space is the fight).
TARGET_BOOT_ANIMATION_RES := 720
TARGET_GAPPS_ARCH := arm64
TARGET_INCLUDE_LIVE_WALLPAPERS := false
TARGET_SUPPORTS_GOOGLE_RECORDER := false
TARGET_SUPPORTS_CALL_RECORDING := false
TARGET_FACE_UNLOCK_SUPPORTED := false

# Inherit some common PixelOS stuff.
$(call inherit-product, vendor/custom/config/common_full_phone.mk)

PRODUCT_NAME := custom_a20s
PRODUCT_DEVICE := a20s
PRODUCT_BRAND := samsung
PRODUCT_MODEL := SM-A207M
PRODUCT_MANUFACTURER := samsung
PRODUCT_GMS_CLIENTID_BASE := android-samsung
PRODUCT_BUILD_PROP_OVERRIDES += \
    PRIVATE_BUILD_DESC="a20sub-user 17 CP4A.261205.008 pixelos-a20s release-keys"
BUILD_FINGERPRINT := samsung/a20sub/a20s:17/CP4A.261205.008/pixelos-a20s:user/release-keys
