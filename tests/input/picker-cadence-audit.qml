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
    property bool showMedia: false
    readonly property var shots: ["collapsed", "expanded", "expanded-media", "controlCenter", "controlCenter-no-media", "calendar", "timer", "timer-running", "workspacePicker", "launcher", "calculator", "wallpaper", "theme", "power", "power-confirm", "notification", "osd-volume", "osd-muted", "osd-brightness"]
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
        readonly property var themeSchemes: [{id:"wallpaper:m3-monochrome",name:"Current wallpaper",source:"wallpaper",preset:"m3-monochrome",surface:"#17202b",selectable:true,colors:[]}].concat(builtinSchemes.map(entry=>{ const swatch=themeMode==="light"?entry.light:entry.dark; return {id:"builtin:"+entry.name,name:entry.name,source:"builtin",preset:entry.name,surface:swatch.surface,selectable:true,colors:swatch.colors}; }))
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
                onOpenPanel: panel => console.log("PREVIEW handoff", panel)
            }
        }
    }


    TestEvent { id: events }
    function picker(item) {
        if (!item) return null;
        if ((item.objectName==="island-theme" || item.objectName==="island-wallpaper") && item.shown) return item;
        for (const child of item.children || []) { const hit=picker(child); if (hit) return hit; }
        return null;
    }
    function collectImages(item, images) {
        if (!item) return;
        if (item.source !== undefined && item.sourceSize !== undefined && item.status !== undefined && String(item.source) !== "") {
            images.push([item,String(item.source),item.status,item.visible]);
        }
        for (const child of item.children || []) collectImages(child,images);
    }
    property var previousImages: []
    property var allSamples: []
    property var eventRecords: []
    property int failures: 0
    property real started: 0
    property real prior: 0
    property int next: 0
    property string label: "warmup"
    property int themeExpected: 0
    property int wallpaperExpected: 2
    property var timeline: [
        [450,"theme-open","show","theme"],
        [1080,"theme-one-forward","step",1],
        [1660,"theme-one-reverse","step",-1],
        [2230,"theme-burst-start","step",-1],
        [2290,"theme-burst-2","step",-1],
        [2350,"theme-burst-3","step",1],
        [2410,"theme-burst-4","step",1],
        [2470,"theme-burst-5","step",1],
        [2530,"theme-burst-6","step",-1],
        [2590,"theme-burst-7","step",-1],
        [2650,"theme-burst-last","step",1],
        [3130,"theme-burst-settled","check",0],
        [3180,"theme-key","key",Qt.Key_Down],
        [3240,"theme-wheel","wheel",-120],
        [3300,"theme-key-reverse","key",Qt.Key_Up],
        [3350,"theme-wheel-reverse","wheel",120],
        [3770,"theme-input-settled","check",0],
        [3820,"wallpaper-open","show","wallpaper"],
        [4460,"wallpaper-one-forward","step",1],
        [5050,"wallpaper-one-reverse","step",-1],
        [5590,"wallpaper-burst-start","step",1],
        [5650,"wallpaper-burst-2","step",1],
        [5710,"wallpaper-burst-3","step",1],
        [5770,"wallpaper-burst-4","step",-1],
        [5830,"wallpaper-burst-5","step",-1],
        [5890,"wallpaper-burst-6","step",-1],
        [5950,"wallpaper-burst-7","step",1],
        [6010,"wallpaper-burst-last","step",-1],
        [6490,"wallpaper-burst-settled","check",0],
        [6540,"wallpaper-key","key",Qt.Key_Right],
        [6600,"wallpaper-wheel","wheel",-120],
        [6660,"wallpaper-key-reverse","key",Qt.Key_Left],
        [6710,"wallpaper-wheel-reverse","wheel",120],
        [7130,"wallpaper-input-settled","check",0],
        [7180,"collapse","show","collapsed"],
        [7730,"closed-resources","check",0],
        [7790,"cold-launcher","show","launcher"],
        [8380,"end","check",0]
    ]
    function logFailure(message) { failures++; console.error("AUDIT_ERROR",message); }
    function imageSnapshot(item) {
        const now=[];
        collectImages(item,now);
        const retained=now.filter(entry=>previousImages.some(prev=>prev[0]===entry[0] && prev[1]===entry[1])).length;
        const snapshot=[now.length,now.filter(x=>x[2]===Image.Ready).length,now.filter(x=>x[3]).length,retained,now.map(x=>x[1])];
        previousImages=now;
        return snapshot;
    }
    function dispatch(action, elapsed) {
        const [when,name,kind,value]=action;
        label=name;
        const p=picker(stage);
        let before=p?.previewId||p?.focusedPath||"", delta=0;
        if (kind==="show") IslandState.show(value);
        else if (kind==="check") {}
        else if (!p) logFailure("no shown picker at "+name);
        else {
            if (kind==="step") { delta=value; p.step(delta); }
            else if (kind==="key") {delta=value===Qt.Key_Left||value===Qt.Key_Up?-1:1; if (!events.keyClick(value,Qt.NoModifier,0)) logFailure("keyClick failed: "+name);}
            else if (kind==="wheel") {delta=value<0?1:-1;if (!events.mouseWheel(p,p.width/2,p.height/2,Qt.NoButton,Qt.NoModifier,0,value,0)) logFailure("wheel failed: "+name);}
            if (p.objectName==="island-theme") themeExpected=(themeExpected+delta+control.themeSchemes.length)%control.themeSchemes.length;
            else wallpaperExpected=(wallpaperExpected+delta+control.wallpapers.length)%control.wallpapers.length;
        }
        // Test logical selection without requiring a visual animation to settle.
        if (p && kind!=="show") {
            if (p.objectName==="island-theme" && p.previewId!==control.themeSchemes[themeExpected].id) logFailure("theme target "+p.previewId+" expected "+control.themeSchemes[themeExpected].id+" at "+name);
            else if (p.objectName==="island-wallpaper" && p.focusedPath!==control.wallpapers[wallpaperExpected].path) logFailure("wallpaper target "+p.focusedPath+" expected "+control.wallpapers[wallpaperExpected].path+" at "+name);
        }
        if (control.currentThemeId !== "wallpaper:m3-monochrome" || control.configuredThemeId !== "wallpaper:m3-monochrome" || control.wallpaperCurrent !== "demo-night") logFailure("browsing persisted setting at "+name);
        eventRecords.push([name,elapsed,Date.now()-started,before,p?.previewId||p?.focusedPath||"",imageSnapshot(stage)]);
    }
    FrameAnimation {
        running: true
        onTriggered: {
            const now=Date.now();
            if (!root.started) { root.started=now; root.prior=now; return; }
            const elapsed=now-root.started;
            root.allSamples.push([elapsed,now-root.prior,frameTime*1000,root.label]);
            root.prior=now;
            if (root.next<root.timeline.length && elapsed>=root.timeline[root.next][0]) root.dispatch(root.timeline[root.next++],elapsed);
            if(elapsed>=8900) {
                console.log("AUDIT_EVENTS",JSON.stringify(root.eventRecords));
                console.log("AUDIT_SAMPLES",JSON.stringify(root.allSamples));
                console.log("AUDIT_RESULT",root.failures===0?"PASS":"FAIL","failures",root.failures);
                Qt.exit(root.failures===0?0:1);
            }
        }
    }
}
