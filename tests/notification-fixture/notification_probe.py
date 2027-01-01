#!/usr/bin/env python3
# Synthetic private-pipe fixture. Never contact DBus.
import json,sys,time
generation=int(sys.argv[1])
sequence=0
def send(packet, stale=False, duplicate=False):
    global sequence
    if not duplicate: sequence += 1
    packet.update(generation=generation+1 if stale else generation,sequence=sequence)
    print(json.dumps(packet,ensure_ascii=False),flush=True)
    time.sleep(.15)
def state(arrivals=None, active=None, clear=False, safe=True, stale=False, duplicate=False):
    send({'available':True,'safeToShow':safe,'arrivals':arrivals or [],
          'activePreview':active,'clearPreview':clear,'baselineReady':safe},
         stale=stale, duplicate=duplicate)
def entry(i,title,body,app='Fixture App'):
    return {'id':i,'app':app,'title':title,'body':body,'desktopEntry':'org.example.Chat'}
state()
state([entry(1,'Minh','Hẹn gặp lúc 12:30 ✨')],1)
state([entry(1,'IGNORE_DUPLICATE','IGNORE_DUPLICATE')],1,duplicate=True)
state([entry(1,'IGNORE_SAME_ID','IGNORE_SAME_ID')],1)
state(active=1)
state([entry(2,'Title only','')],2)
state(clear=True)
state([entry(3,'Synthetic gated','Body')],3)
state(clear=True,safe=False)
state([entry(99,'IGNORE_BEFORE_BASELINE','IGNORE_BEFORE_BASELINE')],99)
state()
state([entry(4,'Synthetic malformed','Body')],4)
print('x'*8193,flush=True)
time.sleep(.15)
state()
state([entry(99,'IGNORE_STALE_GENERATION','IGNORE_STALE_GENERATION')],99,stale=True)
state([{'app':'Legacy App','title':'IGNORE_UNLEASED','body':'IGNORE_UNLEASED'}])
state([entry(5,'Synthetic lease','Body')],5)
time.sleep(3.35)
state([entry(5,'IGNORE_AFTER_LEASE','IGNORE_AFTER_LEASE')],5)
time.sleep(7)
