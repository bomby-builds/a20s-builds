#!/usr/bin/env python3
"""Pack A20s boot.img (header v1, no ramdisk/SAR) without mkbootimg.

Params verified against the proven local boot.img (infinityx-a20s/boot.img,
67108864B): header_version=1, page_size=2048, board=SRPSF13B002,
ramdisk_size=0, kernel=gzip Image.gz-dtb, cmdline below, os_version=0.
SEANDROIDENFORCE trailer appended after kernel, image padded to exactly
67108864 bytes (64MiB boot partition). Samsung SignerVer02/AVBf signing
cannot be forged; pair only with the existing proven vbmeta/dtbo set.

Usage: pack-boot.py <Image.gz-dtb|Image.gz|Image> <out boot.img> [cmdline]
"""
import hashlib, struct, sys

PAGE = 2048
BOARD = b"SRPSF13B002"
DEFAULT_CMDLINE = (
    "console=ttyMSM0,115200,n8 androidboot.console=ttyMSM0 "
    "androidboot.hardware=qcom msm_rtb.filter=0x237 ehci-hcd.park=3 "
    "lpm_levels.sleep_disabled=1 androidboot.bootdevice=7824900.sdhci "
    "earlycon=msm_serial_dm,0x78af000 "
    "firmware_class.path=/vendor/firmware_mnt/image "
    "androidboot.usbconfigfs=true androidboot.selinux=permissive"
)
SIZE = 67108864

def align(n, page=PAGE):
    return (n + page - 1) // page * page

def main():
    kernel_path, out_path = sys.argv[1], sys.argv[2]
    cmdline = (sys.argv[3] if len(sys.argv) > 3 else DEFAULT_CMDLINE).encode()
    kernel = open(kernel_path, "rb").read()
    assert len(kernel) > 1024 * 1024, f"kernel too small: {len(kernel)}"
    if kernel[:2] != b"\x1f\x8b":
        print(f"WARN: kernel is not gzip (magic {kernel[:4]!r}); "
              "proven boot.img kernel is Image.gz-dtb")
    # mkbootimg id: sha1(kernel||size_le32||ramdisk||size||second||size)
    import hashlib as _h
    ident = _h.sha1()
    ident.update(kernel); ident.update(struct.pack("<I", len(kernel)))
    ident.update(struct.pack("<I", 0)); ident.update(struct.pack("<I", 0))
    header = struct.pack(
        "<8s10I16s512s32s1024sIQI",
        b"ANDROID!",
        len(kernel), 0x80008000,   # kernel_size, kernel_addr (proven img)
        0, 0,                      # ramdisk_size, ramdisk_addr
        0, 0,                      # second_size, second_addr
        0x81e00000,                # tags_addr (proven img)
        PAGE, 1, 0,                # page_size, header_version, os_version
        BOARD, cmdline, ident.digest() + b"\0" * 12, b"",
        0, 0, 1648,                # recovery_dtbo_size/offset, header_size
    )
    assert len(header) == 1648, len(header)
    img = header + b"\0" * (PAGE - len(header))
    img += kernel + b"\0" * (align(len(kernel)) - len(kernel))
    img += b"SEANDROIDENFORCE"
    assert len(img) <= SIZE, f"boot {len(img)} > 64MiB partition"
    img += b"\0" * (SIZE - len(img))
    open(out_path, "wb").write(img)
    print(f"{out_path}: {len(img)} bytes kernel={len(kernel)} "
          f"sha256={hashlib.sha256(img).hexdigest()}")

if __name__ == "__main__":
    main()
