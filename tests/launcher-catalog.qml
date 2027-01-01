import QtQuick
import Quickshell
import "components"

ShellRoot {
    id: root
    property int stage: 0
    property bool launcherShown: false
    property int elapsed: 0
    property int failures: 0
    property string launchedId: ""
    property var alpha: app("Alpha","app.alpha")
    property var betaA: app("Beta","app.beta-a")
    property var betaB: app("Beta","app.beta-b")
    property var gamma: app("Gamma","app.gamma")
    property var added: app("Aardvark","app.added")
    property string selectedId: "app.beta-b"
    function app(name,id): var {
        return {name:name,id:id,noDisplay:false,icon:"",runInTerminal:false,
            comment:"Fixture",genericName:"",keywords:[],
            execute:function(){root.launchedId=id}};
    }
    function findList(item): var {
        if (item.currentIndex !== undefined && item.count !== undefined && typeof item.positionViewAtIndex==="function")
            return item;
        for (const child of item.children || []) {
            const match=findList(child);
            if(match)return match;
        }
        return null;
    }
    function test(ok,label,detail): void {
        if(!ok)failures++;
        console.log((ok?"PASS ":"FAIL ")+label+" :: "+detail);
    }
    FloatingWindow {
        visible: true
        implicitWidth: 520; implicitHeight: 424
        LauncherView {
            id: launcher
            anchors.fill: parent
            shown: root.launcherShown; visible: shown
        }
    }
    Timer {
        running: true; repeat: true; interval: 100
        onTriggered: {
            switch(root.stage++){
            case 0:
                root.launcherShown=true;
                break;
            case 1:
                launcher.applicationSnapshot=[root.alpha,root.betaA,root.betaB,root.gamma];
                break;
            case 2: {
                const list=root.findList(launcher);
                if(!list){console.log("FATAL list not found");Qt.quit();return}
                const target=launcher.entries.findIndex(e=>e.id===root.selectedId);
                if (typeof launcher.selectIndex === "function") launcher.selectIndex(target);
                else list.currentIndex=target;
                if (typeof launcher.hoverSelection === "function") launcher.hoverSelection(target,Qt.point(40,40));
                root.test(launcher.entries[list.currentIndex]?.id===root.selectedId,
                    "explicitly selected duplicate by stable ID",launcher.entries[list.currentIndex]?.id);
                launcher.applicationSnapshot=[root.added,root.alpha,root.betaA,root.betaB,root.gamma];
                break;
            }
            case 3: {
                const list=root.findList(launcher);
                if (typeof launcher.hoverSelection === "function") launcher.hoverSelection(0,Qt.point(40,40));
                root.test(launcher.entries[list.currentIndex]?.id===root.selectedId,
                    "background catalog refresh and unmoved cursor preserve selected identity",launcher.entries[list.currentIndex]?.id);
                launcher.activateSelected();
                root.test(root.launchedId===root.selectedId,"Enter executes previously chosen ID, not newly inserted first app",root.launchedId);
                root.launchedId="";
                launcher.applicationSnapshot=[root.added,root.alpha,root.betaA,root.gamma];
                break;
            }
            case 4: {
                const list=root.findList(launcher);
                launcher.activateSelected();
                root.test(root.launchedId===""&&launcher.selectedIndex===-1,"removed selected ID leaves no unintended Enter target",root.launchedId);
                if (typeof launcher.moveSelection === "function") launcher.moveSelection(1);
                else list.currentIndex=0;
                launcher.activateSelected();
                root.test(root.launchedId==="app.added","new deliberate arrow selects valid first app",root.launchedId);
                launcher.queryText="Gamma";
                break;
            }
            case 5: {
                const list=root.findList(launcher);
                root.test(list.currentIndex===0&&launcher.entries[0]?.id==="app.gamma","new query resets to first matching result",launcher.entries[list.currentIndex]?.id);
                root.launcherShown=false;
                launcher.applicationSnapshot=[];
                break;
            }
            case 6:
                root.launcherShown=true;
                break;
            case 7:
                root.test(!launcher.entries.length&&!launcher.queryText&&launcher.selectedIndex===-1,"new open with empty catalog has no target",String(launcher.selectedIndex));
                launcher.applicationSnapshot=[root.alpha,root.betaA];
                break;
            case 8: {
                const list=root.findList(launcher);
                root.test(launcher.entries[list.currentIndex]?.id==="app.alpha","initial async empty-to-populated catalog selects first",launcher.entries[list.currentIndex]?.id);
                console.log("QA_LAUNCHER_COMPLETE failures="+root.failures);Qt.quit();break;
            }
            }
        }
    }
}
