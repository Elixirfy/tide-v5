#!/usr/bin/env python3
from PIL import Image, ImageChops
from pathlib import Path
import hashlib,sys
folder=Path(sys.argv[1]); hashes=set()
for name in ('collapsed','expanded','expanded-media','controlCenter','controlCenter-no-media','calendar','timer','timer-running','workspacePicker','launcher','calculator','wallpaper','theme','power','power-confirm','notification','osd-volume','osd-muted','osd-brightness'):
    f=folder/f'{name}.png'; im=Image.open(f).convert('RGB'); bg=Image.new('RGB',im.size)
    for y in range(im.height): bg.paste(im.getpixel((0,y)),(0,y,im.width,y+1))
    delta=ImageChops.difference(im,bg); bounds=delta.getbbox(); count=sum(x!=(0,0,0) for x in delta.get_flattened_data())
    digest=hashlib.sha256(f.read_bytes()).hexdigest()
    assert bounds and count>1000 and digest not in hashes,(f,count,bounds,digest)
    hashes.add(digest); print(f'{name:18} bounds={bounds} nonbackground_pixels={count} sha256={digest[:12]}')
print(f'VISUAL PIXEL CHECK: {len(hashes)}/19 non-blank distinct screenshots')
