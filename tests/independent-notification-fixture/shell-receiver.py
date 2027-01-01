#!/usr/bin/python3
import json
import sys
import os
from pathlib import Path

generation = int(sys.argv[1])
sequence = 0
dnd = False
dnd_epoch = 0
entry = dict(id=12, revision=1, app='Synthetic App', title='Synthetic Sender', body='A long synthetic notification message for Island width', desktopEntry='fixture', verifiedIcon='', actions=[dict(key='default', label='Open')], active=True)

def emit(kind, **fields):
    global sequence
    sequence += 1
    print(json.dumps(dict(type=kind, generation=generation, sequence=sequence, dndEpoch=dnd_epoch, **fields)), flush=True)

def status():
    emit('status', available=True, safeToShow=not dnd, dnd=dnd)

status()
for line in sys.stdin:
    req = json.loads(line)
    if req.get('generation') != generation:
        continue
    op = req.get('op')
    with Path(os.environ['OWN_FIXTURE_LOG']).open('a') as file:
        file.write(op+'\n')
    if op == 'preview' and req.get('enabled') and not dnd:
        emit('preview', previewEpoch=req['previewEpoch'], **{k:v for k,v in entry.items() if k not in ('actions','active')})
    elif op == 'history':
        emit('history', historyEpoch=req['historyEpoch'], entries=[] if dnd else [entry])
    elif op == 'dnd':
        dnd_epoch = req['dndEpoch']
        dnd = req['enabled']
        status()
