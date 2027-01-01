#!/usr/bin/env python3
# Fixture only: emits synthetic arrival packet, no DBus commands.
import json,time
print(json.dumps({'available':True,'safeToShow':True,'arrivals':[]}),flush=True)
time.sleep(.2)
print(json.dumps({'available':True,'safeToShow':True,'arrivals':[{'app':'Fixture App','title':'never accept untrusted content','body':'never display'}]}),flush=True)
time.sleep(.3)
print(json.dumps({'available':True,'safeToShow':False,'arrivals':[]}),flush=True)
time.sleep(2)
