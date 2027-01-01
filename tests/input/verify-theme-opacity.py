#!/usr/bin/env python3
from pathlib import Path
from PIL import Image
import re,sys,statistics
p=Path(sys.argv[1]);im=Image.open(p/'theme-opacity-audit.png').convert('RGB'); observed={}
base=(23,32,43); orange=(255,143,64)
for line in (p/'render.log').read_text().splitlines():
 m=re.search(r'THEME_DOT_SAMPLE (-?\d+) ([\d.]+) ([\d.]+) ([\d.]+) ([\d.]+)',line)
 if not m:continue
 index,fraction,x,y,opacity=int(m[1]),float(m[2]),int(float(m[3])),int(float(m[4])),float(m[5]); rgb=im.getpixel((x,y)); alpha=statistics.median((rgb[i]-base[i])/(orange[i]-base[i]) for i in range(3))
 assert opacity>.98,(index,opacity)
 observed.setdefault(index,[]).append((fraction,alpha)); print(f'row {index:+1} y={fraction:.2f} rgb={rgb} effective alpha={alpha:.3f}, item opacity={opacity:.2f}')
assert set(observed)=={-2,-1,0,1,2},observed
pr={i:[a for _,a in sorted(vals)] for i,vals in observed.items()}
print('Profiles', {k:[round(a,3) for a in v] for k,v in pr.items()})
assert statistics.mean(pr[-2])<statistics.mean(pr[-1])-.12 and statistics.mean(pr[2])<statistics.mean(pr[1])-.12,pr
assert pr[-2][-1]>pr[-2][0]+.015 and pr[2][0]>pr[2][-1]+.015,pr
assert pr[0][0]>.90,pr
print('PASS actual theme pixels: outer dots fade progressively within same row in opposite directions, center crisp, item opacity stays 1')
