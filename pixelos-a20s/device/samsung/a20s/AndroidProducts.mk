# PixelOS overlay AndroidProducts: replaces vendor-build version at
# inject time (prepare-tree.sh copies pixelos-a20s/device over the
# vendor-build device tree). infinity_a20s.mk stays available.
PRODUCT_MAKEFILES := \
    $(LOCAL_DIR)/custom_a20s.mk \
    $(LOCAL_DIR)/infinity_a20s.mk
COMMON_LUNCH_CHOICES := \
    custom_a20s-cp4a-userdebug \
    custom_a20s-cp4a-user \
    infinity_a20s-userdebug
