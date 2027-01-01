#!/usr/bin/env python3
"""Report native QML sampled geometry, not GPU/compositor presentation FPS."""
import json,pathlib,re,statistics,sys,math
log=pathlib.Path(sys.argv[1]).read_text()
samples=json.loads(re.search(r'GEOMETRY_SAMPLES (\[.*\])',log).group(1))
events={m[1]:int(m[2]) for m in re.finditer(r'GEOMETRY_EVENT (\S+) (\d+)',log)}
assert 'GEOMETRY_RESULT PASS' in log
metrics={}
for name,key,axis in [('theme-forward','builtin:Ayu','y'),('theme-reverse','wallpaper:m3-monochrome','y'),('wallpaper-forward','demo-pines','x'),('wallpaper-reverse','demo-night','x')]:
    start=events[name]
    window=[s for s in samples if start-45<=s['t']<=start+410]
    coord='h' if axis=='y' else 'w'
    path=[]
    for f in window:
        cards=[c for c in f['cards'] if c['key']==key]
        if not cards: continue
        if len(cards)>1: print('WARNING duplicate card',name,f['t'],cards)
        c=cards[0]; path.append((f['t'],round(c[axis]+c[coord]/2,2),c[coord]))
    assert len(path)>4,(name,path)
    changed=[(a,b) for a,b in zip(path,path[1:]) if abs(b[1]-a[1])>.1 or abs(b[2]-a[2])>.1]
    diffs=[abs(b[1]-a[1]) for a,b in zip(path,path[1:])]
    spans=[abs(b[2]-a[2]) for a,b in zip(path,path[1:])]
    total=abs(path[-1][1]-path[0][1]); sdiff=abs(path[-1][2]-path[0][2])
    data=dict(before=path[0],after=path[-1],position_change_frames=sum(d>.1 for d in diffs),size_change_frames=sum(d>.1 for d in spans),changed_frames=len(changed),total_displacement_px=round(total,2),largest_single_frame_jump_px=round(max(diffs),2),size_displacement=round(sdiff,2),largest_single_frame_resize=round(max(spans),2),motion_span_ms=changed[-1][1][0]-changed[0][0][0] if changed else 0)
    metrics[name]=data
    print(name, json.dumps(data))
    print('  samples:',path[:6], '...', path[-3:])
for page,first,last,key in [('theme','theme-burst-1','theme-second-settled','builtin:Ayu'),('wallpaper','wallpaper-burst-1','wallpaper-second-settled','demo-pines')]:
    start,end=events[first]-40,events[last]+30
    window=[f for f in samples if start<=f['t']<=end]
    axis,extent=('y','h') if page=='theme' else ('x','w')
    path=[]
    for f in window:
        cards=[c for c in f['cards'] if c['key']==key]
        if cards:
            c=cards[0]; path.append((f['t'],round(c[axis]+c[extent]/2,2),c[extent]))
    jumps=[(abs(b[1]-a[1]),b[0]) for a,b in zip(path,path[1:])]
    metrics[page+'-burst']=dict(samples=len(path),largest_single_frame_jump_px=round(max(jumps)[0],2),max_callback_ms=max(f['dt'] for f in window),median_callback_ms=statistics.median(f['dt'] for f in window),path=path)
    print(page+'-burst', 'samples',len(path),'max jump',max(jumps),'median callback',statistics.median(f['dt'] for f in window),'max callback',max(f['dt'] for f in window))
dts=[f['dt'] for f in samples]
metrics['callbacks']=dict(total=len(samples),median_ms=statistics.median(dts),p95_ms=statistics.quantiles(dts,n=20)[18],max_ms=max(dts),max_after_warm_ms=max(f['dt'] for f in samples if f['t']>750))
print('Driver cadence',metrics['callbacks'])
if len(sys.argv)>2: pathlib.Path(sys.argv[2]).write_text(json.dumps(metrics,indent=2))
