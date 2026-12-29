# A20s device tree guard
LOCAL_PATH := $(call my-dir)
ifeq ($(TARGET_DEVICE),a20s)
include $(call all-makefiles-under,$(LOCAL_PATH))
endif
