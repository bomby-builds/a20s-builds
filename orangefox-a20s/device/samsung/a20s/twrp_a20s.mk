$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/base.mk)
$(call inherit-product, device/samsung/a20s/device.mk)
$(call inherit-product, vendor/twrp/config/common.mk)
PRODUCT_DEVICE := a20s
PRODUCT_NAME := twrp_a20s
PRODUCT_BRAND := samsung
PRODUCT_MODEL := Galaxy A20s
PRODUCT_MANUFACTURER := samsung
