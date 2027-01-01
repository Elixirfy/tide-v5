#!/usr/bin/env python3
"""Synthetic-only tests; no real bus, Noctalia, app notifications or network."""
import importlib.util
import pathlib
import unittest

path = pathlib.Path(__file__).resolve().parents[1] / 'services' / 'notification_probe.py'
spec = importlib.util.spec_from_file_location('notification_probe', path)
n = importlib.util.module_from_spec(spec)
spec.loader.exec_module(n)
SERVER = {'type': 'ssss', 'data': ['noctalia', 'noctalia-dev', '5.8.0', '1.2']}
STATUS = '{"locked":false}'
CONFIG = '''enable_daemon = true
show_app_name = true
monitors = []
follow_focused_output = false
'''
PRIVATE = 'PRIVATE_FIXTURE_TEXT_DO_NOT_EMIT_12345'


def row(i, app='Demo Mail', category='im.received'):
    return {'id': {'type': 'u', 'data': i}, 'app_name': {'type': 's', 'data': app},
            'category': {'type':'s','data':category},
            'summary': {'type': 's', 'data': PRIVATE}, 'body': {'type':'s','data':PRIVATE},
            'actions': {'type':'as','data':['open',PRIVATE]}}


class Backend:
    def __init__(self):
        self.result = True, True, True
        self.rows = {1:'Existing App'}
        self.gates = 0
        self.samples = 0
    def gate(self):
        self.gates += 1
        return self.result
    def sample(self):
        self.samples += 1
        return self.rows


class Tests(unittest.TestCase):
    def test_identity_and_gate(self):
        self.assertEqual(n.decode_gate(SERVER, STATUS, 'off', CONFIG), (True,True,True))
        self.assertEqual(n.decode_gate(SERVER, STATUS, 'off', CONFIG.replace('show_app_name = true','show_app_name = false')), (True, True, False))
        for invalid in [None, {'type':'ssss','data':['other','other','5.8.0','1.2']}, {'type':'ssss','data':['noctalia','noctalia-dev','5.9.0','1.2']}]:
            self.assertEqual(n.decode_gate(invalid, STATUS, 'off', CONFIG), (False,False,False))
    def test_fail_closed(self):
        for status in ['{"locked":true}', '{}', 'garbage', None]:
            self.assertFalse(n.decode_gate(SERVER,status,'off',CONFIG)[1])
        for dnd in ['on','',None]:
            self.assertFalse(n.decode_gate(SERVER,STATUS,dnd,CONFIG)[1])
        for config in [None,'garbage',CONFIG.replace('enable_daemon = true','enable_daemon = false'),CONFIG.replace('monitors = []','monitors = ["DP-1"]'),CONFIG.replace('follow_focused_output = false','follow_focused_output = true'),CONFIG + '\n[filter.secret]\nenabled=true\nshow_toast=false\n', CONFIG+'\nfilter_order=["hidden"]\n', CONFIG+'\nblacklist=["hidden"]\n',CONFIG.replace('show_app_name = true','')]:
            self.assertFalse(n.decode_gate(SERVER,STATUS,'off',config)[1], str(config))
    def test_busctl_shape_and_content_privacy(self):
        payload={'type':'aa{sv}','data':[[row(1),row(2,'<b>Injected</b>'),row(3,'Polkit'),row(4,'Mail','authentication')]]}
        decoded=n.decode_active(payload)
        self.assertEqual(decoded, {1:'Demo Mail',2:'',3:None,4:None})
        self.assertNotIn(PRIVATE, repr(decoded))
        for bad in [None, {'type':'x','data':[]},{'type':'aa{sv}','data':[[row(1),row(1)]]},{'type':'aa{sv}','data':[[row(0)]]}]:
            self.assertIsNone(n.decode_active(bad))
    @unittest.skipIf(n.GLib is None, 'optional GIO absent')
    def test_gio_actual_variant(self):
        GLib=n.GLib
        rows=[{k:GLib.Variant(v['type'],v['data']) for k,v in item.items()} for item in (row(1),row(2,'Keyring'))]
        variant=GLib.Variant('(aa{sv})',(rows,))
        result=n.decode_gio_active(variant)
        self.assertEqual(result,{1:'Demo Mail',2:None})
        self.assertNotIn(PRIVATE,repr(result))
    def test_baseline_and_arrival(self):
        b=Backend(); w=n.Watcher(b)
        self.assertEqual(w.tick(0)['arrivals'],[])
        self.assertEqual(b.gates,1)
        for t in range(1,5):
            self.assertEqual(w.tick(t)['arrivals'],[])
        self.assertEqual(b.gates,1)
        b.rows={1:'Existing App',2:'Demo App'}
        self.assertEqual(w.tick(5)['arrivals'],[{'app':'Demo App'}])
        self.assertEqual(b.gates,2)
        self.assertEqual(w.tick(6)['arrivals'],[])
        self.assertEqual(b.gates,3)  # while banner may still be visible
    def test_no_replay_after_dnd_or_lock(self):
        b=Backend(); w=n.Watcher(b); w.tick(0)
        b.rows={1:'Existing App',2:'Suppressed App'}; b.result=(True,False,False)
        packet=w.tick(1); self.assertFalse(packet['safeToShow']);self.assertEqual(packet['arrivals'],[])
        samples=b.samples; w.tick(2); self.assertEqual(b.samples,samples)
        b.result=(True,True,True); self.assertEqual(w.tick(6)['arrivals'],[])
        b.rows[3]='New App'; self.assertEqual(w.tick(7)['arrivals'],[{'app':'New App'}])
        b.result=(True,False,False); self.assertFalse(w.tick(8)['safeToShow'])
    def test_unknown_api_and_backoff(self):
        b=Backend(); b.rows=None; w=n.Watcher(b)
        self.assertFalse(w.tick(0)['available'])
        self.assertFalse(w.tick(1)['safeToShow'])
        self.assertEqual(b.samples,1)
        b.rows={1:'Recovered'}; self.assertEqual(w.tick(5)['arrivals'],[])
    def test_bursts_and_app_privacy(self):
        b=Backend(); b.result=(True,True,False); w=n.Watcher(b); w.tick(0)
        b.rows={i:'App '+str(i) for i in range(2,15)}; b.rows[20]=None
        packet=w.tick(1); self.assertEqual(len(packet['arrivals']),5)
        self.assertEqual(packet['arrivals'],[{'app':''}]*5)
    def test_sanitize(self):
        self.assertEqual(n.sanitize_app('Firefox'), 'Firefox')
        for value in [None,'app\nsecret','https://example.com','<img>','12345','Password Manager','x'*49]:
            self.assertEqual(n.sanitize_app(value),'')

if __name__=='__main__':unittest.main(verbosity=2)
