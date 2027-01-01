import QtQuick
import Quickshell
import "services"
ShellRoot {
    id: root
    property int changes: 0
    property int arrivals: 0
    property int failures: 0
    property real started: 0
    property real firstAt: 0
    property real secondAt: 0
    property var observations: []
    function expect(ok,label){if(!ok){++failures;console.error("EXPIRY_FAIL",label)}}
    NotificationService {
        id: service
        onRecentChanged: {
            ++root.changes;
            if (root.started) root.observations.push([Date.now()-root.started,recent.map(r=>r.app).join(",")])
        }
        onArrived: (app,title,summary)=>{
            ++root.arrivals;
            root.expect(title===""&&summary===""&&safeToShow,"metadata-only safe cue")
            if(root.arrivals===1) root.firstAt=Date.now();
            if(root.arrivals===2) root.secondAt=Date.now();
        }
    }
    Component.onCompleted: started=Date.now()
    property int phase: 0
    Timer {
        running:true;repeat:true;interval:100
        onTriggered:{
            const now=Date.now();
            if(root.phase===0 && root.secondAt>0 && now-root.secondAt>300) {
                root.expect(service.recent.length===2,"both labels retained initially")
                root.phase=1
            } else if(root.phase===1 && now-root.firstAt>11500 && now-root.firstAt<12000) {
                root.expect(service.recent.length===2,"no early expiry"); root.phase=2
            } else if(root.phase===2 && now-root.firstAt>13000) {
                root.expect(service.recent.length===1&&service.recent[0].app==="Fixture Two","first age-based expiry, second retained")
                root.phase=3
            } else if(root.phase===3 && now-root.secondAt>13000) {
                root.expect(service.recent.length===0,"all local metadata expired")
                root.expect(root.arrivals===2,"exactly two cues, never repeat")
                root.expect(root.changes<=6,"no periodic unchanged metadata writes")
                console.log("EXPIRY_RESULT",root.failures?"FAIL":"PASS",JSON.stringify({changes:root.changes,arrivals:root.arrivals,observations:root.observations}));
                service.enabled=false;Qt.exit(root.failures?1:0)
            }
            if(now-root.started>19000){console.error("EXPIRY_FAIL timeout",root.phase);service.enabled=false;Qt.exit(1)}
        }
    }
}
