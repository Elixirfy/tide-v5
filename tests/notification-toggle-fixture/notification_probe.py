#!/usr/bin/env python3
"""Pure synthetic generation/exit fixture. Never touches a real bus or notification data."""
import json,os,signal,sys,time
generation=int(sys.argv[1])
seq=0
log=os.environ["TIDE_TOGGLE_LOG"]
def lifecycle(event):
    with open(log,"a") as f:
        f.write(f"{event} {generation} {os.getpid()}\n")
def packet(arrivals=None,active=None,clear=False,safe=True,baseline=True,old_generation=None):
    global seq
    seq += 1
    data={"generation":generation if old_generation is None else old_generation,"sequence":seq,
          "available":True,"safeToShow":safe,"baselineReady":baseline,"arrivals":arrivals or [],
          "activePreview":active,"clearPreview":clear}
    print(json.dumps(data),flush=True)
def entry(i,title):
    return {"id":i,"app":"Synthetic QA","title":title,"body":"Synthetic body","desktopEntry":"org.example.QA","verifiedIcon":""}
def stop(*_):
    lifecycle("term")
    try:
        # A delayed old helper can race a quick re-enable. No real message is sent.
        packet([entry(4294967200,"OLD_WORKER_SENTINEL")],4294967200)
        time.sleep(.15)
    except BrokenPipeError:
        pass
    lifecycle("exit")
    raise SystemExit(0)
signal.signal(signal.SIGTERM,stop)
signal.signal(signal.SIGINT,stop)
lifecycle("start")
# Intentionally offer stale backlog before the new baseline. Must never display.
packet([entry(4294967199,"BACKLOG_SENTINEL")],4294967199)
time.sleep(.15)
packet()
time.sleep(.2)
ident=generation*100+1
packet([entry(ident,"FRESH_"+str(generation))],ident)
try:
    while True:
        time.sleep(.25)
        packet(active=ident)
except BrokenPipeError:
    pass
