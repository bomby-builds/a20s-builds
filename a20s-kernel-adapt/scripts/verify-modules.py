#!/usr/bin/env python3
"""Second CRC gate on top of audit-all-ko-crc.py:
- vermagic of every .ko starts with the kernel release string
- module_layout CRC identical in every .ko AND == Module.symvers
- no blanked __versions names (empty-name entries = v0.5 hang trick)
Usage: verify-modules.py modules_dir Module.symvers kernelrelease [--report-only]
"""
import glob, os, struct, subprocess, sys
mods, symvers, release = sys.argv[1], sys.argv[2], sys.argv[3]
report_only = "--report-only" in sys.argv
sym = {}
for line in open(symvers):
    p = line.split()
    if len(p) >= 2:
        try: sym[p[1]] = int(p[0], 16)
        except ValueError: pass
def versions(path):
    data = open(path, "rb").read(); out = {}; blank = 0
    e_shoff = struct.unpack("<Q", data[0x28:0x30])[0]
    e_shentsize, e_shnum, e_shstrndx = struct.unpack("<HHH", data[0x3a:0x40])
    secs = []
    for i in range(e_shnum):
        off = e_shoff + i * e_shentsize
        name = struct.unpack("<I", data[off:off+4])[0]
        offset, size = struct.unpack("<QQ", data[off+24:off+40])
        secs.append([name, offset, size])
    shstr = secs[e_shstrndx][1]
    for name, offset, size in secs:
        end = data.index(b"\0", shstr + name)
        if data[shstr+name:end].decode() == "__versions":
            for i in range(offset, offset + size - 63, 64):
                crc = struct.unpack("<Q", data[i:i+8])[0] & 0xffffffff
                s = data[i+8:i+64].split(b"\0")[0].decode()
                if s: out[s] = crc
                elif crc: blank += 1
    return out, blank
bad = 0; layouts = set()
for f in sorted(glob.glob(os.path.join(mods, "*.ko"))):
    v, blank = versions(f)
    layouts.add(v.get("module_layout"))
    try:
        info = subprocess.check_output(["modinfo", "-F", "vermagic", f],
                                       text=True, errors="ignore").strip()
    except Exception:
        info = ""
    ok = info.startswith(release) and blank == 0
    print(f"{os.path.basename(f)}: vermagic={info!r} module_layout={v.get('module_layout',0):08x} blank_versions={blank} {'OK' if ok else 'BAD'}")
    if not ok: bad += 1
print(f"module_layout set={[f'{x:08x}' if x is not None else None for x in layouts]} symvers={sym.get('module_layout',0):08x} release={release}")
if len(layouts) != 1 or layouts != {sym.get("module_layout")}:
    print("BLOCKER: module_layout not uniform / != Module.symvers"); bad += 1
if bad and not report_only: sys.exit(1)
print("verify-modules:", "REPORT-ONLY (failures above)" if bad else "OK")
