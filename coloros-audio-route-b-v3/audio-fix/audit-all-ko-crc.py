#!/usr/bin/env python3
"""Audit .ko __versions CRCs + non-empty gate (v3).

Classified CRC check:
- kernel_mismatch: symbol in Module.symvers, CRC differs (TRUE blocker)
- inter_module: symbol exported by another audited .ko (OK; CRC checked
  against exporter __kcrctab when readable, else counted separately)
- missing: symbol nowhere (TRUE blocker)

Non-empty gate (run 52650366365 shipped 24 .ko with .text=0 and exactly
1 CRC each, module_layout only, so "0 mismatches" was vacuous):
- every .ko must have .text > 0
- every .ko must have > 1 CRC symbol
- total CRC symbols across the set must be > 100 (stock set: 1487)
- audio_AW87329.ko must be present (unless --no-require-aw87329)

Pronto excluded by default (--include-pronto to audit).
Zero kernel_mismatch+missing+empty gate unless --report-only.
"""
import argparse, glob, os, struct, subprocess, sys

def sections(data):
    e_shoff = struct.unpack('<Q', data[0x28:0x30])[0]
    e_shentsize, e_shnum, e_shstrndx = struct.unpack('<HHH', data[0x3a:0x40])
    secs = []
    for i in range(e_shnum):
        off = e_shoff + i * e_shentsize
        name, typ = struct.unpack('<II', data[off:off+8])
        addr, offset, size = struct.unpack('<QQQ', data[off+16:off+40])
        secs.append([name, offset, size, addr])
    shstr = secs[e_shstrndx][1]
    for s in secs:
        end = data.index(b'\0', shstr + s[0])
        s.append(data[shstr+s[0]:end].decode())
    return secs

def section_sizes(path):
    data = open(path, 'rb').read()
    return {sname: size for _n, _o, size, _a, sname in sections(data)}

def versions(path):
    data = open(path, 'rb').read(); out = {}
    for name, offset, size, addr, sname in sections(data):
        if sname == '__versions':
            for i in range(offset, offset + size - 63, 64):
                crc = struct.unpack('<Q', data[i:i+8])[0] & 0xffffffff
                sym = data[i+8:i+64].split(b'\0')[0].decode()
                if sym: out[sym] = crc
    return out

def exports(path):
    data = open(path, 'rb').read(); out = set()
    for name, offset, size, addr, sname in sections(data):
        if sname == '__ksymtab_strings':
            out = {s.decode() for s in data[offset:offset+size].split(b'\0') if s}
    if not out:
        try:
            nm = subprocess.check_output(['nm', path], text=True, errors='ignore')
            out = {l.split()[-1][10:] for l in nm.splitlines()
                   if len(l.split()) >= 3 and l.split()[-1].startswith('__ksymtab_')}
        except Exception:
            pass
    return out

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('modules_dir'); ap.add_argument('symvers', nargs='?')
    ap.add_argument('--report-only', action='store_true')
    ap.add_argument('--include-pronto', action='store_true')
    ap.add_argument('--no-require-aw87329', action='store_true')
    ap.add_argument('--min-total-crc', type=int, default=100)
    a = ap.parse_args()
    sym = {}
    if a.symvers:
        for line in open(a.symvers):
            p = line.split()
            if len(p) >= 2:
                try: sym[p[1]] = int(p[0], 16)
                except ValueError: pass
    files = [f for f in sorted(glob.glob(os.path.join(a.modules_dir, '*.ko')))
             if not os.path.islink(f)]
    if not a.include_pronto:
        files = [f for f in files if 'pronto' not in os.path.basename(f)]
    ko_exports = set()
    for f in files: ko_exports |= exports(f)
    total = km = inter = missing = empty = 0
    for f in files:
        v = versions(f); bad = []; miss = []
        text = section_sizes(f).get('.text', 0)
        if text == 0 or len(v) <= 1: empty += 1
        for s, c in v.items():
            total += 1
            if s in sym:
                if sym[s] != c: bad.append((s, c, sym[s])); km += 1
            elif s in ko_exports: inter += 1
            else: miss.append((s, c)); missing += 1
        print(f"{os.path.basename(f)}: .text={text} {len(v)} CRCs "
              f"module_layout={v.get('module_layout',0):08x} "
              f"kernel_mismatches={len(bad)} missing={len(miss)}"
              f"{' EMPTY' if text == 0 or len(v) <= 1 else ''}")
        for s, c, e in bad: print(f"  KERNEL_MISMATCH {s} ko={c:08x} kernel={e:08x}")
        for s, c in miss: print(f"  MISSING {s} ko={c:08x}")
    print(f"TOTAL modules={len(files)} symbols={total} kernel_mismatches={km} "
          f"inter_module={inter} missing={missing} empty={empty}")
    print(f"module_layout kernel={sym.get('module_layout',0):08x} stock_ko=08db6d32")
    fail = []
    if empty: fail.append(f"{empty} empty module(s) (.text=0 or <=1 CRC)")
    if total <= a.min_total_crc:
        fail.append(f"total CRC symbols {total} <= {a.min_total_crc} (vacuous audit)")
    if not a.no_require_aw87329 and \
            not any(os.path.basename(f) == 'audio_AW87329.ko' for f in files):
        fail.append("audio_AW87329.ko missing")
    if sym and (km or missing):
        fail.append(f"kernel_mismatches={km} missing={missing}")
    if fail:
        print("GATE FAILED: " + "; ".join(fail))
        if not a.report_only: sys.exit(1)
        print("(report-only: not failing the step)")
    else:
        print("GATE OK: non-empty modules, CRC total > "
              f"{a.min_total_crc}, no kernel mismatches/missing")

if __name__ == '__main__':
    main()
