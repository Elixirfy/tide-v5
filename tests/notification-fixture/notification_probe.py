#!/usr/bin/env python3
# Synthetic private-pipe fixture. Never contact DBus.
import json,time
def send(packet):
    print(json.dumps(packet,ensure_ascii=False),flush=True)
    time.sleep(.20)
def state(arrivals=None, active=None, clear=False, safe=True):
    send({'available':True,'safeToShow':safe,'arrivals':arrivals or [],
          'activePreview':active,'clearPreview':clear})
def entry(i,title,body,app='Fixture App'):
    return {'id':i,'app':app,'title':title,'body':body,'desktopEntry':'org.example.Chat'}
state()
state([entry(1,'Minh','Hẹn gặp lúc 12:30 ✨')],1)
state(active=1)
state([entry(2,'Title only','')],2)
state(clear=True)
state([entry(3,'Synthetic gated','Body')],3)
state(clear=True,safe=False)
state([entry(4,'Synthetic malformed','Body')],4)
print('x'*8193,flush=True)
time.sleep(.20)
# Legacy packets are app-only, even if extra text fields are present.
send({'available':True,'safeToShow':True,'arrivals':[{'app':'Legacy App','title':'IGNORE_UNLEASED','body':'IGNORE_UNLEASED'}]})
state([entry(5,'Synthetic lease','Body')],5)
# Lease heartbeat absent: current preview must clear before worker exit.
time.sleep(7)
