# Synthetic lease sequence; no DBus or real notifications.
import json,sys,time
generation=int(sys.argv[1])
sequence=0
def emit(id, arrival=False):
    global sequence
    sequence+=1
    entry={'id':id,'app':'Fixture Chat','title':'Synthetic title','body':'Synthetic body','desktopEntry':'org.example.Chat'}
    print(json.dumps({'available':True,'safeToShow':True,'activePreview':id,
        'clearPreview':False,'baselineReady':True,'generation':generation,'sequence':sequence,
        'arrivals':[entry] if arrival else []}),flush=True)
emit(None)
emit(1,True)
for _ in range(3):
    time.sleep(.5); emit(1)
emit(2,True)
time.sleep(8)
