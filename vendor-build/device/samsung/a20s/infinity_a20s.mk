# Infinity-X product makefile for a20s - ACTUAL compiled vendor build.
# lunch infinity_a20s-userdebug && m vendorimage
# Deliberately does NOT inherit vendor/infinity/config/common_full_phone.mk
# or full_base_telephony: this product exists to build vendor.img only,
# and pulling the full phone app set would blow the Actions disk/RAM
# budget and re-add projects the local manifest trims.
# msm8953 HAL source: hardware/qcom-caf/msm8953 @ lineage-24.0-caf-msm8953
# (see vendor-build/FEASIBILITY.md).
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, device/samsung/a20s/device.mk)
PRODUCT_NAME := infinity_a20s
PRODUCT_DEVICE := a20s
PRODUCT_BRAND := samsung
PRODUCT_MODEL := SM-A207M
PRODUCT_MANUFACTURER := samsung
PRODUCT_GMS_CLIENTID_BASE := android-samsung
PRODUCT_BUILD_PROP_OVERRIDES += \
    PRIVATE_BUILD_DESC="a20sub-user 17 CP2A.260605.016 infinityx-a20s-vendor-compiled release-keys"
BUILD_FINGERPRINT := samsung/a20sub/a20s:17/CP2A.260605.016/infinityx-a20s-vendor-compiled:user/release-keys
