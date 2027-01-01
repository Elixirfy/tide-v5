// Isolated test harness: renders the real IslandShell with deterministic fixture data.
// Offscreen Qt; does not claim compositor/input-mask or real hardware integration tests.
import QtQuick
import QtTest
import Quickshell
import "config"
import "components"
import "state"
import "services"
import "LocaleTestLabels.js" as ExpectedLabels

ShellRoot {
    id: root
    readonly property string outputDir: Quickshell.env("ISLAND_PREVIEW_OUTPUT")
    property int step: 0
    property bool showMedia: true
    property string lastPanel: ""
    readonly property var shots: ["collapsed", "expanded", "expanded-media", "controlCenter", "calendar", "timer", "timer-running", "osd-volume", "osd-muted", "osd-brightness"]
    property int captureFailures: 0
    property date sampleTime: new Date(2027, 0, 1, 10, 47, 0)

    QtObject {
        id: workspace
        property var desktops: [
            {index: 0, uuid: "demo1", name: "Desktop 1"},
            {index: 1, uuid: "demo2", name: "Desktop 2"},
            {index: 2, uuid: "demo3", name: "Desktop 3"},
            {index: 3, uuid: "demo4", name: "Desktop 4"}
        ]
        property string current: "demo2"
        property bool available: true
        function switchTo(uuid): bool { current = uuid; return true }
    }
    QtObject {
        id: media
        property bool available: root.showMedia
        property bool playing: available
        property string title: "Preview track"
        property string artist: "Demo artist"
        property string identity: "Demo player"
        property string artwork: available ? Qt.resolvedUrl("sample-art.svg") : ""
        property bool canToggle: true
        property bool canPrev: true
        property bool canNext: true
        property real position: 72
        property real length: 195
        property bool progressSupported: available
        property real progress: position / length
        function refreshProgress(): void {}
        function toggle(): void { playing = !playing }
        function previous(): void { title = "Previous preview track" }
        function next(): void { title = "Next preview track" }
    }
    QtObject {
        id: audio
        property bool available: true
        property bool micAvailable: true
        property string deviceName: "Laptop Speakers"
        property real volume: 0.64
        property bool muted: false
        property bool micMuted: false
        function setVolume(value): void { volume = value }
        function toggleMute(): void { muted = !muted }
        function toggleMic(): void { micMuted = !micMuted }
    }
    QtObject {
        id: brightness
        property bool available: true
        property real level: 0.78
        function setLevel(value): void { level = value }
    }
    QtObject {
        id: battery
        property bool available: true
        property int percent: 72
        property bool charging: false
        property bool fullyCharged: false
        property bool onBattery: true
        property real timeSeconds: 11220
        property real powerWatts: 8.4
    }
    QtObject {
        id: network
        property bool available: true
        property bool wifiAvailable: true
        property bool wifiHardwareEnabled: true
        property bool wifiEnabled: true
        property bool wifiConnected: wifiEnabled
        property bool wiredConnected: false
        property bool connected: wifiConnected || wiredConnected
        property string ssid: wifiConnected ? "Tide Lab" : ""
        property real signalStrength: 0.85
        function toggleWifi(): void { wifiEnabled = !wifiEnabled }
    }
    QtObject {
        id: control
        property bool available: true
        property bool screenshotAvailable: true
        property bool statusVisible: IslandState.baseMode === "controlCenter"
        property bool dndAvailable: true
        property bool dndEnabled: false
        property string themeMode: "dark"
        property bool themeAvailable: true
        property bool schemeAvailable: true
        property bool schemeBusy: false
        property string currentThemeId: "wallpaper:m3-monochrome"
        property string configuredThemeId: "wallpaper:m3-monochrome"
        readonly property var builtinSchemes: [{"name":"Ayu","dark":{"surface":"#0b0e14","colors":["#e6b450","#aad94c","#39bae6","#d95757"]},"light":{"surface":"#f8f9fa","colors":["#ff8f40","#86b300","#55b4d4","#e65050"]}},{"name":"Catppuccin","dark":{"surface":"#1e1e2e","colors":["#cba6f7","#fab387","#94e2d5","#f38ba8"]},"light":{"surface":"#eff1f5","colors":["#8839ef","#fe640b","#40a02b","#d20f39"]}},{"name":"Dracula","dark":{"surface":"#282a36","colors":["#bd93f9","#ff79c6","#8be9fd","#ff5555"]},"light":{"surface":"#f8f8f2","colors":["#8332f4","#ff1399","#0398b9","#ff5555"]}},{"name":"Eldritch","dark":{"surface":"#212337","colors":["#37f499","#04d1f9","#a48cf2","#f16c75"]},"light":{"surface":"#f0f3f4","colors":["#fb5bb6","#0ad6ff","#8a69f7","#fb5b66"]}},{"name":"Gruvbox","dark":{"surface":"#282828","colors":["#b8bb26","#fabd2f","#83a598","#fb4934"]},"light":{"surface":"#fbf1c7","colors":["#98971a","#d79921","#458588","#cc241d"]}},{"name":"Kanagawa","dark":{"surface":"#1f1f28","colors":["#76946a","#c0a36e","#7e9cd8","#c34043"]},"light":{"surface":"#f2ecbc","colors":["#6f894e","#77713f","#4d699b","#c84053"]}},{"name":"Noctalia","dark":{"surface":"#15162e","colors":["#f7e9a8","#b3b8ed","#a0ddc0","#ed8296"]},"light":{"surface":"#dcddea","colors":["#5058b1","#555e88","#3b4168","#a53c59"]}},{"name":"Nord","dark":{"surface":"#2e3440","colors":["#8fbcbb","#88c0d0","#5e81ac","#bf616a"]},"light":{"surface":"#eceff4","colors":["#5e81ac","#64adc2","#6fa9a8","#bf616a"]}},{"name":"Rosé Pine","dark":{"surface":"#191724","colors":["#ebbcba","#9ccfd8","#31748f","#eb6f92"]},"light":{"surface":"#fffaf3","colors":["#d7827e","#56949f","#286983","#b4637a"]}},{"name":"Tokyo-Night","dark":{"surface":"#1a1b26","colors":["#7aa2f7","#bb9af7","#9ece6a","#f7768e"]},"light":{"surface":"#e1e2e7","colors":["#2e7de9","#9854f1","#587539","#f52a65"]}}]
        readonly property var themeSchemes: [{id:"wallpaper:m3-monochrome",name:"Wallpaper colors",source:"wallpaper",preset:"m3-monochrome",surface:"#17202b",selectable:true,colors:[]}].concat(builtinSchemes.map(entry=>{ const swatch=themeMode==="light"?entry.light:entry.dark; return {id:"builtin:"+entry.name,name:entry.name,source:"builtin",preset:entry.name,surface:swatch.surface,selectable:true,colors:swatch.colors}; }))
        function refreshSchemes(): void {}
        function selectScheme(id): bool { if (!themeSchemes.some(s=>s.id===id)) return false; configuredThemeId=id; currentThemeId=id; console.log("FIXTURE scheme",id); return true }

        property string themeConfiguredMode: "dark"
        property bool sessionAvailable: true
        property bool sessionBusy: false
        property string lastSession: ""
        property bool wallpaperAvailable: true
        property bool wallpaperBusy: false
        property string wallpaperCurrent: "demo-night"
        property var wallpapers: [
            {path: "demo-mist", url: Qt.resolvedUrl("sample-wallpapers/01-mist.svg"), name:"Mist · demo"},
            {path: "demo-dunes", url: Qt.resolvedUrl("sample-wallpapers/02-dunes.svg"), name:"Dunes · demo"},
            {path: "demo-night", url: Qt.resolvedUrl("sample-wallpapers/03-night.svg"), name:"Night · demo"},
            {path: "demo-pines", url: Qt.resolvedUrl("sample-wallpapers/04-pines.svg"), name:"Pines · demo"},
            {path: "demo-water", url: Qt.resolvedUrl("sample-wallpapers/05-water.svg"), name:"Water · demo"}
        ]
        function refreshWallpapers(): void {}
        function applyWallpaper(path): bool { if (!wallpapers.some(w=>w.path===path)) return false; wallpaperCurrent = path; console.log("FIXTURE wallpaper",path); return true }
        function setTheme(mode): bool { if (!["dark","light","auto"].includes(mode)) return false; themeConfiguredMode = mode; themeMode = mode === "auto" ? "dark" : mode; return true }
        function canSessionAction(action): bool { return ["lock","suspend","logout","reboot","powerOff"].includes(action) }
        function sessionAction(action,confirmed): bool { if (!canSessionAction(action) || (action !== "lock" && confirmed !== true)) return false; lastSession=action; console.log("FIXTURE session",action); return true }

        property bool nightLightAvailable: true
        property bool nightLightEnabled: false
        property bool nightLightConfigured: true
        property int nightLightTemperature: 4600
        signal failed(string panel)
        signal opened(string panel)
        signal screenshotRequested()
        function open(panel): void { console.log("FIXTURE control open",panel); opened(panel) }
        function timerFinished(): void {}
        function toggleDnd(): void { dndEnabled = !dndEnabled }
        function toggleTheme(): void { themeMode = themeMode === "dark" ? "light" : "dark" }
        function toggleNightLight(): void { nightLightEnabled = !nightLightEnabled }
        function refreshStatus(): void {}
    }
    CountdownService { id: countdown; onFinished: console.log("PREVIEW countdown finished") }

    FloatingWindow {
        implicitWidth: Number(Quickshell.env("ISLAND_PREVIEW_WIDTH") || 1280)
        implicitHeight: Number(Quickshell.env("ISLAND_PREVIEW_HEIGHT") || 720)
        color: "#17222f"
        Item {
            id: stage
            anchors.fill: parent
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#1d2b3b" }
                    GradientStop { position: 0.35; color: "#182531" }
                    GradientStop { position: 1.0; color: "#0d151d" }
                }
            }
            MouseArea { anchors.fill: parent; onClicked: root.underClicks++ }
            IslandShell {
                id: island
                now: root.sampleTime
                workspace: workspace
                media: media
                audio: audio
                brightness: brightness
                battery: battery
                network: network
                control: control
                countdown: countdown
                onOpenPanel: panel => { root.lastPanel = panel; console.log("PREVIEW handoff", panel); }
            }
        }
    }
    TestEvent { id: events }
    property int failures: 0
    property int total: 0
    property int phase: 0
    function assertTrue(name, condition): void {
        ++total
        if (!condition) ++failures
        console.log(condition ? "PASS" : "FAIL", name)
    }
    function visibleNamed(item, name) {
        if (!item || !item.visible || !item.enabled || item.opacity === 0) return null
        if (item.Accessible.name === ExpectedLabels.label(name) && item.width > 0 && item.height > 0) return item
        for (const child of item.children || []) {
            const found = visibleNamed(child, name)
            if (found) return found
        }
        return null
    }
    function click(name, fraction, button) {
        const target = visibleNamed(stage, name)
        if (!target) { assertTrue("Target visible: " + name, false); return false }
        const ok = events.mouseClick(target, target.width * (fraction || 0.5), target.height / 2,
            button || Qt.LeftButton, Qt.NoModifier, 20)
        assertTrue("QtTest delivered: " + name, ok)
        return ok
    }
    function typeText(text) {
        const target = visibleNamed(stage, "Tìm ứng dụng hoặc nhập phép tính bắt đầu bằng dấu bằng")
        if (!target) { assertTrue("Launcher input visible", false); return }
        click("Tìm ứng dụng hoặc nhập phép tính bắt đầu bằng dấu bằng")
        target.forceActiveFocus()
        for (const ch of text) assertTrue("QtTest key: " + ch,events.keyClickChar(ch,Qt.NoModifier,5))
    }
    function key(keyCode) { return events.keyClick(keyCode,Qt.NoModifier,20) }
    function hasVisibleText(item, needle) {
        if (!item || !item.visible || item.opacity < 0.01) return false
        if (typeof item.text === "string" && item.text.includes(needle)) return true
        return (item.children || []).some(child=>hasVisibleText(child,needle))
    }

    property int underClicks: 0
    property string testCase: Quickshell.env("ISLAND_BREAK_CASE") || "all"
    property string initialTheme: ""
    property string initialWallpaper: ""
    property string initialWorkspace: ""
    property var queue: []
    property int elapsed: 0
    property string chosenAfterDelete: ""
    property string beforeDeletedEnter: ""
    property bool removedNoSelection: false
    function findType(item,name) { if(!item || !item.visible || !item.enabled)return null; if(String(item).includes(name))return item; for(const child of item.children||[]){const found=findType(child,name);if(found)return found;}return null; }
    function centerMove(): bool { return events.mouseMove(stage, stage.width/2, 24, 20, Qt.NoButton, Qt.NoModifier) }
    function away(): bool { return events.mouseMove(stage, 10, Math.max(120,stage.height-20), 20,Qt.NoButton,Qt.NoModifier) }
    function rawClick(x,y): bool { return events.mouseClick(stage,x,y,Qt.LeftButton,Qt.NoModifier,20) }
    function itemByName(item,name) {
        if (!item || !item.visible || !item.enabled || item.opacity<.01) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) { const found=itemByName(child,name); if(found)return found; }
        return null;
    }
    function mode(expected, name): void { assertTrue(name+" actual="+IslandState.mode, IslandState.mode===expected) }
    function notification(tag): bool { return IslandState.notifyRich("Synthetic Chat fixture", "Sender "+tag, "Preview "+tag+" ✨", "org.example.Chat", "") }
    function clean(): bool { return !IslandState.notificationActive && !IslandState.notificationApp && !IslandState.notificationTitle && !IslandState.notificationBody && !IslandState.notificationDesktopEntry && !IslandState.notificationIconFile; }
    function ignored(name): void {
        assertTrue(name+" rejects notification", !notification(name));
        assertTrue(name+" rejects OSD", !IslandState.osd("volume",.9,false));
        assertTrue(name+" no stored notification",clean());
    }
    function stageDo(ms,label,fn): void { queue.push({wait:ms,label:label,fn:fn}) }
    function setup() {
        Config.notificationTimeout=700;
        Config.osdTimeout=370;
        Config.panelEntryGrace=700; // shortened; same production ordering
        Config.panelLeaveDelay=360;
        initialTheme=control.currentThemeId; initialWallpaper=control.wallpaperCurrent; initialWorkspace=workspace.current;
        // All backend mutations below are synthetic fixture values only.
        if(testCase==="all" || testCase==="hover") {
            stageDo(100,"begin hover",()=>{IslandState.show("collapsed");away();});
            stageDo(80,"enter short",()=>assertTrue("quick enter event",centerMove()));
            stageDo(20,"exit before debounce",()=>assertTrue("quick leave event",away()));
            stageDo(220,"hover debounce",()=>mode("collapsed","120ms after transient hover remains closed"));
            stageDo(20,"enter",()=>centerMove());
            stageDo(420,"hover open",()=>{mode("expanded","actual hover opens expanded");assertTrue("outside hover motion",away());assertTrue("background click",rawClick(10,stage.height-18));});
            stageDo(500,"outside QML item",()=>{assertTrue("underlying QML item got click not overlay",underClicks===1);mode("collapsed","pointer leave collapses hover");});
            stageDo(100,"explicit CC",()=>{IslandState.show("controlCenter");});
            stageDo(420,"CC shown",()=>{mode("controlCenter","CC opens with pointer outside");ignored("explicit CC");});
            stageDo(100,"CC pin tap",()=>click("Ghim bảng điều khiển"));
            stageDo(100,"leave pinned",()=>{assertTrue("pin engaged",IslandState.pinned);away();});
            stageDo(1100,"pin holds",()=>{mode("controlCenter","pin survives pointer away");ignored("pinned CC");assertTrue("Esc QtTest delivered",key(Qt.Key_Escape));});
            stageDo(380,"pin escape",()=>{mode("collapsed","Esc dismisses pinned CC");assertTrue("Esc clears pin",!IslandState.pinned);});
        }
        if(testCase==="all" || testCase==="workspace") {
            stageDo(100,"workspace pointer out",()=>{IslandState.show("collapsed");away();});
            stageDo(100,"workspace keyboard open",()=>IslandState.show("workspacePicker"));
            stageDo(390,"workspace key nav",()=>{mode("workspacePicker","keyboard workspace initial");assertTrue("Down delivered",key(Qt.Key_Down));});
            stageDo(270,"workspace second navigation",()=>{mode("workspacePicker","workspace remains open while navigating");assertTrue("Down delivered 2",key(Qt.Key_Down));});
            stageDo(270,"workspace third navigation",()=>{mode("workspacePicker","workspace after repeated keyboard input");assertTrue("Up delivered",key(Qt.Key_Up));});
            stageDo(270,"workspace fourth navigation",()=>{mode("workspacePicker","workspace not automatically dismissed while using keyboard");assertTrue("Down delivered 3",key(Qt.Key_Down));});
            stageDo(270,"workspace continue",()=>{mode("workspacePicker","workspace keyboard activity keeps page");if(IslandState.mode==="workspacePicker") assertTrue("Enter delivered",key(Qt.Key_Return));});
            stageDo(350,"workspace terminal",()=>{mode("collapsed","keyboard workspace confirm returns collapsed");assertTrue("workspace actually changed",workspace.current!==initialWorkspace);away();});
        }

        if(testCase==="topology") {
            stageDo(100,"workspace topology open",()=>{away();IslandState.show("workspacePicker");});
            stageDo(420,"navigate to last workspace",()=>{mode("workspacePicker","topology picker open");key(Qt.Key_Down);key(Qt.Key_Down);});
            stageDo(80,"external desktop list shrinks",()=>{
                workspace.desktops=workspace.desktops.slice(0,2);
                console.log("TOPOLOGY fixture current="+workspace.current+" length="+workspace.desktops.length);
            });
            stageDo(160,"keyboard Enter after deletion",()=>{mode("workspacePicker","still open after deleting desktop");assertTrue("Enter delivered after topology change",key(Qt.Key_Return));});
            stageDo(200,"topology result",()=>{mode("collapsed","after topology change selecting should still choose a live desktop");assertTrue("workspace UUID remains one of live desktops",workspace.desktops.some(d=>d.uuid===workspace.current));});
        }

        if(testCase==="topology-identity") {
            stageDo(100,"reorder open",()=>{away();IslandState.show("workspacePicker");});
            stageDo(420,"preview stable UUID",()=>{mode("workspacePicker","reorder picker open");key(Qt.Key_Down);});
            stageDo(100,"external reorder while previewing",()=>{
                const [a,b,c,d]=workspace.desktops;
                workspace.desktops=[c,a,b,d];
            });
            stageDo(200,"Enter stable UUID",()=>{mode("workspacePicker","reorder picker stays");key(Qt.Key_Return);});
            stageDo(350,"stable UUID selected",()=>{mode("collapsed","reorder selection closes");assertTrue("selected UUID remains demo3 not index 2",workspace.current==="demo3");});
            stageDo(100,"restore fixture",()=>{workspace.desktops=[{index:0,uuid:"demo1",name:"Desktop 1"},{index:1,uuid:"demo2",name:"Desktop 2"},{index:2,uuid:"demo3",name:"Desktop 3"},{index:3,uuid:"demo4",name:"Desktop 4"}];workspace.current="demo2";IslandState.show("workspacePicker");});
            stageDo(420,"focus soon removed UUID",()=>{key(Qt.Key_Down);key(Qt.Key_Down);});
            stageDo(100,"external list deletion",()=>{workspace.desktops=workspace.desktops.slice(0,2);});
            stageDo(180,"inspect live selection",()=>{
                const picker=findType(stage,"WorkspacePickerView");
                assertTrue("picker remains live after removal",!!picker);
                const index=picker?picker.selection:-1;
                chosenAfterDelete=index>=0 && index<workspace.desktops.length ? workspace.desktops[index].uuid : "";
                removedNoSelection=!chosenAfterDelete;
                beforeDeletedEnter=workspace.current;
                key(Qt.Key_Return);
            });
            stageDo(220,"explicit recovery if removed selection invalidated",()=>{
                if(removedNoSelection){
                    mode("workspacePicker","Enter without surviving selection does not choose another desktop");
                    assertTrue("invalidated selection never silently switches",workspace.current===beforeDeletedEnter);
                    key(Qt.Key_Down);
                }else{
                    mode("collapsed","explicit live replacement selection confirms");
                    assertTrue("actual UUID equals shown live selection",workspace.current===chosenAfterDelete);
                }
            });
            stageDo(180,"after explicit arrow chooses valid UUID",()=>{
                if(removedNoSelection) {
                    const picker=findType(stage,"WorkspacePickerView");
                    const ix=picker?picker.selection:-1;
                    chosenAfterDelete=ix>=0&&ix<workspace.desktops.length?workspace.desktops[ix].uuid:"";
                    assertTrue("explicit arrow restores a live selection",!!chosenAfterDelete);
                    key(Qt.Key_Return);
                }
            });
            stageDo(350,"confirmed live selection",()=>{mode("collapsed","valid displayed row selected after topology change");assertTrue("actual selected UUID equals displayed selection after explicit input",!!chosenAfterDelete && workspace.current===chosenAfterDelete);});
        }
        if(testCase==="workspace-idle") {
            Config.panelEntryGrace=3000; Config.panelLeaveDelay=850;
            stageDo(100,"workspace idle open",()=>{away();IslandState.show("workspacePicker");});
            stageDo(450,"keyboard first activity",()=>{mode("workspacePicker","open for inactivity case");key(Qt.Key_Down);});
            stageDo(700,"keyboard second activity",()=>{key(Qt.Key_Down);});
            stageDo(1850,"wait less than entry grace since last key",()=>mode("workspacePicker","remains present during keyboard inactivity grace"));
            stageDo(2850,"wait beyond idle grace",()=>{mode("collapsed","inactivity after last key still collapses");assertTrue("no workspace changed without Enter",workspace.current===initialWorkspace);});
        }
        if(testCase==="workspace-default") {
            // Exact deployed timing; emulate keyboard shortcut with cursor on document.
            Config.panelEntryGrace=3000; Config.panelLeaveDelay=850;
            stageDo(100,"default pointer away",()=>{away();IslandState.show("workspacePicker");});
            stageDo(450,"default keyboard starts",()=>{mode("workspacePicker","opened from keyboard shortcut");key(Qt.Key_Down);});
            stageDo(700,"default key every 700ms",()=>{mode("workspacePicker","keyboard after 1150ms");key(Qt.Key_Down);});
            stageDo(700,"default key",()=>{mode("workspacePicker","keyboard after 1850ms");key(Qt.Key_Up);});
            stageDo(700,"default key",()=>{mode("workspacePicker","keyboard after 2550ms");key(Qt.Key_Down);});
            stageDo(700,"default key",()=>{mode("workspacePicker","keyboard after 3250ms");key(Qt.Key_Up);});
            stageDo(700,"default key",()=>{mode("workspacePicker","keyboard after 3950ms");key(Qt.Key_Down);});
            stageDo(700,"keyboard active beyond grace",()=>{mode("workspacePicker","still present after ~4.7 sec active keyboard navigation");if(IslandState.mode==="workspacePicker")key(Qt.Key_Return);});
            stageDo(350,"default selected",()=>{mode("collapsed","selection confirms rather than timer dismiss");assertTrue("actual workspace selected",workspace.current!==initialWorkspace);});
        }
        if(testCase==="all" || testCase==="keyboard") {
            stageDo(110,"launcher start",()=>IslandState.show("launcher"));
            stageDo(420,"type",()=>{mode("launcher","launcher open");typeText("=2+3*4");ignored("launcher calculator");});
            stageDo(150,"away during input",()=>away());
            stageDo(1250,"launcher holds",()=>{mode("launcher","launcher stays with pointer away");const result=visibleNamed(stage,"Kết quả phép tính");assertTrue("calculator result remains 14",result&&result.text==="14"); key(Qt.Key_Escape);});
            stageDo(400,"theme explicit",()=>IslandState.show("theme"));
            stageDo(420,"theme navigate",()=>{mode("theme","theme opened");assertTrue("theme arrow delivered",key(Qt.Key_Down));ignored("theme preview");away();});
            stageDo(100,"theme rapid nav",()=>{key(Qt.Key_Right);key(Qt.Key_Left);key(Qt.Key_Down);});
            stageDo(1200,"theme hold",()=>{mode("theme","theme keyboard after leave");assertTrue("theme not applied while browsing",control.currentThemeId===initialTheme);key(Qt.Key_Escape);});
            stageDo(380,"wallpaper explicit",()=>IslandState.show("wallpaper"));
            stageDo(420,"wallpaper navigate",()=>{mode("wallpaper","wallpaper open");key(Qt.Key_Right);key(Qt.Key_Right);key(Qt.Key_Left);ignored("wallpaper");away();});
            stageDo(1200,"wallpaper hold",()=>{mode("wallpaper","wallpaper after pointer leave");assertTrue("wallpaper not applied",control.wallpaperCurrent===initialWallpaper);key(Qt.Key_Escape);});
            stageDo(380,"rapid mode+Esc",()=>{IslandState.show("theme");key(Qt.Key_Escape);});
            stageDo(470,"rapid escape final",()=>{assertTrue("Esc during opening cancels new theme (not lost)",IslandState.mode!=="theme");IslandState.show("collapsed");away();});
        }

        if(testCase==="rapid-click") {
            stageDo(100,"launcher prepare",()=>{away();IslandState.show("launcher");});
            stageDo(420,"actual click theme then Esc immediately",()=>{assertTrue("Theme actual click",click("Chọn giao diện"));assertTrue("Esc delivered during theme open",key(Qt.Key_Escape));});
            stageDo(400,"theme final",()=>{assertTrue("real click+Esc during animation cancels theme",IslandState.mode==="collapsed");key(Qt.Key_Down);key(Qt.Key_Return);assertTrue("no hidden theme selection writes or page reopen",control.currentThemeId===initialTheme && IslandState.mode==="collapsed"); IslandState.show("launcher");});
            stageDo(420,"actual click wallpaper then Esc immediately",()=>{assertTrue("Wallpaper actual click",click("Hình nền"));assertTrue("Esc delivered during wallpaper open",key(Qt.Key_Escape));});
            stageDo(400,"wallpaper final",()=>{assertTrue("real click+Esc during animation cancels wallpaper",IslandState.mode==="collapsed");key(Qt.Key_Right);key(Qt.Key_Return);assertTrue("no hidden wallpaper writes or page reopen",control.wallpaperCurrent===initialWallpaper && IslandState.mode==="collapsed"); IslandState.show("expanded");});
            stageDo(420,"actual click workspace then Esc immediately",()=>{assertTrue("Workspace actual click",click("Chọn desktop"));assertTrue("Esc delivered during workspace open",key(Qt.Key_Escape));});
            stageDo(400,"workspace final",()=>{assertTrue("real click+Esc during animation cancels workspace picker",IslandState.mode==="collapsed");key(Qt.Key_Down);key(Qt.Key_Return);assertTrue("no hidden workspace switches or page reopen",workspace.current===initialWorkspace && IslandState.mode==="collapsed"); IslandState.show("expanded");});
            stageDo(420,"actual click CC then Esc immediately",()=>{assertTrue("CC actual click",click("Mở bảng điều khiển"));assertTrue("Esc delivered during CC open",key(Qt.Key_Escape));});
            stageDo(420,"CC final",()=>{assertTrue("real click+Esc during animation cancels CC",IslandState.mode==="collapsed"); IslandState.show("collapsed");});
        }
        if(testCase==="all" || testCase==="notifications") {
            stageDo(110,"notification one",()=>{lastPanel="";assertTrue("accept short notification",notification("short"));});
            stageDo(380,"short view",()=>{mode("notification","short painted");assertTrue("preview visible",hasVisibleText(stage,"Sender short") && hasVisibleText(stage,"Preview short"));assertTrue("no application label",!hasVisibleText(stage,"Synthetic Chat fixture"));});
            stageDo(30,"replace lengthy",()=>{assertTrue("accept replacement",IslandState.notifyRich("Synthetic Long fixture","Sender long","A deliberately very lengthy test of two lines containing synthetic text only; this sample continues with extra context and many words to exercise wrapping and ellipsis plus some emojis ✨✨✨ definitely more than one line of text.","org.example.Chat",""));
             assertTrue("replacement own state only",IslandState.notificationTitle==="Sender long" && !IslandState.notificationBody.includes("Preview short"));
            });
            stageDo(350,"replacement rendered",()=>{mode("notification","replacement is active");assertTrue("new title visible, old gone",hasVisibleText(stage,"Sender long")&&!hasVisibleText(stage,"Sender short"));assertTrue("width <= cap and stage",island.width <= Math.min(560,stage.width-16)+1);});
            stageDo(50,"click history",()=>click("Mở lịch sử thông báo"));
            stageDo(350,"history result",()=>{assertTrue("history signal emitted once",lastPanel==="notifications" && clean());mode("collapsed","history click collapsed preview");away();});
            stageDo(50,"notify before OSD",()=>{assertTrue("accept hidden pending",notification("pending"));IslandState.osd("volume",.4,false);});
            stageDo(190,"OSD wins",()=>mode("osd","OSD temporarily covers pending"));
            stageDo(260,"pending restore",()=>mode("notification","pending notification restores post OSD if TTL"));
            stageDo(350,"TTL clear",()=>{mode("collapsed","pending expires, no reopen");assertTrue("TTL clears payload",clean());});
            stageDo(80,"held pointer",()=>{centerMove();assertTrue("while idle pointer notification accepted",notification("held"));});
            stageDo(380,"held shown",()=>{mode("notification","held pointer banner active");});
            stageDo(650,"held TTL",()=>{mode("collapsed","expiry while pointer held suppresses re-hover");assertTrue("payload gone",clean());});
            stageDo(350,"no automatic reopen",()=>mode("collapsed","pointer still held does not reopen"));
            stageDo(40,"re-enter",()=>away());
            stageDo(100,"re-enter center",()=>centerMove());
            stageDo(500,"rehover",()=>{mode("expanded","normal rehover recovers after expiry");IslandState.show("collapsed");away();});
        }
        stageDo(200,"done",()=>{console.log("USER_BREAK_TESTS",testCase,total-failures,"/",total,"passed");Qt.exit(failures?1:0);});
        next();
    }
    function next(): void {
        if(queue.length===0)return;
        work.interval=queue[0].wait; work.start();
    }
    Timer {id:work;repeat:false; onTriggered:{
        const nextTask=queue.shift();console.log("USER_CASE",nextTask.label,"base",IslandState.baseMode,"mode",IslandState.mode,"pointer",IslandState.pointerInside);
        try{nextTask.fn()} catch(err){assertTrue("exception: "+nextTask.label+" "+err,false);}
        root.next();
    }}
    Component.onCompleted: Qt.callLater(setup)
}
