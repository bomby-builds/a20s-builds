# OrangeFox R12.1 (fox_12.1) - A20s A-only, separate recovery
export FOX_BUILD_DEVICE=a20s
export TARGET_DEVICE_ALT="a20s,a20sxx"
export OF_MAINTAINER="Bomby"
export FOX_MAINTAINER_PATCH_VERSION=1
export FOX_BUILD_TYPE="Unofficial"
export OF_DISABLE_MIUI_SPECIFIC_FEATURES=1
export FOX_VANILLA_BUILD=1
export OF_FORCE_PREBUILT_KERNEL=1
export OF_USE_LZMA_COMPRESSION=1
export OF_DEFAULT_KEYMASTER_VERSION=4.0
export OF_DONT_PATCH_ENCRYPTED_DEVICE=1
export OF_KEEP_FORCED_ENCRYPTION=1
export FOX_RECOVERY_INSTALL_PARTITION="/dev/block/bootdevice/by-name/recovery"
export FOX_RECOVERY_SYSTEM_PARTITION="/dev/block/bootdevice/by-name/system"
export FOX_RECOVERY_VENDOR_PARTITION="/dev/block/bootdevice/by-name/vendor"
export FOX_RECOVERY_BOOT_PARTITION="/dev/block/bootdevice/by-name/boot"
# Lunch combos are declared via COMMON_LUNCH_CHOICES in AndroidProducts.mk
