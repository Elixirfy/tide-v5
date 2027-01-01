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
    property real startTime: 0
    property real previousTime: 0
    property int phase: 0
    property var samples: []
    readonly property int endMs: 6600
    readonly property var timeline: [
        {ms:250,name:"open-theme",mode:"theme"},
        {ms:800,name:"theme-forward",key:Qt.Key_Down,expect:"builtin:Ayu"},
        {ms:1310,name:"theme-reverse",key:Qt.Key_Up,expect:"wallpaper:m3-monochrome"},
        {ms:1800,name:"theme-burst-1",key:Qt.Key_Right,expect:"builtin:Ayu"},
        {ms:1880,name:"theme-burst-2",key:Qt.Key_Right,expect:"builtin:Catppuccin"},
        {ms:1960,name:"theme-burst-reverse",key:Qt.Key_Left,expect:"builtin:Ayu"},
        {ms:2040,name:"theme-burst-wheel",wheel:-120,expect:"builtin:Catppuccin"},
        {ms:2120,name:"theme-burst-wheel-reverse",wheel:120,expect:"builtin:Ayu"},
        {ms:2660,name:"theme-second-settled",expect:"builtin:Ayu"},
        {ms:3000,name:"open-wallpaper",mode:"wallpaper"},
        {ms:3550,name:"wallpaper-forward",key:Qt.Key_Right,expect:"demo-pines"},
        {ms:4060,name:"wallpaper-reverse",key:Qt.Key_Left,expect:"demo-night"},
        {ms:4550,name:"wallpaper-burst-1",key:Qt.Key_Right,expect:"demo-pines"},
        {ms:4630,name:"wallpaper-burst-2",key:Qt.Key_Right,expect:"demo-water"},
        {ms:4710,name:"wallpaper-burst-reverse",key:Qt.Key_Left,expect:"demo-pines"},
        {ms:4790,name:"wallpaper-burst-wheel",wheel:-120,expect:"demo-water"},
        {ms:4870,name:"wallpaper-burst-wheel-reverse",wheel:120,expect:"demo-pines"},
        {ms:5420,name:"wallpaper-second-settled",expect:"demo-pines"},
        {ms:5700,name:"wallpaper-enter",key:Qt.Key_Return},
        {ms:6000,name:"wallpaper-escape",key:Qt.Key_Escape}
    ]
    property int failures: 0
    function check(ok,label): void { if (!ok) { ++failures; console.error("GEOMETRY_FAIL",label) } }
    function findItem(item,predicate) {
        if (!item || !item.visible || !item.enabled || item.opacity<0.01) return null
        if (predicate(item)) return item
        for (const child of item.children||[]) { const hit=findItem(child,predicate); if (hit) return hit }
        return null
    }
    function picker() {
        return findItem(stage,item=>item.objectName==="island-theme" || item.objectName==="island-wallpaper")
    }
    function grabGeometry(item,p,out) {
        if (!item || !item.visible || item.opacity<0.01) return
        // Supports both legacy slots and stable identified delegates. Each result is
        // backed by its actual scene coordinates, not target index or model prediction.
        const key = geometryKey(item,p)
        if (key && item.width>0 && item.height>0) {
            const a=item.mapToItem(stage,0,0), b=item.mapToItem(stage,item.width,item.height)
            const round=value=>Math.round(value*100)/100
            out.push({key:key, name:item.objectName, x:round(a.x),y:round(a.y),w:round(b.x-a.x),h:round(b.y-a.y),op:round(item.opacity),vi:item.virtualIndex,distance:item.carouselDistance,emphasis:item.emphasis,visualScale:item.visualScale})
            if (item.objectName==="theme-carousel-card" || item.objectName==="wallpaper-carousel-card") return
        }
        for (const child of item.children||[]) grabGeometry(child,p,out)
    }
    function geometryKey(item,p) {
        if (item.objectName === "theme-carousel-card") return item.scheme?.id || ""
        if (item.objectName === "wallpaper-carousel-card") return item.entry?.path || ""
        if (item.scheme?.id && (typeof item.modelData === "number" || item.objectName.startsWith("theme-"))) return item.scheme.id
        if (item.entry?.path && (typeof item.modelData === "number" || item.objectName.startsWith("wallpaper-"))) return item.entry.path
        if (p.objectName==="island-theme" && item.Accessible.name===ExpectedLabels.label("Áp dụng bản xem trước")) return p.previewId
        return ""
    }
    function trigger(event,t): void {
        if(event.mode) IslandState.show(event.mode)
        else if(event.key!==undefined) check(events.keyClick(event.key,Qt.NoModifier,0),"key "+event.name)
        else if(event.wheel!==undefined) {
            const p=picker(); check(!!p&&events.mouseWheel(p,p.width/2,p.height/2,Qt.NoButton,Qt.NoModifier,0,event.wheel,0),"wheel "+event.name)
        }
        const p=picker(),preview=p?.previewId||p?.focusedPath
        if (event.expect) check(preview===event.expect,"selection "+event.name+" expected="+event.expect+" actual="+preview)
        if (event.name!=="wallpaper-enter"&&event.name!=="wallpaper-escape") check(control.wallpaperCurrent==="demo-night","no wallpaper commit "+event.name)
        if (event.name==="wallpaper-enter"||event.name==="wallpaper-escape") check(control.wallpaperCurrent==="demo-pines","expected exact committed path "+event.name)
        check(control.currentThemeId==="wallpaper:m3-monochrome"&&control.configuredThemeId==="wallpaper:m3-monochrome","palette never committed "+event.name)
        console.log("GEOMETRY_EVENT",event.name,t,preview||"",IslandState.mode,control.wallpaperCurrent)
    }
    FrameAnimation {
        running:true
        onTriggered: {
            const now=Date.now()
            if(!root.startTime){root.startTime=now;root.previousTime=now;return}
            const elapsed=now-root.startTime
            while(root.phase<root.timeline.length && elapsed>=root.timeline[root.phase].ms) root.trigger(root.timeline[root.phase++],elapsed)
            const p=root.picker(), cards=[]
            if(p) root.grabGeometry(p,p,cards)
            // sampled before next animation step; collect and log in one final batch
            root.samples.push({t:elapsed, dt:now-root.previousTime, frame:frameTime*1000, page:p?.objectName||"", preview:p?.previewId||p?.focusedPath||"",visualPosition:p?.visualPosition,visualDestination:p?.visualDestination,moving:p?.carouselMoving,cards:cards})
            root.previousTime=now
            if(elapsed>=root.endMs) {
                console.log("GEOMETRY_SAMPLES",JSON.stringify(root.samples))
                console.log("GEOMETRY_RESULT",root.failures?"FAIL":"PASS","failures",root.failures,"samples",root.samples.length)
                Qt.exit(root.failures?1:0)
            }
        }
    }
}
