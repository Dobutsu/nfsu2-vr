#!/usr/bin/env python3
# Usage: python3 -I tools/nfsu2-wheel/make_retail_zip.py <ENG-RUS XISO> android/app/src/main/java/org/nfsu2/quest/GameManifest.java build/gamedata/NFSU2-Xbox-NTSC-U.zip
"""Write the retail NTSC-U NFSU2 file set (GameManifest) from the user's ENG/RUS XISO into a stored ZIP.
eng.xbe -> default.xbe; every file is cut to the manifest length and must match its sha256."""
import sys, re, struct, hashlib, zipfile
iso, manifest, out = sys.argv[1:4]
want = re.findall(r'Expected\("([^"]+)", (\d+)L, "([0-9a-f]{64})"\)', open(manifest).read())
assert len(want) == 12, want
source = {'default.xbe': 'eng.xbe'}
f = open(iso, 'rb'); f.seek(0x10000); vd = f.read(0x800)
root_sec, root_size = struct.unpack_from('<II', vd, 20)
files = {}
def walk(sec, size, prefix):
    f.seek(sec * 2048); d = f.read(size); seen = set()
    def node(off):
        if off + 14 > len(d) or off in seen: return
        seen.add(off)
        l, r, s, n, attr, nl = struct.unpack_from('<HHIIBB', d, off)
        if l == 0xFFFF: return
        name = d[off+14:off+14+nl].decode('latin1')
        if l: node(l * 4)
        if attr & 0x10: walk(s, n, prefix + name + '/')
        else: files[(prefix + name).lower()] = (s, n)
        if r: node(r * 4)
    node(0)
walk(root_sec, root_size, '')
with zipfile.ZipFile(out, 'w', zipfile.ZIP_STORED, allowZip64=True) as z:
    for path, size, sha in want:
        size = int(size); s, n = files[source.get(path, path).lower()]
        assert n >= size, (path, n, size)
        f.seek(s * 2048); h = hashlib.sha256(); left = size
        with z.open(zipfile.ZipInfo(path, (2004, 11, 9, 0, 0, 0)), 'w', force_zip64=True) as w:
            while left:
                b = f.read(min(left, 8 << 20)); h.update(b); w.write(b); left -= len(b)
        assert h.hexdigest() == sha, (path, h.hexdigest())
        print('ok', path, size)
print('->', out)
