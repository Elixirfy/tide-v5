import QtQuick
import Quickshell
import "config"
import "state"
import "services"
ShellRoot {
    id: root
    property int ticks:0
    property int failures:0
    NotificationService {
        id: notifications
        enabled: NotificationPreference.enabled
        onArrived: { ++root.failures; console.error("PREFERENCE_QA_FAIL","disabled worker emitted arrival"); }
    }
    Timer {
        interval:100;running:true;repeat:true
        onTriggered: {
            if (!NotificationPreference.ready) return;
            if (++root.ticks<8) return;
            const pass=!root.failures && !NotificationPreference.enabled && !notifications.enabled
                && !notifications.available && !notifications.safeToShow
                && notifications.activePreviewId===0 && !IslandState.notificationActive;
            console.log("PREFERENCE_QA_RESULT startup-disabled", pass?"PASS":"FAIL", "workerGeneration",notifications.workerGeneration);
            Qt.exit(pass?0:1);
        }
    }
    Timer { running:true;interval:6000;onTriggered:Qt.exit(1) }
}
