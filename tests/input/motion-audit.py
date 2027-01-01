#!/usr/bin/env python3
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
import sys,hashlib
p=Path(sys.argv[1]); files=sorted(p.glob('motion-*.png')); times=[int(f.stem.split('-')[-1]) for f in files]
shots=[(0,'Collapsed'),(800,'Opening / morph'),(1500,'Overview'),(2150,'CC morph'),(2600,'Control Center'),(3650,'Calendar morph'),(4200,'Calendar'),(5300,'Timer'),(6600,'Workspace'),(8200,'Launcher'),(9550,'Calculator'),(10700,'Wallpaper'),(12150,'Appearance'),(13500,'Power'),(15300,'OSD'),(16600,'Notification'),(18000,'Collapsed')]
canvas=Image.new('RGB',(1280,1275),'#101821'); d=ImageDraw.Draw(canvas); font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',12)
for n,(t,label) in enumerate(shots):
 i=min(range(len(files)),key=lambda i:abs(times[i]-t)); im=Image.open(files[i]).crop((170,0,1110,710)); im.thumbnail((308,232)); x=(n%4)*320;y=(n//4)*255;canvas.paste(im,(x+5,y+20));d.text((x+8,y+3),f'{times[i]}ms {label}',font=font,fill='white')
canvas.save(p/'motion-audit.png')
gif=Image.open(p/'tide-island-morph.gif'); digests=set()
for i in range(18):
 index=min(gif.n_frames-1,int(i*gif.n_frames/18));gif.seek(index);digests.add(hashlib.sha256(gif.convert('RGB').tobytes()).hexdigest())
assert len(files)>200 and len(digests)>=12,(len(files),len(digests))
print('VERIFIED MOTION:',len(files),'actual QML frames, GIF decoded',gif.n_frames,'frames,',len(digests),'distinct sampled frames, size',gif.size)
