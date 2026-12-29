#!/usr/bin/env python3
"""Audit every vendor .ko __versions CRC vs kernel Module.symvers. Zero mismatches gate."""
import argparse, glob, os, struct, sys
def versions(path):
    data=open(path,'rb').read()
    # ELF64 section headers
    e_shoff=struct.unpack('<Q',data[0x28:0x30])[0]
    e_shentsize,e_shnum,e_shstrndx=struct.unpack('<HHH',data[0x3a:0x40])
    secs=[]
    for i in range(e_shnum):
        off=e_shoff+i*e_shentsize
        name,typ=struct.unpack('<II',data[off:off+8])
        addr,offset,size=struct.unpack('<QQQ',data[off+16:off+40])
        secs.append((name,offset,size))
    shstr_off=secs[e_shstrndx][1]
    def sname(n):
        end=data.index(b'\0',shstr_off+n); return data[shstr_off+n:end].decode()
    for name,offset,size in secs:
        if sname(name)=='__versions':
            out={}
            for i in range(offset,offset+size-63,64):
                crc=struct.unpack('<Q',data[i:i+8])[0]&0xffffffff
                sym=data[i+8:i+64].split(b'\0')[0].decode()
                if sym: out[sym]=crc
            return out
    return {}
def main():
    ap=argparse.ArgumentParser(); ap.add_argument('modules_dir'); ap.add_argument('symvers',nargs='?')
    ap.add_argument('--report-only',action='store_true'); a=ap.parse_args()
    sym={}
    if a.symvers:
        for line in open(a.symvers):
            p=line.split()
            if len(p)>=2:
                try: sym[p[1]]=int(p[0],16)
                except: pass
    total=mis=0
    for f in sorted(glob.glob(os.path.join(a.modules_dir,'*.ko'))):
        if os.path.islink(f): print(f"{os.path.basename(f)}: symlink -> {os.readlink(f)}"); continue
        v=versions(f); bad=[]
        for s,c in v.items():
            total+=1
            if sym and s in sym and sym[s]!=c: bad.append((s,c,sym[s])); mis+=1
            elif sym and s not in sym: bad.append((s,c,None)); mis+=1
        print(f"{os.path.basename(f)}: {len(v)} CRCs module_layout={v.get('module_layout',0):08x} mismatches={len(bad)}")
        for s,c,e in bad: print(f"  MISMATCH {s} ko={c:08x} kernel={e if e is None else format(e,'08x')}")
    print(f"TOTAL symbols={total} mismatches={mis}")
    if sym and mis and not a.report_only: sys.exit(1)
if __name__=='__main__': main()
