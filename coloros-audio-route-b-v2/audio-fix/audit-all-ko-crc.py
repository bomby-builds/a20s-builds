#!/usr/bin/env python3
"""Audit vendor .ko __versions CRCs, classified:
- kernel_mismatch: symbol in Module.symvers, CRC differs (TRUE blocker)
- inter_module: symbol exported by another audited .ko (not in vmlinux symvers; OK if CRC matches exporter __kcrctab when readable, else counted separately)
- missing: symbol nowhere (TRUE blocker)
Pronto excluded from stock gate by default (--include-pronto to audit; it is rebuilt per-kernel).
Zero kernel_mismatch+missing gate unless --report-only."""
import argparse, glob, os, struct, subprocess, sys
def sections(data):
    e_shoff=struct.unpack('<Q',data[0x28:0x30])[0]
    e_shentsize,e_shnum,e_shstrndx=struct.unpack('<HHH',data[0x3a:0x40])
    secs=[]
    for i in range(e_shnum):
        off=e_shoff+i*e_shentsize
        name,typ=struct.unpack('<II',data[off:off+8])
        addr,offset,size=struct.unpack('<QQQ',data[off+16:off+40])
        secs.append([name,offset,size,addr])
    shstr=secs[e_shstrndx][1]
    for s in secs:
        end=data.index(b'\0',shstr+s[0]); s.append(data[shstr+s[0]:end].decode())
    return secs
def versions(path):
    data=open(path,'rb').read(); out={}
    for name,offset,size,addr,sname in sections(data):
        if sname=='__versions':
            for i in range(offset,offset+size-63,64):
                crc=struct.unpack('<Q',data[i:i+8])[0]&0xffffffff
                sym=data[i+8:i+64].split(b'\0')[0].decode()
                if sym: out[sym]=crc
    return out
def exports(path):
    # __ksymtab_<sym> symbols via nm-free ELF symtab parse is complex; use strings on __ksymtab_strings if present
    data=open(path,'rb').read(); out=set()
    for name,offset,size,addr,sname in sections(data):
        if sname=='__ksymtab_strings':
            out={s.decode() for s in data[offset:offset+size].split(b'\0') if s}
    if not out:
        try:
            nm=subprocess.check_output(['nm',path],text=True,errors='ignore')
            out={l.split()[-1][10:] for l in nm.splitlines() if len(l.split())>=3 and l.split()[-1].startswith('__ksymtab_')}
        except Exception: pass
    return out
def main():
    ap=argparse.ArgumentParser(); ap.add_argument('modules_dir'); ap.add_argument('symvers',nargs='?')
    ap.add_argument('--report-only',action='store_true'); ap.add_argument('--include-pronto',action='store_true')
    a=ap.parse_args()
    sym={}
    if a.symvers:
        for line in open(a.symvers):
            p=line.split()
            if len(p)>=2:
                try: sym[p[1]]=int(p[0],16)
                except ValueError: pass
    files=[f for f in sorted(glob.glob(os.path.join(a.modules_dir,'*.ko'))) if not os.path.islink(f)]
    if not a.include_pronto: files=[f for f in files if 'pronto' not in os.path.basename(f)]
    ko_exports=set()
    for f in files: ko_exports|=exports(f)
    total=km=inter=missing=0
    for f in files:
        v=versions(f); bad=[]; miss=[]
        for s,c in v.items():
            total+=1
            if s in sym:
                if sym[s]!=c: bad.append((s,c,sym[s])); km+=1
            elif s in ko_exports: inter+=1
            else: miss.append((s,c)); missing+=1
        print(f"{os.path.basename(f)}: {len(v)} CRCs module_layout={v.get('module_layout',0):08x} kernel_mismatches={len(bad)} missing={len(miss)}")
        for s,c,e in bad: print(f"  KERNEL_MISMATCH {s} ko={c:08x} kernel={e:08x}")
        for s,c in miss: print(f"  MISSING {s} ko={c:08x}")
    print(f"TOTAL symbols={total} kernel_mismatches={km} inter_module={inter} missing={missing}")
    print(f"module_layout kernel={sym.get('module_layout',0):08x} stock_ko=08db6d32")
    if sym and (km or missing) and not a.report_only: sys.exit(1)
if __name__=='__main__': main()
