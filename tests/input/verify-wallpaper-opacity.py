#!/usr/bin/env python3
from pathlib import Path
from PIL import Image
import re,sys,statistics
p=Path(sys.argv[1]); im=Image.open(p/'opacity-audit.png').convert('RGB'); observed={}
base=(23,32,43); color=(255,143,64)
for line in (p/'render.log').read_text().splitlines():
 m=re.search(r'OPACITY_SAMPLE (-?\d+) ([\d.]+) ([\d.]+) ([\d.]+) ([\d.]+)',line)
 if not m:continue
 index,fraction,x,y,opacity=int(m[1]),float(m[2]),round(float(m[3])),round(float(m[4])),float(m[5])
 pixels=[im.getpixel((x+dx,y+dy)) for dx in range(-1,2) for dy in range(-1,2)]
 rgb=tuple(statistics.median(v[i] for v in pixels) for i in range(3)); alpha=statistics.median((rgb[i]-base[i])/(color[i]-base[i]) for i in range(3))
 assert opacity>.98, (index,opacity) # no uniform per-item fade
 observed.setdefault(index,[]).append((fraction,alpha)); print(f'item {index:+1} x={fraction:.2f} RGB={rgb} effective alpha={alpha:.3f} item opacity={opacity:.2f}')
assert set(observed)=={-2,-1,0,1,2},observed
profiles={i:[v for _,v in sorted(items)] for i,items in observed.items()}
L,R=profiles[-2],profiles[2]; C=profiles[0]
print('Left edge ramp:',[round(x,3) for x in L]);print('Right edge ramp:',[round(x,3) for x in R]);print('Center profile:',[round(x,3) for x in C]);
assert L[-1]-L[0]>.12 and R[0]-R[-1]>.12,(L,R)
assert all(b>=a-.035 for a,b in zip(L,L[1:])),L
assert all(b<=a+.035 for a,b in zip(R,R[1:])),R
assert min(C)>.94,C
print('PASS real pixel feathering: continuously increasing left, decreasing right, crisp center, no uniform item opacity')
