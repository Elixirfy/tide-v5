#!/usr/bin/env python3
import pathlib,re,sys,statistics,hashlib,json
from collections import Counter
from PIL import Image
out=pathlib.Path(sys.argv[1]); frames=[]
for f in sorted(out.glob('native-*.*')):
 m=re.fullmatch(r'native-(\d+)-(\d+)\.(?:png|bmp)',f.name)
 if m: frames.append((int(m[1]),int(m[2]),f))
assert len(frames)>120, f'Only {len(frames)} real captures'
times=[x[1] for x in frames]; dts=[b-a for a,b in zip(times,times[1:])]
assert min(dts)>=0, dts
# Frame duration is determined only by the next genuine capture's timestamp. A 1 ms
# demuxer time base prevents default PNG 25fps/40ms timestamp rounding. No fps filter.
with (out/'native.ffconcat').open('w') as fp:
 print('ffconcat version 1.0',file=fp)
 for i,(_,timestamp,path) in enumerate(frames):
  duration=max(1, times[i+1]-timestamp) if i+1<len(frames) else max(1,round(statistics.median(dts)))
  print(f"file '{path.name}'",'option framerate 1000',f'duration {duration/1000:.6f}',sep='\n',file=fp)
# For visual-change rate count unique exact native pixel frames during each actual transition.
log=(out/'render.log').read_text(); events=[(m.group(1),int(m.group(2))) for m in re.finditer(r'HIGH_CADENCE_TRANSITION (\S+) (\d+)',log)]
metrics={"frames":len(frames),"span_ms":times[-1]-times[0],"raw_fps":round(1000*(len(times)-1)/(times[-1]-times[0]),2),"median_ms":statistics.median(dts),"p95_ms":statistics.quantiles(dts,n=20)[18],"max_ms":max(dts),"min_ms":min(dts),"long_intervals":[(times[i],d) for i,d in enumerate(dts) if d>50],"morphs":[]}
for name,t0 in events:
 subset=[(t,p) for _,t,p in frames if t0-10 <= t <= t0+350]
 seen=set(); changes=0; last=None
 for t,p in subset:
  digest=hashlib.sha256(Image.open(p).convert('RGB').tobytes()).digest()
  if digest!=last: changes+=1
  last=digest;seen.add(digest)
 duration=subset[-1][0]-subset[0][0] if len(subset)>1 else 0
 metrics['morphs'].append({"mode":name,"frames":len(subset),"pixel_change_frames":changes,"unique":len(seen),"span_ms":duration,"pixel_change_fps":round(1000*(changes-1)/duration,2) if duration>0 else 0})
(out/'native-metrics.json').write_text(json.dumps(metrics,indent=2))
print(json.dumps(metrics,indent=2))
