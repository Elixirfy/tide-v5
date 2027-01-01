import QtQuick
import Quickshell
import "services"
ShellRoot {
    id: root
    property int arrivals: 0
    property int unsafeCount: 0
    property bool safeArrival: false
    property bool cleared: false
    NotificationService {
        id: notifications
        onArrived: (app, title, summary) => {
            ++root.arrivals;
            root.safeArrival = app === "Fixture App" && title === "" && summary === "" && safeToShow;
        }
        onUnsafe: {
            ++root.unsafeCount;
            root.cleared = !safeToShow && recent.length === 0;
        }
    }
    Timer {
        running: true; interval: 1200
        onTriggered: {
            if (root.arrivals === 1 && root.unsafeCount >= 1 && root.safeArrival && root.cleared && !notifications.safeToShow && notifications.recent.length === 0) {
                console.log("NOTIFICATION_QML_PASS 6 assertions; synthetic packets only");
                notifications.enabled = false; Qt.quit();
            } else {
                console.error("NOTIFICATION_QML_FAIL", root.arrivals, root.unsafeCount, root.safeArrival, root.cleared, notifications.recent.length);
                notifications.enabled = false; Qt.exit(1);
            }
        }
    }
}
