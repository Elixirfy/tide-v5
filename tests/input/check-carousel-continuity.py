#!/usr/bin/env python3
"""Analyze actual per-frame delegate geometry, visual position and rapid retarget behavior."""
import json,sys,pathlib,re,statistics,math
p=pathlib.Path(sys.argv[1]); log=p.read_text()
samples=json.loads(re.search(r'GEOMETRY_SAMPLES (\[.*\])',log).group(1))
events={m[1]:int(m[2]) for m in re.finditer(r'GEOMETRY_EVENT (\S+) (\d+)',log)}
assert 'GEOMETRY_RESULT PASS' in log
metrics={}
for page in ('theme','wallpaper'):
    fs=[f for f in samples if f['page']=='island-'+page and isinstance(f.get('visualPosition'),(int,float))]
    assert len(fs)>100,(page,len(fs))
    poschanges=[(abs(b['visualPosition']-a['visualPosition']),a['t'],b['t']) for a,b in zip(fs,fs[1:]) if b['t']-a['t']<45]
    print(page,'adjacent animation position delta median',round(statistics.median(x[0] for x in poschanges),3),'max',max(poschanges))
    retargets=[]
    for name,t in events.items():
        if not name.startswith(page+'-burst-'): continue
        before=max((s for s in fs if s['t']<t),key=lambda s:s['t'])
        after=min((s for s in fs if s['t']>=t),key=lambda s:s['t'])
        delta=after['visualPosition']-before['visualPosition']
        direction=after['visualDestination']-before['visualDestination']
        retargets.append(dict(event=name,ts=t,prior_visual=round(before['visualPosition'],4),after_visual=round(after['visualPosition'],4),visual_delta=round(delta,4),destination_delta=direction))
    print('  retargets',json.dumps(retargets))
    done=min(fs,key=lambda f:abs(f['t']-events[page+'-second-settled']))
    print('  settled',done['t'],done['visualPosition'],done['visualDestination'],done['moving'])
    overlap=[]
    dup=[]
    flips=[]
    axis,extent=('y','h') if page=='theme' else ('x','w')
    for f in fs:
        # Only visible near-center card bounds; excludes virtual wrap copies beyond fade.
        # Ignore empty data, which never represents a rendered card.
        near=[c for c in f['cards'] if c.get('distance') is not None and abs(c['distance'])<2.1]
        if len({c['key'] for c in near})!=len(near): dup.append((f['t'],[c['key'] for c in near]))
        near.sort(key=lambda c:c[axis])
        for a,b in zip(near,near[1:]):
            ov=a[axis]+a[extent]-b[axis]
            if ov>1.25: overlap.append((round(ov,2),f['t'],a['key'],b['key']))
        expect=[c['distance'] for c in near]
        if any(b<a-.02 for a,b in zip(expect,expect[1:])): flips.append((f['t'],expect))
    print('  stable near card order, duplicates',len(dup),'crossovers',len(flips),'overlap samples',len(overlap),'max overlap',max(overlap,default=None))
    metrics[page]=dict(samples=len(fs),max_visual_delta=max(x[0] for x in poschanges),retargets=retargets,settled=done['visualPosition']==done['visualDestination'] and not done['moving'],near_duplicate_count=len(dup),crossovers=len(flips),overlap_count=len(overlap),max_overlap_px=max((x[0] for x in overlap),default=0))
    assert metrics[page]['settled']
    assert not dup and not flips
    assert all(abs(x['visual_delta'])<.35 for x in retargets),'retarget visual jumped: '+page
if len(sys.argv)>2: pathlib.Path(sys.argv[2]).write_text(json.dumps(metrics,indent=2))
