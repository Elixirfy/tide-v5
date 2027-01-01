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
        client.acceptPacket(JSON.stringify(obj));
    }
    function status(available, safe, dnd): void { packet({type:"status", available:available, safeToShow:safe, dnd:dnd}); }
    function preview(epoch, id): void {
        packet({type:"preview", id:id, revision:1, app:"Dot", title:"Ngọc Đức", body:"Tin nhắn thử nghiệm", desktopEntry:"chatgpt", verifiedIcon:"/tmp/untrusted", previewEpoch:epoch});
    }
    function history(epoch): void {
        packet({type:"history", historyEpoch:epoch, entries:[{id:3, revision:1, app:"Dot", title:"Ngọc Đức", body:"Nội dung", desktopEntry:"chatgpt", active:true, actions:[{key:"open",label:"Open"}]}]});
    }
    Timer {
        interval: 200; running: true
        onTriggered: {
            check(client.receiverPid !== null, "actual private child process started");
            check(!client.safeToShow, "initially private gate closed");
            preview(client.previewEpoch, 1); check(arrivals === 0, "no preview before gate");
            status(true,true,false); check(client.available && client.safeToShow, "verified status opens gate");
            preview(client.previewEpoch,2); check(arrivals === 1 && lastTitle === "Ngọc Đức", "actual native text emitted");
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
            status(true,false,true); check(client.dnd && !client.safeToShow && client.history.length === 0 && client.previewId === 0, "DND/lock gate clears all content");
            preview(client.previewEpoch,4); check(arrivals === 2, "unsafe preview denied");
            status(true,true,false); check(client.safeToShow && client.previewId === 0 && client.history.length === 0, "unlock no stale replay");
            packet({type:"preview",id:4,revision:1,app:"x",title:"bad\u0001",body:"test",previewEpoch:client.previewEpoch});
            check(!client.safeToShow, "malformed text fails closed");
            status(true,true,false); client.acceptPacket(JSON.stringify({generation:client.generation-1,sequence:seq+1,type:"status",available:false,safeToShow:false,dnd:true}));
            check(client.safeToShow, "stale generation ignored");
            status(false,false,false); check(!client.available && !client.safeToShow, "owner failure unavailable");
            console.log("OWN_CLIENT_RESULT checks=" + checks + " failures=" + failures);
            Qt.quit();
        }
    }
}
