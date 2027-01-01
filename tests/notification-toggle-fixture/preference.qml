import QtQuick
import Quickshell
import "config"
import "state"
ShellRoot {
    id: root
    readonly property string scenario: Quickshell.env("TIDE_PREF_SCENARIO")
    property int assertions: 0
    property int failures: 0
    property int phase: 0
    function expect(ok,label) {
        ++assertions;
        if (!ok) { ++failures; console.error("PREFERENCE_QA_FAIL",label); }
    }
    function finish() {
        console.log("PREFERENCE_QA_RESULT",scenario,failures?"FAIL":"PASS",assertions,"enabled",NotificationPreference.enabled);
        Qt.exit(failures?1:0);
    }
    Timer {
        id: check
        interval: 50; repeat:true;running:true
        onTriggered: {
            if (!NotificationPreference.ready) return;
            if (root.phase===0) {
                console.log("PREFERENCE_QA_PATH",Quickshell.statePath("notification-preview"));
                const s=root.scenario;
                if (s==="default-write-off") {
                    root.expect(Config.enableNotificationIsland && NotificationPreference.enabled,"missing state default enabled");
                    NotificationPreference.setEnabled(false);
                    root.expect(!NotificationPreference.enabled,"off immediate");
                } else if (s==="restart-off") {
                    root.expect(!NotificationPreference.enabled,"disabled survives fresh Quickshell process");
                    root.finish(); return;
                } else if (s==="write-on") {
                    root.expect(!NotificationPreference.enabled,"before explicit on");
                    NotificationPreference.setEnabled(true);
                    root.expect(NotificationPreference.enabled,"on immediate");
                } else if (s==="restart-on") {
                    root.expect(NotificationPreference.enabled,"enabled survives fresh Quickshell process");
                    root.finish();return;
                } else if (s==="rapid-final-off") {
                    root.expect(NotificationPreference.enabled,"starts enabled");
                    NotificationPreference.setEnabled(false);
                    NotificationPreference.setEnabled(true);
                    NotificationPreference.setEnabled(false);
                    root.expect(!NotificationPreference.enabled,"rapid final off immediately");
                } else if (s==="malformed" || s==="config-off") {
                    root.expect(!NotificationPreference.enabled,"malformed file or Config false must disable");
                    if (s==="malformed") root.expect(NotificationPreference.storageError,"malformed state reported");
                    else root.expect(!NotificationPreference.canToggle,"Config false is hard disable");
                    root.finish();return;
                } else if (s==="symlink") {
                    // Only write within the synthetic fixture; shell verifies target sentinel unchanged.
                    NotificationPreference.setEnabled(true);
                    root.expect(NotificationPreference.enabled,"explicit preference on");
                } else {
                    root.expect(false,"unknown scenario");root.finish();return;
                }
                root.phase=1;
                check.interval=400;
                check.restart();
            } else {
                if (NotificationPreference.saving) { check.interval=50; return; }
                if (root.scenario==="symlink")
                    root.expect(NotificationPreference.storageError,"unsafe existing state write refused and reported");
                else root.expect(!NotificationPreference.storageError,"successful durable write");
                root.finish();
            }
        }
    }
    Timer { running:true; interval:6000; onTriggered:{console.error("PREFERENCE_QA_TIMEOUT",root.scenario);Qt.exit(1)} }
}
