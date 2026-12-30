# OrangeFox R12.1 device tree — Samsung Galaxy A20s (a20s)
SM-A207M/F/0, SDM450/MSM8953, A-only SAR, separate recovery (64MiB), header v1.
Normal fox_12.1 tree (twrp_a20s.mk + vendor/twrp), not twrpdtgen/omni.
Build: lunch twrp_a20s-eng && mka adbd recoveryimage (see ../../REPORT.md)
Decryption: FBE-ICE attempt with stock 32-bit KM4.0/gatekeeper/qseecom blobs
in recovery/root/vendor. No metadata partition on this device. UNTESTED.
