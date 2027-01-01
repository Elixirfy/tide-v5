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
        property var themeSchemes: [{id:"wallpaper:m3-monochrome",name:"Current wallpaper",source:"wallpaper",preset:"m3-monochrome",surface:"#17202b",selectable:true,colors:[]}].concat(builtinSchemes.map(entry=>{ const swatch=themeMode==="light"?entry.light:entry.dark; return {id:"builtin:"+entry.name,name:entry.name,source:"builtin",preset:entry.name,surface:swatch.surface,selectable:true,colors:swatch.colors}; }))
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


    property var sizes: [0,1,2,3,4,5,60]
    property int phase: 0
    property int sizeIndex: 0
    property int stageStep: 0
    property int failures: 0
    property var originalThemes: []
    property var originalWalls: []
    property var records: []
    property var targets: []
    property int expected: -1
    function picker(item) {
        if (!item) return null;
        if ((item.objectName==="island-theme" || item.objectName==="island-wallpaper") && item.shown) return item;
        for (const child of item.children || []) { const hit=picker(child); if (hit) return hit; }
        return null;
    }
    function collectImages(item, images) {
        if (!item) return;
        if (item.source !== undefined && item.sourceSize !== undefined && item.status !== undefined && String(item.source) !== "") images.push([String(item.source),item.status,item.visible]);
        for (const child of item.children || []) collectImages(child,images);
    }
    function fail(message) { failures++; console.error("CARDINALITY_ERROR",message); }
    function setSize(n) {
        const arr=[];
        if (phase===0) {
            for(let k=0;k<n;k++) {
                const source=originalThemes[k%originalThemes.length];
                arr.push({id:k===0?control.currentThemeId:"synthetic-scheme"+k,name:k===0?"Wallpaper colors":"Theme "+k,source:source.source,preset:source.preset,surface:source.surface,selectable:source.selectable,colors:source.colors});
            }
            control.themeSchemes=arr;
        } else {
            for(let k=0;k<n;k++) arr.push({path:k===0?control.wallpaperCurrent:"synthetic-wall"+k,name:"Wallpaper "+k,url:Qt.resolvedUrl("picker-audit-fixtures/"+k+".svg")});
            control.wallpapers=arr;
        }
        targets=arr.map(x=>phase===0?x.id:x.path);
    }
    function selection(p) { return phase===0?p.previewId:p.focusedPath; }
    function check(p, n, label) {
        if (!p) { fail("no active picker at "+label); return; }
        if ((n===0 && selection(p)!=="") || (n>0 && selection(p)!==targets[expected])) fail("target at "+label+" n="+n+" expected "+targets[expected]+" got "+selection(p));
        const imgs=[];
        collectImages(stage,imgs);
        const type=phase===0?"theme":"wallpaper";
        const pos = p.visualPosition;
        const dest = p.visualDestination;
        if (dest !== undefined && n && ((dest % n + n) % n) !== expected) fail("visual destination " + dest + " disagrees with logical index "+expected+" at "+label+" n="+n);
        if (pos !== undefined && label==="settled" && (Math.abs(pos-dest)>.01 || p.carouselMoving)) fail("visual carousel not settled at "+dest+" actual "+pos+" n="+n);
        records.push([type,n,label,selection(p),imgs.length,imgs.filter(e=>e[1]===Image.Ready).length,imgs.filter(e=>e[2]).length,(new Set(imgs.map(e=>e[0]))).size,pos ?? null,dest ?? null]);
    }
    function tick() {
        const n=sizes[sizeIndex], p=picker(stage);
        if(stageStep===0){
            setSize(n);
        } else if(stageStep===1) {
            if (!p) { fail("picker unavailable"); return; }
            // A model refresh may preserve a valid existing focus, not always first.
            expected=targets.indexOf(selection(p));
            if(n && expected<0) fail("invalid initial selection n="+n);
            check(p,n,"initial");
        } else if(stageStep>=2 && stageStep<=9 && p) {
            const delta=[1,1,-1,-1,-1,1,-1,1][stageStep-2];
            if(n>1) expected=(expected+delta+n)%n;
            p.step(delta);
            check(p,n,"step"+stageStep);
        } else if (stageStep===19) {
            check(p,n,"settled");
            stageStep=-1;
            sizeIndex++;
            if(sizeIndex>=sizes.length) {
                sizeIndex=0;
                phase++;
                if(phase===1) { IslandState.show("wallpaper"); sequence.stop(); boot.start(); }
                else {
                    IslandState.show("collapsed");
                    ending.start();
                    sequence.stop();
                    return;
                }
            }
        }
        stageStep++;
        if (control.currentThemeId !== "wallpaper:m3-monochrome" || control.configuredThemeId !== "wallpaper:m3-monochrome" || control.wallpaperCurrent !== "demo-night") fail("browsing modified persistent selection");
    }
    Timer { id: ending; interval:650; onTriggered:{
        const imgs=[]; collectImages(stage,imgs);
        console.log("CARDINALITY_CLOSED",JSON.stringify(imgs));
        console.log("CARDINALITY_RECORDS",JSON.stringify(root.records));
        console.log("CARDINALITY_RESULT",root.failures===0?"PASS":"FAIL","failures",root.failures);
        Qt.exit(root.failures===0?0:1);
    } }
    Timer { id: sequence; interval:48; repeat:true; onTriggered: root.tick() }
    Timer { interval:650; running:true; onTriggered:{ root.originalThemes=control.themeSchemes; root.originalWalls=control.wallpapers; IslandState.show("theme"); boot.start(); } }
    Timer { id: boot; interval:650; onTriggered: sequence.start() }
}
