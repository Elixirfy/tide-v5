import QtQuick
import Quickshell
import "config"
import "state"
import "services"
ShellRoot {
    id: root
    property int assertions: 0
    property int failures: 0
    property int arrivals: 0
    property int phase: 0
    property int firstGen: 0
    property int secondGen: 0
    property int arrivalBeforeDisable: 0
    property string phaseLabel: "initial"
    function expect(ok,label) {
        ++assertions;
        if (!ok) { ++failures; console.error("TOGGLE_QA_FAIL",label); }
    }
    function cleared() {
        return !IslandState.notificationActive && !IslandState.notificationApp
            && !IslandState.notificationTitle && !IslandState.notificationBody
            && !IslandState.notificationDesktopEntry && !IslandState.notificationIconFile
            && !notifications.safeToShow && notifications.activePreviewId===0;
    }
    function stale(gen) {
        return JSON.stringify({generation:gen,sequence:1000000,available:true,safeToShow:true,baselineReady:true,
            clearPreview:false,activePreview:4294967189,arrivals:[{id:4294967189,app:"Fixture",title:"OLD_PIPE_SENTINEL",body:"bad"}]});
    }
    NotificationService {
        id: notifications
        enabled: NotificationPreference.enabled
        onArrived: (app,title,body,desktop,icon) => {
            ++root.arrivals;
            root.expect(!title.includes("SENTINEL"),"no stale/backlog payload reaches arrival");
            root.expect(title==="FRESH_"+workerGeneration && safeToShow,"fresh generation only");
            const accepted=IslandState.notifyRich(app,title,body,desktop,icon);
            if (root.phase===0) {
                root.expect(accepted && IslandState.notificationActive && IslandState.notificationTitle===title,"initial notification accepted");
                root.firstGen=workerGeneration;
                root.phase=1;
                // Next turn, then turn off during an active notification.
                step.restart();
            } else if (root.phase===2) {
                root.expect(workerGeneration!==root.firstGen && accepted,"fresh arrival after re-enable");
                root.secondGen=workerGeneration;
                root.phase=3;
                step.restart();
            } else if (root.phase===4) {
                root.expect(workerGeneration!==root.secondGen && !accepted && IslandState.baseMode==="controlCenter","explicit panel still wins over newly enabled preview");
                root.phase=5;
                step.restart();
            } else {
                root.expect(false,"unexpected replay or arrival while disabled");
            }
        }
        onPreviewClosed: IslandState.dismissNotification()
        onUnsafe: IslandState.dismissNotification()
        onSafeToShowChanged: if (!safeToShow) IslandState.dismissNotification()
        onAvailableChanged: if (!available) IslandState.dismissNotification()
    }
    Timer {
        id: step
        interval: 50
        onTriggered: {
            if (root.phase===1) {
                NotificationPreference.setEnabled(false);
                root.expect(!notifications.enabled && root.cleared(),"disabling clears content, lease and safety synchronously");
                notifications.acceptPacket(root.stale(root.firstGen));
                root.expect(root.cleared() && root.arrivals===1,"disabled worker packet ignored");
                // Re-enable immediately in the same event loop while old helper may still exit.
                root.phase=2;
                NotificationPreference.setEnabled(true);
                notifications.acceptPacket(root.stale(root.firstGen));
                root.expect(!IslandState.notificationActive && root.arrivals===1,"old generation ignored immediately after on");
            } else if (root.phase===3) {
                IslandState.show("controlCenter");
                NotificationPreference.setEnabled(false);
                root.expect(IslandState.baseMode==="controlCenter" && root.cleared(),"disable from CC keeps page and clears lease");
                root.phase=4;
                NotificationPreference.setEnabled(true);
                notifications.acceptPacket(root.stale(root.secondGen));
                root.expect(!IslandState.notificationActive && root.arrivals===2,"rapid toggle from CC ignores old pipe");
            } else if (root.phase===5) {
                NotificationPreference.setEnabled(false);
                root.expect(!notifications.enabled && root.cleared() && IslandState.baseMode==="controlCenter","final disabled state remains visible CC");
                root.arrivalBeforeDisable=root.arrivals;
                root.phase=6;
                step.interval=500; step.restart();
            } else if (root.phase===6) {
                root.expect(root.arrivals===root.arrivalBeforeDisable && root.cleared(),"no late packets when disabled");
                console.log("TOGGLE_QA_RESULT",root.failures?"FAIL":"PASS",root.assertions,"assertions",root.arrivals,"fresh arrivals");
                Qt.exit(root.failures?1:0)
            }
        }
    }
    Timer {
        running:true; interval:42000
        onTriggered: { console.error("TOGGLE_QA_TIMEOUT",root.phase,root.arrivals,notifications.workerGeneration);NotificationPreference.setEnabled(false);Qt.exit(1) }
    }
}
