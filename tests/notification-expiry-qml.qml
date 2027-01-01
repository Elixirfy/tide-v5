import QtQuick
import Quickshell
import "services"
import "config"
import "state"
ShellRoot {
    id: root
    property int arrivals: 0
    property int closures: 0
    property int failures: 0
    property real firstAt: 0
    property real secondAt: 0
    property bool firstChecked: false
    property bool secondChecked: false
    function expect(ok,label){if(!ok){++failures;console.error("EXPIRY_FAIL",label)}}
    function cleared(): bool {
        return !IslandState.notificationActive && !IslandState.notificationApp
            && !IslandState.notificationTitle && !IslandState.notificationBody
            && !IslandState.notificationDesktopEntry && !IslandState.notificationIconFile;
    }
    NotificationService {
        id: service
        enabled: NotificationPreference.enabled
        onArrived: (app,title,body,desktop,icon) => {
            ++root.arrivals;
            Config.notificationTimeout = root.arrivals===1 ? 600 : 5000;
            IslandState.show("collapsed");
            root.expect(IslandState.notifyRich(app,title,body,desktop,icon), "synthetic preview accepted");
            if (root.arrivals===1) root.firstAt=Date.now();
            else if (root.arrivals===2) root.secondAt=Date.now();
        }
        onPreviewClosed: {
            ++root.closures;
            IslandState.dismissNotification();
        }
        onUnsafe: IslandState.dismissNotification()
    }
    Timer {
        repeat:true; running:true; interval:100
        onTriggered: {
            const now=Date.now();
            if (!root.firstChecked && root.firstAt && now-root.firstAt>900) {
                root.expect(root.arrivals===1 && root.cleared() && service.activePreviewId===1,
                    "display TTL clears text while validated heartbeats continue");
                root.firstChecked=true;
            }
            if (!root.secondChecked && root.secondAt && now-root.secondAt>3500) {
                root.expect(root.cleared() && service.activePreviewId===0 && root.closures===1,
                    "lease expiry clears before five-second display TTL");
                root.expect(root.arrivals===2 && root.firstChecked, "heartbeat never repeats arrivals");
                root.secondChecked=true;
                console.log("EXPIRY_RESULT", root.failures?"FAIL":"PASS", JSON.stringify({arrivals:root.arrivals,closures:root.closures}));
                service.enabled=false; Qt.exit(root.failures?1:0);
            }
        }
    }
}
