#!/usr/bin/env python3
"""Compute VFR visual-change cadence during genuinely changing QML frames.
No artificially interpolated/duplicated images; all timestamps from real grab callbacks."""
from pathlib import Path
from PIL import Image
import re,sys,json,statistics,hashlib
out=Path(sys.argv[1]); frames=[]
for p in sorted(out.glob('native-*.*')):
    m=re.fullmatch(r'native-(\d+)-(\d+)\.(bmp|png)',p.name)
    if m: frames.append((int(m[2]),p))
assert len(frames)>100
log=(out/'render.log').read_text()
events=[(m[1],int(m[2])) for m in re.finditer(r'HIGH_CADENCE_TRANSITION (\S+) (\d+)',log)]
outmetrics=[]
for i,(name,t0) in enumerate(events):
    end=min(t0+410,events[i+1][1]-1 if i+1<len(events) else 10**8)
    sub=[(t,p) for t,p in frames if t0-25<=t<=end]
    changed=[]; previous=None
    for t,p in sub:
        with Image.open(p) as im: digest=hashlib.sha256(im.convert('RGB').tobytes()).digest()
        if digest!=previous and previous is not None: changed.append(t)
        previous=digest
    active=changed[-1]-changed[0] if len(changed)>1 else 0
    if active:
        dts=[b-a for a,b in zip(changed,changed[1:])]
        res=dict(name=name,trigger_ms=t0,actual_changed_frames=len(changed),active_span_ms=active,actual_changing_fps=round((len(changed)-1)*1000/active,2),median_changed_gap_ms=statistics.median(dts),max_changed_gap_ms=max(dts),window_truncated_due_to_next_input=end<t0+410)
    else:
        res=dict(name=name,trigger_ms=t0,actual_changed_frames=len(changed),active_span_ms=active)
    outmetrics.append(res);print(json.dumps(res))
(out/'active-cadence.json').write_text(json.dumps(outmetrics,indent=2))
