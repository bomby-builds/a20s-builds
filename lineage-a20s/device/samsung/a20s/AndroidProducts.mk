# LineageOS 24.0 overlay AndroidProducts: replaces vendor-build version
# at inject time. infinity_a20s.mk stays available for vendor-only.
PRODUCT_MAKEFILES := \
    $(LOCAL_DIR)/lineage_a20s.mk \
    $(LOCAL_DIR)/infinity_a20s.mk
COMMON_LUNCH_CHOICES := \
    lineage_a20s-cp2a-userdebug \
    lineage_a20s-cp2a-user \
    lineage_a20s-cp2a-eng \
    infinity_a20s-userdebug
