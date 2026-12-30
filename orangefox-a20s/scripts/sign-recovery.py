#!/usr/bin/env python3
"""Samsung A20s boot signing: SEANDROIDENFORCE + SignerVer02(512) + AVBf footer.
Format verified: LineageOS gtowifi mkbootimg.mk (SEANDROIDENFORCE, SignerVer02
512B struct) + GalaxyA20s fix-bootable-image (AVB footer at partition end
with image size). Usage: sign-boot.py boot.img [partition_size=67108864]
Idempotent-ish: strips existing trailer if present."""
import struct, sys, pathlib
p = pathlib.Path(sys.argv[1]); part = int(sys.argv[2]) if len(sys.argv) > 2 else 67108864
data = p.read_bytes()
# strip existing AVB footer padding / trailer
if len(data) >= 64 and data[-64:-60] == b'AVBf':
    orig = struct.unpack('>Q', data[-64+12:-64+20])[0]
    if 0 < orig < len(data): data = data[:orig]
for magic in (b'SEANDROIDENFORCE',):
    i = data.rfind(magic)
    if i > 0 and len(data) - i == 528: data = data[:i]
signed = data + b'SEANDROIDENFORCE' + b'SignerVer02' + b'\x00' * (512 - 11)
if len(signed) + 64 > part: sys.exit(f'boot too large {len(signed)} > {part}')
footer = struct.pack('>4sIIQQQ', b'AVBf', 1, 0, len(signed), 0, 0) + b'\x00' * 28
assert len(footer) == 64
out = signed + b'\x00' * (part - len(signed) - 64) + footer
p.write_bytes(out)
print(f'signed {p}: payload={len(signed)} total={len(out)} SEANDROIDENFORCE+SignerVer02+AVBf')
