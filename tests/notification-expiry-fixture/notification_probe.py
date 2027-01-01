# Private synthetic fixture, never contacts session bus.
import json,time
for app in ['Fixture One','Fixture Two']:
    print(json.dumps({'available':True,'safeToShow':True,'arrivals':[{'app':app}]}),flush=True)
    if app=='Fixture One': time.sleep(3)
time.sleep(35)
