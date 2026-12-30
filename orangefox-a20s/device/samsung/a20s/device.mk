LOCAL_PATH := device/samsung/a20s

# Health HAL (recovery)
PRODUCT_PACKAGES += \
    android.hardware.health@2.1-impl.recovery \
    android.hardware.health@2.1-service

# QCOM FBE decryption (fox_12.1 qcom_decrypt stack)
PRODUCT_PACKAGES += \
    qcom_decrypt \
    qcom_decrypt_fbe

# 32-bit stock crypto HALs need the 32-bit linker/runtime in ramdisk
PRODUCT_PACKAGES += \
    linker \
    libhidlbase \
    libhidlmemory

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/recovery/root/init.recovery.qcom.rc:$(TARGET_COPY_OUT_RECOVERY)/root/init.recovery.qcom.rc

# Crypto props: FBE v1 ICE, no metadata encryption on this device
PRODUCT_PROPERTY_OVERRIDES += \
    ro.crypto.state=encrypted \
    ro.crypto.type=file \
    ro.crypto.volume.filenames_mode=aes-256-cts \
    keystore.keymaster=4.0
