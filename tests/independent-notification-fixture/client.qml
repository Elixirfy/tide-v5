import QtQuick
import Quickshell
import "services"
ShellRoot {
    id: root
    property int seq: 0
    property int failures: 0
    property int checks: 0
    property int arrivals: 0
    property int clears: 0
    property string lastTitle: ""
    property int step: 0
    property int openEpoch: 0
    property int pulseEpoch: 0
    property int closedEpoch: 0
    IndependentNotificationService {
        id: client
        previewEnabled: true
        onArrived: (app, title, body, desktopEntry, verifiedIcon) => { root.arrivals++; root.lastTitle = title; }
        onPreviewClosed: root.clears++
    }
    function check(value, label): void {
        checks++;
        if (!value) { failures++; console.error("OWN_CLIENT_FAIL: " + label); }
    }
    function packet(obj): void {
        obj.generation = client.generation;
        obj.sequence = ++seq;
        if (obj.dndEpoch === undefined) obj.dndEpoch = client.dndEpoch;
        client.acceptPacket(JSON.stringify(obj));
    }
    function status(available, safe, dnd, epoch): void { packet({type:"status", available:available, safeToShow:safe, dnd:dnd, dndEpoch:epoch}); }
    function preview(epoch, id, dndEpoch): void {
        packet({type:"preview", id:id, revision:1, app:"Dot", title:"Ngọc Đức", body:"Tin nhắn thử nghiệm", desktopEntry:"chatgpt", verifiedIcon:"/tmp/untrusted", previewEpoch:epoch, dndEpoch:dndEpoch});
    }
    function history(epoch): void {
        packet({type:"history", historyEpoch:epoch, entries:[{id:3, revision:1, app:"Dot", title:"Ngọc Đức", body:"Nội dung", desktopEntry:"chatgpt", active:true, actions:[{key:"open",label:"Open"}]}]});
    }
    Timer {
        interval: 200; running: true; repeat: true
        onTriggered: {
            if (step === 1) {
                packet({type:"historyChanged"});
                root.pulseEpoch = client.historyEpoch;
                check(pulseEpoch === openEpoch + 1, "preview-off history pulse requests new snapshot");
                for (let i = 0; i < 6; i++) packet({type:"historyChanged"});
                check(client.historyEpoch === pulseEpoch, "burst pulses coalesce one request");
                history(openEpoch);
                check(client.history.length === 0, "old snapshot rejected after change pulse");
                client.acceptPacket(JSON.stringify({type:"historyChanged", generation:client.generation,
                    dndEpoch:client.dndEpoch, sequence:seq}));
                check(client.historyEpoch === pulseEpoch, "stale sequence pulse ignored");
                step++;
                return;
            }
            if (step === 2) {
                history(pulseEpoch);
                check(client.history.length === 1, "current coalesced history snapshot accepted");
                packet({type:"historyChanged"});
                client.setHistoryOpen(false);
                root.closedEpoch = client.historyEpoch;
                packet({type:"historyChanged"});
                check(client.historyEpoch === closedEpoch && client.history.length === 0, "closed history ignores change pulses");
                step++;
                return;
            }
            if (step === 3) {
                console.log("OWN_CLIENT_RESULT checks=" + checks + " failures=" + failures);
                Qt.quit();
                return;
            }
            check(client.receiverPid !== null, "actual private child process started");
            check(!client.safeToShow, "initially private gate closed");
            preview(client.previewEpoch, 1); check(arrivals === 0, "no preview before gate");
            status(true,true,false); check(client.available && client.safeToShow, "verified status opens gate");
            packet({type:"status",available:true,safeToShow:true,dnd:false,counts:{notifyAccepted:3,notifyRejected:1,previewEligible:2,previewEmitted:2,rejectedSize:1,rejectedUnavailable:0,rejectedInvalid:0,rejectedInternal:0,app:"private ignored"}});
            check(client.diagnostics.notifyAccepted === 3 && client.diagnostics.previewEmitted === 2
                && client.diagnostics.app === undefined, "aggregate counters omit arbitrary fields");
            packet({type:"status",available:true,safeToShow:true,dnd:false,counts:{notifyAccepted:1,notifyRejected:0,previewEligible:1,previewEmitted:1,rejectedSize:0,rejectedUnavailable:0,rejectedInvalid:0,rejectedInternal:0}});
            check(client.diagnostics.notifyAccepted === 3 && client.safeToShow, "regressing counts ignored without changing gate");
            preview(client.previewEpoch,2); check(arrivals === 1 && lastTitle === "Ngọc Đức", "actual native text emitted");
            client.noteOfferResult(true);
            check(client.diagnostics.qmlReceived === 1 && client.diagnostics.qmlShown === 1, "accepted offer counters");
            const old = client.previewEpoch;
            client.previewEnabled = false; check(client.previewId === 0 && clears === 1, "turn off clears preview");
            check(client.receiverPid !== null && client.available, "turn off does not stop own receiver");
            client.previewEnabled = true;
            preview(old,3); check(arrivals === 1, "stale preview toggle epoch denied");
            preview(client.previewEpoch,3); check(arrivals === 2, "fresh preview works");
            client.setHistoryOpen(true); history(client.historyEpoch); check(client.history.length === 1, "explicit history snapshot");
            const epoch = client.historyEpoch;
            client.setHistoryOpen(false); check(client.history.length === 0, "closing history drops private fields");
            client.setHistoryOpen(true); history(epoch); check(client.history.length === 0, "queued history from old view denied");
            history(client.historyEpoch); check(client.history.length === 1, "fresh history snapshot");
            const initialDndEpoch = client.dndEpoch;
            client.setDnd(true);
            check(client.dnd && !client.safeToShow && client.history.length === 0 && client.previewId === 0, "DND enable immediately clears all content");
            status(true,true,false,initialDndEpoch);
            preview(client.previewEpoch,4,initialDndEpoch);
            check(client.dnd && !client.safeToShow && arrivals === 2, "queued stale DND status and preview denied");
            const onEpoch = client.dndEpoch;
            client.setDnd(false);
            check(!client.dnd && !client.safeToShow, "DND disable waits ACK");
            status(true,false,true,onEpoch);
            status(true,true,false,initialDndEpoch);
            preview(client.previewEpoch,4,onEpoch);
            check(!client.dnd && !client.safeToShow && arrivals === 2, "rapid toggle ignores previous epochs");
            status(true,true,false);
            check(client.safeToShow && client.previewId === 0 && client.history.length === 0, "matching DND ACK no stale replay");
            preview(client.previewEpoch,4,onEpoch);
            check(arrivals === 2, "stale preview epoch after ACK denied");
            const beforeStalePulse = client.historyEpoch;
            packet({type:"historyChanged", dndEpoch:onEpoch});
            check(client.historyEpoch === beforeStalePulse, "stale DND history pulse denied");
            status(true,true,true);
            check(!client.safeToShow && !client.dnd, "matching epoch with wrong desired DND fails closed");
            status(true,true,false);
            status(true,true,false,-1);
            check(!client.safeToShow, "malformed DND epoch fails closed");
            status(true,true,false);
            packet({type:"preview",id:4,revision:1,app:"x",title:"bad\u0001",body:"test",previewEpoch:client.previewEpoch});
            check(!client.safeToShow, "malformed text fails closed");
            status(true,true,false); client.acceptPacket(JSON.stringify({generation:client.generation-1,sequence:seq+1,type:"status",available:false,safeToShow:false,dnd:true}));
            check(client.safeToShow, "stale generation ignored");
            status(false,false,false); check(!client.available && !client.safeToShow, "owner failure unavailable");
            status(true,true,false);
            client.setHistoryOpen(false);
            client.previewEnabled = false;
            const before = client.historyEpoch;
            packet({type:"historyChanged"});
            check(client.historyEpoch === before, "closed view does not schedule history refresh");
            client.setHistoryOpen(true);
            root.openEpoch = client.historyEpoch;
            step++;
        }
    }
}
