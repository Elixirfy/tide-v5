#!/usr/bin/env python3
"""Synthetic-only notification snapshots; never contact a real notification bus."""
import importlib.util
import os
import pathlib
import tempfile
from unittest.mock import patch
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
IGNORED = 'SYNTHETIC_ACTION_ICON_SENTINEL'


def row(i, app='Fixture Chat', category='im.received', desktop='org.example.Chat',
        title='Minh', body='Hẹn gặp lúc 12:30, phòng 204. ✨'):
    values = {'id': ('u', i), 'app_name': ('s', app), 'category': ('s', category),
              'desktop_entry': ('s', desktop), 'summary': ('s', title), 'body': ('s', body),
              'icon': ('s', 'https://example.invalid/' + IGNORED),
              'actions': ('as', ['open', IGNORED])}
    return {key: {'type': kind, 'data': val} for key, (kind, val) in values.items()}


def snap(*rows):
    return n.decode_active({'type': 'aa{sv}', 'data': [list(rows)]})


class Backend:
    def __init__(self):
        self.result = True, True, True
        self.identity = ':1.123'
        self.snapshot = snap(row(1, title='Old fixture'))
        self.gates = 0
        self.samples = 0

    def gate(self):
        self.gates += 1
        return self.result

    def sample(self):
        self.samples += 1
        return self.snapshot


class Tests(unittest.TestCase):
    def test_identity_and_gate(self):
        self.assertEqual(n.decode_gate(SERVER, STATUS, 'off', CONFIG), (True, True, True))
        self.assertEqual(n.decode_gate(SERVER, STATUS, 'off', CONFIG.replace('show_app_name = true', 'show_app_name = false')), (True, True, False))
        for invalid in [None, {'type':'ssss','data':['other','other','5.8.0','1.2']}, {'type':'ssss','data':['noctalia','noctalia-dev','5.9.0','1.2']}]:
            self.assertEqual(n.decode_gate(invalid, STATUS, 'off', CONFIG), (False,False,False))

    def test_fail_closed(self):
        for status in ['{"locked":true}', '{}', 'garbage', None]:
            self.assertFalse(n.decode_gate(SERVER, status, 'off', CONFIG)[1])
        for dnd in ['on', '', None]:
            self.assertFalse(n.decode_gate(SERVER, STATUS, dnd, CONFIG)[1])
        for config in [None, 'garbage', CONFIG.replace('enable_daemon = true','enable_daemon = false'), CONFIG.replace('monitors = []','monitors = ["DP-1"]'), CONFIG.replace('follow_focused_output = false','follow_focused_output = true'), CONFIG+'\n[filter.secret]\nenabled=true\nshow_toast=false\n', CONFIG+'\nfilter_order=["hidden"]\n', CONFIG+'\nblacklist=["hidden"]\n', CONFIG.replace('show_app_name = true','')]:
            self.assertFalse(n.decode_gate(SERVER, STATUS, 'off', config)[1])

    def test_shape_metadata_and_auth_app(self):
        decoded = snap(row(1), row(2, '<b>Injected</b>', desktop=''), row(3,'Polkit'),
                       row(4,category='authentication'), row(5, desktop='org.kde.kwallet'))
        self.assertEqual(decoded.labels, {1:('Fixture Chat','org.example.Chat'),2:('',''),3:None,4:None,5:None})
        self.assertNotIn(IGNORED, repr(decoded.preview(1, True)))
        self.assertEqual(decoded.preview(1, True)['title'], 'Minh')
        self.assertEqual(decoded.preview(2, True)['body'], '')
        self.assertIsNone(decoded.preview(3, True))
        malformed = row(6)
        malformed['category'] = {'type':'u','data':1}
        self.assertIsNone(snap(malformed).preview(6,True))
        for bad in [None, {'type':'x','data':[]}, {'type':'aa{sv}','data':[[row(1),row(1)]]}, {'type':'aa{sv}','data':[[row(0)]]}]:
            self.assertIsNone(n.decode_active(bad))

    @unittest.skipIf(n.GLib is None, 'optional GIO absent')
    def test_gio_actual_variant(self):
        GLib = n.GLib
        rows = [{k:GLib.Variant(v['type'],v['data']) for k,v in item.items()}
                for item in (row(1), row(2,'Keyring'))]
        result = n.decode_gio_active(GLib.Variant('(aa{sv})', (rows,)))
        self.assertEqual(result.labels, {1:('Fixture Chat','org.example.Chat'),2:None})
        self.assertEqual(result.preview(1, True)['body'], 'Hẹn gặp lúc 12:30, phòng 204. ✨')
        self.assertNotIn(IGNORED, repr(result.preview(1, True)))

    def test_baseline_lazy_newest_only(self):
        b=Backend(); w=n.Watcher(b)
        read=[]
        original=b.snapshot.read_string
        b.snapshot.read_string=lambda item,key: (read.append(key),original(item,key))[1]
        baseline = w.tick(0)
        self.assertEqual(baseline['arrivals'], [])
        self.assertTrue(baseline['baselineReady'])
        self.assertEqual(read, [])
        for t in range(1, 5):
            self.assertEqual(w.tick(t)['arrivals'], [])
        self.assertEqual(b.gates,1)
        b.snapshot=snap(row(1,title='Old'),row(2,title='Older fresh'),row(3,title='Newest fresh'))
        original=b.snapshot.read_string
        b.snapshot.read_string=lambda item,key: (read.append((item['id']['data'],key)),original(item,key))[1]
        packet=w.tick(5)
        self.assertEqual([p['id'] for p in packet['arrivals']], [3])
        self.assertEqual(read, [(3,'summary'),(3,'body')])
        self.assertEqual(b.gates,2)
        self.assertEqual(w.tick(6)['arrivals'], [])
        self.assertEqual(b.gates,3)
        self.assertEqual(set(w.baseline), {1,2,3})
        self.assertFalse(hasattr(w, 'body'))

    def test_arrival_closes_during_gate(self):
        class RaceBackend(Backend):
            def gate(self):
                result = super().gate()
                if self.gates == 2:
                    self.snapshot = snap(row(1), row(3, title='Later arrival'))
                return result
        b=RaceBackend(); w=n.Watcher(b); w.tick(0)
        b.snapshot=snap(row(1),row(2,body='Old synthetic body'))
        packet=w.tick(1)
        self.assertEqual(packet['arrivals'],[])
        self.assertIsNone(packet['activePreview'])
        self.assertEqual(w.tick(2)['arrivals'][0]['id'],3)

    def test_arrival_replaced_during_gate(self):
        class RaceBackend(Backend):
            def gate(self):
                result = super().gate()
                if self.gates == 2:
                    self.snapshot = snap(row(1),row(2,title='Verification',body='code 123456'))
                return result
        b=RaceBackend(); w=n.Watcher(b); w.tick(0)
        b.snapshot=snap(row(1),row(2,body='Old synthetic body'))
        packet=w.tick(1)
        self.assertEqual(packet['arrivals'][0]['id'],2)
        self.assertEqual((packet['arrivals'][0]['title'],packet['arrivals'][0]['body']),('',''))
        self.assertNotIn('Old synthetic body',repr(packet))

    def test_close_and_no_heartbeat_replay(self):
        b=Backend(); w=n.Watcher(b); w.tick(0)
        b.snapshot=snap(row(1),row(2))
        self.assertEqual(w.tick(1)['activePreview'], 2)
        heartbeat=w.tick(2)
        self.assertEqual(heartbeat['activePreview'],2)
        self.assertEqual(heartbeat['arrivals'],[])
        self.assertNotIn('Hẹn gặp', repr(heartbeat))
        b.snapshot=snap(row(1))
        packet=w.tick(3)
        self.assertTrue(packet['clearPreview'])
        self.assertIsNone(packet['activePreview'])
        self.assertFalse(w.tick(4)['clearPreview'])

    def test_same_id_replacement_clears_without_replay(self):
        b=Backend(); w=n.Watcher(b); w.tick(0)
        b.snapshot=snap(row(1),row(2,body='Original synthetic'))
        w.tick(1)
        b.snapshot=snap(row(1),row(2,body='Changed synthetic'))
        packet=w.tick(2)
        self.assertTrue(packet['clearPreview'])
        self.assertIsNone(packet['activePreview'])
        self.assertEqual(packet['arrivals'],[])
        self.assertEqual(w.tick(3)['arrivals'],[])

    def test_owner_change_no_replay(self):
        b=Backend(); w=n.Watcher(b); w.tick(0)
        b.snapshot=snap(row(1),row(2)); w.tick(1)
        b.identity=':1.124'
        b.snapshot=snap(row(1),row(5))
        packet=w.tick(2)
        self.assertTrue(packet['clearPreview'])
        self.assertEqual(packet['arrivals'],[])
        b.snapshot=snap(row(1),row(5),row(6))
        self.assertEqual(w.tick(3)['arrivals'][0]['id'],6)

    def test_owner_change_during_native_gate(self):
        backend = n.Noctalia()
        class Bus:
            owner = ':1.1'
            connection_epoch = 1
            def server(self): return SERVER
            def resolve_owner(self): return ':1.2'
        backend.local_bus = Bus()
        with patch.object(n, 'call_noctalia', side_effect=[STATUS, 'off', CONFIG]):
            self.assertEqual(backend.gate(), (False,False,False))
            self.assertIsNone(backend.identity)

    def test_busctl_fallback_bus_epoch(self):
        backend = n.LocalBus()
        owner = '{"type":"s","data":[":1.123"]}'
        first = '{"type":"s","data":["' + 'a'*32 + '"]}'
        second = '{"type":"s","data":["' + 'b'*32 + '"]}'
        with patch.object(n, 'Gio', None), patch.object(n, 'command', side_effect=[first, owner, second, owner]):
            self.assertEqual(backend.resolve_owner(), ':1.123')
            self.assertEqual(backend.connection_epoch, 1)
            self.assertEqual(backend.resolve_owner(), ':1.123')
            self.assertEqual(backend.connection_epoch, 2)

    def test_same_owner_new_connection_epoch(self):
        b=Backend(); b.identity=(1,':1.123'); w=n.Watcher(b); w.tick(0)
        b.snapshot=snap(row(1),row(2)); w.tick(1)
        b.identity=(2,':1.123'); b.snapshot=snap(row(1),row(5))
        packet=w.tick(2)
        self.assertTrue(packet['clearPreview'])
        self.assertEqual(packet['arrivals'],[])

    def test_owner_change_during_arrival_gate(self):
        b=Backend(); w=n.Watcher(b); w.tick(0)
        b.identity=':1.456'; b.snapshot=snap(row(1),row(2))
        self.assertEqual(w.tick(1)['arrivals'],[])
        self.assertIsNone(w.baseline)
        self.assertEqual(w.tick(2)['arrivals'],[])

    def test_no_replay_after_dnd_or_lock(self):
        b=Backend(); w=n.Watcher(b); w.tick(0)
        b.snapshot=snap(row(1),row(2)); b.result=(True,False,False)
        packet=w.tick(1); self.assertFalse(packet['safeToShow']);self.assertEqual(packet['arrivals'],[])
        samples=b.samples; w.tick(2); self.assertEqual(b.samples,samples)
        b.result=(True,True,True); self.assertEqual(w.tick(6)['arrivals'],[])
        b.snapshot=snap(row(1),row(2),row(3)); self.assertEqual(w.tick(7)['arrivals'][0]['id'],3)
        b.result=(True,False,False)
        packet=w.tick(8); self.assertFalse(packet['safeToShow']);self.assertTrue(packet['clearPreview'])

    def test_policy_change_clears_label(self):
        b=Backend(); w=n.Watcher(b); w.tick(0)
        b.snapshot=snap(row(1),row(2)); w.tick(1)
        b.result=(True,True,False)
        self.assertTrue(w.tick(2)['clearPreview'])
        b.snapshot=snap(row(1),row(2),row(3))
        preview=w.tick(3)['arrivals'][0]
        self.assertEqual(preview['app'],'')
        self.assertEqual(preview['desktopEntry'],'org.example.Chat')
        self.assertEqual(preview['title'],'Minh')

    def test_unknown_api_and_backoff(self):
        b=Backend(); b.snapshot=None; w=n.Watcher(b)
        self.assertFalse(w.tick(0)['available'])
        self.assertFalse(w.tick(1)['safeToShow'])
        self.assertEqual(b.samples,1)
        b.snapshot=snap(row(1))
        self.assertEqual(w.tick(5)['arrivals'],[])

    def test_expiry_does_not_replay(self):
        b=Backend(); w=n.Watcher(b); w.tick(0)
        b.snapshot=snap(row(1),row(2)); w.tick(1)
        self.assertTrue(w.tick(12)['clearPreview'])
        self.assertEqual(w.tick(13)['arrivals'],[])

    def test_native_processed_text_unicode_and_bounds(self):
        # GetNotifications is after the native FDO sanitizer. Literal
        # unknown angle text and already-escaped entities stay plain/inert.
        value='Cha\u0300o\n bạn 👩‍💻 <custom> &lt;tag&gt; https://example.invalid/inert \u202e\x01'
        text=n.sanitize_text(value,180)
        self.assertEqual(text,'Chào bạn 👩‍💻 <custom> &lt;tag&gt; https://example.invalid/inert')
        self.assertEqual(n.sanitize_text('á'*190,180),'á'*179+'…')
        self.assertEqual(n.sanitize_text('ab🇻🇳cd',4),'ab…')
        self.assertEqual(n.sanitize_text('ab👍🏽cd',4),'ab…')
        self.assertIsNone(n.sanitize_text('x'*4097,180))
        self.assertIsNone(n.sanitize_text(12,180))
        preview=snap(row(1,title='<Dev>',body='Literal <custom> &lt;b&gt;')).preview(1,True)
        self.assertEqual((preview['title'],preview['body']),('<Dev>','Literal <custom> &lt;b&gt;'))

    def test_native_semantic_title_body_and_media_description(self):
        photo=snap(row(1,title='Sent an image',body='')).preview(1,True)
        self.assertEqual((photo['title'],photo['body']),('Sent an image',''))
        body_only=snap(row(2,title='',body='Build finished')).preview(2,True)
        self.assertEqual((body_only['title'],body_only['body']),('','Build finished'))
        ordinary=snap(row(3,category='device.added',title='USB connected',body='Backup disk available')).preview(3,True)
        self.assertEqual((ordinary['title'],ordinary['body']),('USB connected','Backup disk available'))
        malformed=row(1)
        malformed['body']={'type':'u','data':3}
        self.assertEqual(snap(malformed).preview(1,True)['title'],'')

    def test_auth_context_and_ordinary_numbers(self):
        for text in ['Verification code: 123456', 'Verification\ncode: 123456', 'Mã đăng nhập của bạn: 123456',
                     '123456 ' + 'padding '*30 + ' verification code']:
            preview=snap(row(1,body=text)).preview(1,True)
            self.assertEqual((preview['title'],preview['body']),('',''))
        for title,body in [('Verification','code 123456'),('Mã','xác minh 123456'),
                           ('Verifi\u200dcation','code 123456'),('Ｖｅｒｉｆｉｃａｔｉｏｎ ｃｏｄｅ','123456'),
                           ('One-time passcode','123456')]:
            preview=snap(row(1,title=title,body=body)).preview(1,True)
            self.assertEqual((preview['title'],preview['body']),('',''))
        ordinary='Meet at 12:30, room 204; 2FA settings discussion. The verification codebase supports 204 tests.'
        self.assertEqual(snap(row(1,body=ordinary)).preview(1,True)['body'],ordinary)

    def test_sanitize_metadata(self):
        self.assertEqual(n.sanitize_app('Firefox'),'Firefox')
        for value in [None,'app\nsecret','https://example.com','<img>','12345','Password Manager','x'*49]:
            self.assertEqual(n.sanitize_app(value),'')
        for value in ['../pic','org.example..Chat','https://example.invalid', '/unsafe/icon', '.hidden']:
            self.assertEqual(n.sanitize_desktop(value),'')
        self.assertEqual(n.sanitize_desktop('org.example.Chat.desktop'),'org.example.Chat.desktop')

    def test_exact_local_icon_and_reject_unsafe_paths(self):
        with tempfile.TemporaryDirectory() as directory:
            root=pathlib.Path(directory)
            data=root/'data'; apps=data/'applications'; icons=data/'icons'
            apps.mkdir(parents=True);icons.mkdir()
            icon=icons/'fixture.svg'
            icon.write_text('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32"><rect width="32" height="32"/></svg>')
            desktop=apps/'org.example.Chat.desktop'
            def set_icon(path):
                desktop.write_text('[Desktop Entry]\nName=Fixture Chat\nIcon='+str(path)+'\n')
            with patch.dict(os.environ, {'HOME':str(root),'XDG_DATA_HOME':str(data),'XDG_DATA_DIRS':str(root/'empty')}):
                set_icon(icon)
                self.assertEqual(n.installed_icon_file('org.example.Chat'),str(icon.resolve()))
                outside=root/'outside.svg'; outside.write_text(icon.read_text())
                link=icons/'linked.svg'; link.symlink_to(outside)
                set_icon(link);self.assertEqual(n.installed_icon_file('org.example.Chat'),'')
                set_icon('https://example.invalid/icon.svg');self.assertEqual(n.installed_icon_file('org.example.Chat'),'')
                icon.write_text('<svg xmlns="http://www.w3.org/2000/svg"><image href="https://example.invalid/x"/></svg>')
                set_icon(icon);self.assertEqual(n.installed_icon_file('org.example.Chat'),'')
                fifo=icons/'blocked.svg';os.mkfifo(fifo)
                set_icon(fifo);self.assertEqual(n.installed_icon_file('org.example.Chat'),'')


if __name__=='__main__':
    unittest.main(verbosity=2)
