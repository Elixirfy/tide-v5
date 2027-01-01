#!/usr/bin/env python3
import sys
from pathlib import Path
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "services"))
from independent_notification_core import Store, ACTIVE_LIMIT, HISTORY_LIMIT, native_body


class CoreTests(unittest.TestCase):
    def setUp(self):
        self.now = 100
        self.events = []
        self.store = Store(lambda kind, record, value: self.events.append((kind, record.sender, record.ident, value)),
                           clock=lambda: self.now)

    def notify(self, sender=":1.1", replace=0, title="Hello", body="Message", app="Example", desktop="org.example.App",
               category="", actions=(), urgency=1, transient=False, resident=False, timeout=-1):
        return self.store.notify(sender, replace, app, title, body, desktop, category, list(actions),
                                 urgency, transient, resident, timeout)

    def test_native_markup_once(self):
        self.assertEqual(native_body("<b>x</b><br /><a href='foo'>url</a> &amp;lt; <unknown>"),
                         "x\nurl &lt; <unknown>")

    def test_ownership_and_no_duplicate_across_clients(self):
        first, _ = self.notify()
        second, _ = self.notify(":1.2", first, title="Other")
        self.assertNotEqual(first, second)
        self.assertEqual(self.store.active[first].title, "Hello")
        self.assertFalse(self.store.close(first, 3, ":1.2"))
        self.assertTrue(self.store.close(first, 3, ":1.1"))
        self.assertIn(("closed", ":1.1", first, 3), self.events)

    def test_replacement_revision_and_actions(self):
        ident, _ = self.notify(actions=(("default", "Open"),))
        same, changed = self.notify(replace=ident, title="Changed", actions=(("other", "Read"),))
        self.assertEqual(ident, same)
        self.assertTrue(changed)
        self.assertEqual(self.store.active[ident].revision, 2)
        self.assertFalse(self.store.user_dismiss(ident, 1))
        self.assertFalse(self.store.user_invoke(ident, 1, "other"))
        self.assertFalse(self.store.user_invoke(ident, 2, "default"))
        self.assertTrue(self.store.user_invoke(ident, 2, "other"))
        self.assertEqual(self.events, [("action", ":1.1", ident, "other"), ("closed", ":1.1", ident, 2)])
        self.assertFalse(self.store.history_entries()[0]["active"])

    def test_resident_action_stays(self):
        ident, _ = self.notify(actions=(("open", "Open"),), resident=True)
        self.assertTrue(self.store.user_invoke(ident, 1, "open"))
        self.assertIn(ident, self.store.active)

    def test_expiry(self):
        a, _ = self.notify(title="A")
        b, _ = self.notify(title="B", timeout=0)
        c, _ = self.notify(title="C", timeout=100)
        self.now += .2
        self.store.expire()
        self.assertNotIn(c, self.store.active)
        self.assertIn(a, self.store.active)
        self.now += 6
        self.store.expire()
        self.assertNotIn(a, self.store.active)
        self.assertIn(b, self.store.active)

    def test_history_excludes_low_transient_sensitive(self):
        self.notify(title="normal")
        low, _ = self.notify(title="low", urgency=0)
        transient, _ = self.notify(title="transient", transient=True, urgency=2)
        otp, _ = self.notify(title="Verification code 123456")
        auth_app, _ = self.notify(app="Password Manager", title="Private")
        for ident in (low, transient, otp, auth_app):
            self.assertNotIn(ident, self.store.history)
        for ident in (otp, auth_app):
            self.assertTrue(self.store.active[ident].sensitive)
            self.assertEqual(self.store.active[ident].body, "")
        self.assertEqual(len(self.store.history), 1)
        self.assertEqual(len(self.store.history_entries()), 3)
        self.now += 7
        self.store.expire()
        self.assertEqual(len(self.store.history_entries()), 1)

    def test_duplicate_no_replay_and_revision(self):
        ident, changed = self.notify()
        self.assertTrue(changed)
        dup, changed = self.notify()
        self.assertEqual(ident, dup)
        self.assertFalse(changed)
        self.now += 1.1
        newer, changed = self.notify()
        self.assertNotEqual(newer, ident)
        self.assertTrue(changed)

    def test_bounds_and_icon_paths(self):
        for i in range(ACTIVE_LIMIT + 20):
            self.notify(title=f"{i}" * 80, desktop="https://example.com/x", timeout=0)
        self.assertEqual(len(self.store.active), ACTIVE_LIMIT)
        self.assertEqual(len(self.store.history), HISTORY_LIMIT)
        self.assertTrue(all(len(r.title) <= 80 and r.desktop == "" for r in self.store.active.values()))

    def test_disconnect_and_history(self):
        ident, _ = self.notify(actions=(("open", "Open"),))
        self.store.disconnect(":1.1")
        self.assertIn(ident, self.store.active)
        record=self.store.active[ident]
        self.assertFalse(record.sender_alive)
        self.assertEqual(record.revision, 2)
        self.assertEqual(self.store.history_entries()[0]["actions"], [])
        self.assertTrue(self.store.history_entries()[0]["active"])
        self.assertEqual(self.events, [])
        self.assertFalse(self.store.user_invoke(ident, 1, "open"))
        self.assertFalse(self.store.user_invoke(ident, 2, "open"))
        self.assertFalse(self.store.close(ident, 3, ":1.1"))
        self.assertFalse(self.store.close(ident, 3, ":1.2"))
        self.assertNotEqual(self.notify(":1.2", ident)[0], ident)
        self.assertNotEqual(self.notify(":1.1", ident)[0], ident)
        self.now += 5.9
        self.store.expire()
        self.assertIn(ident,self.store.active)
        self.now += .2
        self.store.expire()
        self.assertNotIn(ident,self.store.active)
        self.assertIn(ident,self.store.history)

    def test_disconnect_permanent_bounded_and_sensitive(self):
        ident, _ = self.notify(timeout=0, resident=True)
        secret, _ = self.notify(title="Verification code 123456", timeout=0)
        self.store.disconnect(":1.1")
        self.assertNotIn(secret,self.store.active)
        self.assertEqual(self.store.active[ident].expiry,self.now+6)
        self.store.disconnect(":1.1")
        self.assertEqual(self.store.active[ident].revision,2)
        self.now += 6.1
        self.store.expire()
        self.assertNotIn(ident,self.store.active)

    def test_disconnect_dismiss_only_new_revision(self):
        ident,_=self.notify(actions=(("open","Open"),))
        self.store.disconnect(":1.1")
        self.assertFalse(self.store.user_dismiss(ident,1))
        self.assertTrue(self.store.user_dismiss(ident,2))

    def test_action_filter(self):
        ident, _ = self.notify(actions=(("a", "A"), ("a", "B"), ("inline-reply", "Reply"), ("bad\n", "Bad"),
                                       ("x", "Verification code"), ("default", "")))
        self.assertEqual(self.store.active[ident].actions, (("a", "A"), ("default", "")))


if __name__ == "__main__":
    unittest.main(verbosity=2)
