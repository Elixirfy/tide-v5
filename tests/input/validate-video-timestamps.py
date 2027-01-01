#!/usr/bin/env python3
"""Prove every MP4 frame corresponds to an actual capture timestamp, with no interpolation."""
import pathlib,re,sys,subprocess,json,statistics
p=pathlib.Path(sys.argv[1]); captures=[]
for f in sorted(p.glob('native-*.*')):
 m=re.fullmatch(r'native-(\d+)-(\d+)\.(?:png|bmp)',f.name)
 if m:captures.append((int(m.group(1)),int(m.group(2)),f))
assert captures
raw=[t-captures[0][1] for _,t,_ in captures]
f=p/'tide-island-native-motion.mp4'
packets=json.loads(subprocess.check_output(['ffprobe','-v','error','-select_streams','v:0','-show_entries','packet=pts_time','-of','json',str(f)]))['packets']
pts=[round(float(packet['pts_time'])*1000) for packet in packets]
assert len(pts)==len(raw),(len(pts),len(raw))
assert all(b>a for a,b in zip(pts,pts[1:])), 'Encoded PTS not monotonic'
error=max(abs(a-b) for a,b in zip(raw,pts))
assert error<=1,error
print(f'VERIFIED: {len(raw)} captured frames = {len(pts)} encoded frames; max timestamp deviation {error} ms; no interpolated/extra frames')
print(f'Actual captured span {raw[-1]} ms; mean {1000*(len(raw)-1)/raw[-1]:.2f} fps; median interval {statistics.median(b-a for a,b in zip(pts,pts[1:]))} ms')
