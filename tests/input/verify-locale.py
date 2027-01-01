#!/usr/bin/env python3
"""Independent UI text and synthetic palette checks against real QML capture logs."""
from pathlib import Path
import json, re, sys
folder=Path(sys.argv[1]); requested=sys.argv[2]; verify_palette='--fixture-palette' in sys.argv
log=(folder/'render.log').read_text(); expected='vi_VN' if requested.startswith('vi') else 'en_US'
line=next(l for l in log.splitlines() if 'SYSTEM_LOCALE ' in l)
assert f'SYSTEM_LOCALE {expected} THEME_LOCALE {expected}' in line,line
texts={}
for row in log.splitlines():
 m=re.search(r'VISIBLE_TEXT (\S+) (\[.*\])$',row)
 if m: texts[m[1]]=json.loads(m[2])
assert len(texts)==19, f'{len(texts)} captured modes logged'
assert '10:47' in texts['collapsed'],texts['collapsed'] # live Tide explicitly uses 24 h
if expected=='en_US':
 checks={'expanded':('Friday, 1/1/27','No media playing','No player available'),'calendar':('January 2027','Sun','Mon','Tue'),'timer':('TIMER','1 min','5 min','Start','Reset'),'controlCenter':('Do Not Disturb','Volume','Brightness','Notifications','Notification Center'),'launcher':('Photo','Theme','Power'),'calculator':('Calculator','14','Enter to select result, Ctrl+C to copy'),'workspacePicker':('Workspaces','4 desktops','Active'),'wallpaper':('Wallpaper','5 local images','Apply'),'theme':('Appearance','Dark','Light','Auto','Current palette','Color schemes','Ayu'),'power':('Session','Shut down'),'power-confirm':('Confirm action','Sleep? Save your open work first.','Cancel','Confirm'),'notification':('New notification','Demo Mail'),'osd-muted':('Mute',)}
 for mode, visible in texts.items():
  bad=[s for s in visible if re.search(r'[À-ỹĐđ]',s) and s not in {'Rosé Pine'}]
  assert not bad,(mode,bad)
 assert texts['calendar'].index('Sun') < texts['calendar'].index('Mon'),texts['calendar']
else:
 checks={'expanded':('Thứ Sáu, 1/1/27','Không phát media','Chưa có trình phát'),'calendar':('Tháng 1','Thứ 2','CN'),'timer':('HẸN GIỜ','1 phút','5 phút','Bắt đầu','Đặt lại'),'controlCenter':('Yên lặng','Âm lượng','Độ sáng','Thông báo','Trung tâm thông báo'),'launcher':('Ảnh','Nguồn'),'calculator':('Máy tính','14','Enter để chọn kết quả, Ctrl+C để sao chép'),'workspacePicker':('Không gian làm việc','Đang dùng'),'wallpaper':('Hình nền','5 ảnh cục bộ','Áp dụng'),'theme':('Giao diện','Tối','Sáng','Tự động','Bảng màu hiện tại','Bảng màu hệ thống','Ayu'),'power':('Phiên làm việc','Tắt máy'),'power-confirm':('Xác nhận thao tác','Ngủ? Hãy lưu công việc đang mở.','Hủy','Xác nhận'),'notification':('Thông báo mới','Demo Mail'),'osd-muted':('Tắt',)}
 assert texts['calendar'].index('Thứ 2') < texts['calendar'].index('CN'),texts['calendar']
for mode, needles in checks.items():
 for needle in needles:
  assert any(needle in s for s in texts[mode]),(mode,needle,texts[mode])
if verify_palette:
 for chunk in ('PALETTE #9ecbff #fc17202b #eef4fa','CARD #304357','SUBTLE_CARD #24323f','MUTED #a5b4c5','STROKE #53687d','NEGATIVE #ffb0aa','ACCENT_INK #17324c'):
  assert chunk.lower() in line.lower(),(chunk,line)
 print('SYNTHETIC PALETTE verified:',line)
print(f'LOCALE UI PASS: {expected}, all {len(checks)} label/date/calendar groups, {len(texts)} screenshots logged; English fallback and 24h clock preference as specified.')
truncate=[l for l in log.splitlines() if 'TRUNCATED_TEXT ' in l]
print('TRUNCATED_TEXT:',*truncate if truncate else ['none'],sep='\n')
