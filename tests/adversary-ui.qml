// Actual picker and hardware tiles with mutable fixture devices and real QtTest input.
import QtQuick
import QtTest
import Quickshell
import "config"
import "components"

ShellRoot {
    id: root
    property int phase: 0
    property int passed: 0
    property int failed: 0
    property bool chooseShown: false
    property bool hardwareShown: false
    property var chosen: []
    property var panels: []
    TestEvent { id: events }
    QtObject {
        id: workspace
        property var desktops: [{uuid:"desk-1",name:"One",index:0},{uuid:"desk-2",name:"Two",index:1},{uuid:"desk-3",name:"Three",index:2}]
        property string current: "desk-1"
        function switchTo(uuid): bool {
            if (!desktops.some(x=>x.uuid===uuid)) return false;
            root.chosen.push(uuid); current=uuid; return true;
        }
    }
    QtObject {
        id: audio
        property bool available: false; property bool micAvailable: false
        property string deviceName: ""; property real volume: 0; property bool muted: false; property bool micMuted: false
        property int muteActions: 0
        function toggleMute(): void { muteActions++; muted=!muted; }
        function toggleMic(): void { micMuted=!micMuted; }
        function setVolume(v): void { volume=v; }
    }
    QtObject {
        id: network
        property bool available: true; property bool wifiAvailable: false
        property bool wifiHardwareEnabled: false; property bool wifiEnabled: false
        property bool wifiConnected: false; property bool wiredConnected: false
        property bool connected: false; property string ssid: ""; property real signalStrength: 0
        property int wifiActions: 0
        function toggleWifi(): void {
            wifiActions++;
            if(wifiHardwareEnabled)wifiEnabled=!wifiEnabled;
        }
    }
    QtObject { id: brightness; property bool available: false; property real level: 0; function setLevel(v): void {} }
    QtObject {
        id: media
        property bool available: false; property bool playing: false; property string title: ""; property string artist: ""; property string artwork: ""
        property bool canToggle: false; property bool canPrev: false; property bool canNext: false; property bool progressSupported: false; property real progress: 0
        function refreshProgress(): void {}
        function toggle(): void {}
        function previous(): void {}
        function next(): void {}
    }
    QtObject {
        id: control
        property bool available: true; property bool dndAvailable: false; property bool dndEnabled: false
        property bool nightLightAvailable: false; property bool nightLightEnabled: false; property bool screenshotAvailable: false
        function refreshStatus(): void {}
        function toggleDnd(): void {}
        function toggleNightLight(): void {}
    }
    FloatingWindow {
        implicitWidth: 620; implicitHeight: 600
        Item {
            id: stage; anchors.fill: parent
            WorkspacePickerView {
                id: picker; anchors.fill: parent; visible: root.chooseShown
                shown: root.chooseShown; workspace: workspace
            }
            ControlCenterView {
                id: cc; anchors.fill: parent; visible: root.hardwareShown; enabled: visible
                pinned: false; audio: audio; network: network; brightness: brightness; media: media; control: control
                onOpenPanel: name=> root.panels.push(name)
            }
        }
    }
    function check(label,ok,actual): void {
        if(ok) passed++; else failed++;
        console.log((ok?"PASS ":"FAIL ")+label+" | "+JSON.stringify(actual));
    }
    function named(item,name) {
        if(!item || !item.visible) return null;
        if(item.Accessible.name===name && item.width>0&&item.height>0) return item;
        for(const c of item.children || []) { const found=named(c,name); if(found)return found; }
        return null;
    }
    function click(name): bool {
        const t=named(stage,name);
        return !!t && events.mouseClick(t,t.width/2,t.height/2,Qt.LeftButton,Qt.NoModifier,20);
    }
    function key(code): bool { return events.keyClick(code,Qt.NoModifier,20); }
    Timer {
        running:true; repeat:true; interval:260
        onTriggered:{
            switch(root.phase++) {
            case 0: root.chooseShown=true; break;
            case 1:
                root.check("keyboard focus initial",picker.activeFocus,{focused:picker.activeFocus,selection:picker.selection});
                root.key(Qt.Key_Down);
                root.check("keyboard previews second UUID",picker.selection===1,{selection:picker.selection});
                workspace.desktops=[{uuid:"desk-2",name:"Two",index:0},{uuid:"desk-3",name:"Three",index:1}];
                workspace.current="desk-2";
                break;
            case 2:
                root.check("removal before selection preserves focused UUID",picker.selection===0,{selection:picker.selection});
                root.key(Qt.Key_Return);break;
            case 3:
                root.check("Enter does not silently select shifted Desk3",root.chosen.length===1&&root.chosen[0]==="desk-2",root.chosen);
                root.chosen=[];
                workspace.desktops=[{uuid:"desk-1",name:"One",index:0},{uuid:"desk-2",name:"Two",index:1},{uuid:"desk-3",name:"Three",index:2}];
                workspace.current="desk-1";root.chooseShown=false;break;
            case 4:root.chooseShown=true;break;
            case 5:
                root.key(Qt.Key_Down);
                workspace.desktops=[{uuid:"desk-1",name:"One",index:0},{uuid:"desk-3",name:"Three",index:1}];
                break;
            case 6:
                root.check("removed focused UUID clears selection",picker.selection===-1,{selection:picker.selection});
                root.key(Qt.Key_Return);break;
            case 7:
                root.check("pressing Enter on removed target commits nothing",root.chosen.length===0,root.chosen);
                root.key(Qt.Key_Down);root.key(Qt.Key_Return);break;
            case 8:
                root.check("new explicit arrow can select valid workspace",root.chosen.length===1&&root.chosen[0]==="desk-1",root.chosen);
                root.chooseShown=false;root.hardwareShown=true;break;
            case 9:
                root.click("Wi-Fi");
                root.check("absent WiFi icon never invokes toggle",network.wifiActions===0,{wifi:network.wifiActions});
                root.click(I18n.tr("Open network settings"));break;
            case 10:
                root.check("absent WiFi still opens settings",root.panels.includes("network"),root.panels);
                root.click(I18n.tr("Open audio settings"));break;
            case 11:
                root.check("absent audio still opens settings not mute",root.panels.includes("audio")&&audio.muteActions===0,{panels:root.panels,mute:audio.muteActions});
                network.wifiAvailable=true;network.wifiHardwareEnabled=false;break;
            case 12:
                root.click("Wi-Fi");break;
            case 13:
                root.check("hardware blocked WiFi icon not actionable",network.wifiActions===0,{wifi:network.wifiActions});
                network.wifiHardwareEnabled=true; audio.available=true;break;
            case 14:
                root.click("Wi-Fi");root.click(I18n.tr("Audio"));break;
            case 15:
                root.check("restored devices now toggle",network.wifiActions===1&&network.wifiEnabled&&audio.muteActions===1,{wifi:network.wifiActions,enabled:network.wifiEnabled,mute:audio.muteActions});
                root.click(I18n.tr("Open Bluetooth settings"));break;
            case 16:
                root.check("Bluetooth absent still opens Noctalia settings",root.panels.includes("bluetooth"),root.panels);
                console.log("UI ADVERSARY COMPLETED pass="+root.passed+" fail="+root.failed);Qt.quit();break;
            }
        }
    }
}
