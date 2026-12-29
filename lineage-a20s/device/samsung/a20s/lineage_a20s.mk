# LineageOS 24.0 (Android 17, cp2a) product for Galaxy A20s (SM-A207M).
# lunch lineage_a20s-cp2a-userdebug   (24.0 release config is cp2a;
# some envsetup versions also accept: lunch lineage_a20s cp2a userdebug)
# m bacon. No GApps (vanilla Lineage; Alex can flash GApps separately).
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)
$(call inherit-product, device/samsung/a20s/device.mk)

# 720x1560 panel, 3GB RAM.
TARGET_BOOT_ANIMATION_RES := 720
TARGET_SCREEN_WIDTH := 720
TARGET_SCREEN_HEIGHT := 1560

# Inherit some common LineageOS stuff.
$(call inherit-product, vendor/lineage/config/common_full_phone.mk)

PRODUCT_NAME := lineage_a20s
PRODUCT_DEVICE := a20s
PRODUCT_BRAND := samsung
PRODUCT_MODEL := SM-A207M
PRODUCT_MANUFACTURER := samsung
PRODUCT_GMS_CLIENTID_BASE := android-samsung
PRODUCT_BUILD_PROP_OVERRIDES += \
    PRIVATE_BUILD_DESC="a20sub-user 17 CP2A.260605.008 lineage-a20s release-keys"
BUILD_FINGERPRINT := samsung/a20sub/a20s:17/CP2A.260605.008/lineage-a20s:user/release-keys
