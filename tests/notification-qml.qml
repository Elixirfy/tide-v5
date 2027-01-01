import QtQuick
import Quickshell
import "services"
ShellRoot {
    id: root
    property int assertions: 0
    property int failures: 0
    property int arrivals: 0
    property int closures: 0
    property int unsafeCount: 0
    function expect(value,label) {
        ++assertions;
        if (!value) { ++failures; console.error("NOTIFICATION_QML_FAIL",label); }
    }
    NotificationService {
        id: notifications
        onArrived: (app,title,body,desktop,icon) => {
            ++root.arrivals;
            root.expect(safeToShow,"arrivals only while safe");
            if (root.arrivals === 1)
                root.expect(app==="Fixture App" && title==="Minh" && body==="Hẹn gặp lúc 12:30 ✨" && desktop==="org.example.Chat", "rich bounded Unicode preview");
            else if (root.arrivals === 2)
                root.expect(title==="Title only" && body==="" && root.closures===0 && activePreviewId===2, "atomic title-only replacement");
            else if (root.arrivals === 3)
                root.expect(root.closures===1, "missing-ID snapshot clears prior preview");
            else if (root.arrivals === 4)
                root.expect(root.closures===2 && root.unsafeCount>=1, "unsafe clears before next arrival");
            else if (root.arrivals === 5)
                root.expect(app==="Legacy App" && title==="" && body==="" && root.closures===3 && activePreviewId===0, "oversized input clears; legacy remains generic");
            else if (root.arrivals === 6)
                root.expect(activePreviewId===5 && body==="Body", "new leased preview");
            else root.expect(false, "unexpected arrival");
        }
        onPreviewClosed: ++root.closures
        onUnsafe: ++root.unsafeCount
    }
    Timer {
        running: true; interval: 6100
        onTriggered: {
            root.expect(root.arrivals===6, "heartbeat does not replay");
            root.expect(root.closures===4 && notifications.activePreviewId===0, "stale worker lease expires");
            root.expect(root.unsafeCount>=2, "malformed and unsafe invalidate");
            root.expect(!("recent" in notifications), "no unused notification metadata ring or history");
            if (!root.failures) console.log("NOTIFICATION_QML_PASS",root.assertions,"assertions; synthetic packets only");
            notifications.enabled=false; Qt.exit(root.failures?1:0);
        }
    }
}
