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
        property int percent: 100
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
    function findObject(item, name) {
        if (!item || !item.visible || !item.enabled || item.opacity === 0) return null
        if (item.objectName === name && item.width > 0 && item.height > 0) return item
        for (const child of item.children || []) { const found=findObject(child,name); if (found) return found; }
        return null
    }
    function clickObject(name) {
        const item=findObject(stage,name)
        assertTrue("direct control " + name, !!item)
        if (item) assertTrue("direct click " + name,events.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,20))
    }
    function labels(item, out) {
        if (!item || !item.visible || item.opacity === 0) return
        if (typeof item.text === "string" && item.text.length && item.font) out.push(item)
        for (const child of item.children || []) labels(child,out)
    }
    function layoutAudit() {
        const ids=["overview-search","overview-wallpaper","overview-theme","overview-timer","overview-controls"]
        let prior=0;
        for (const name of ids) {
            const item=findObject(stage,name), texts=[]
            assertTrue("visible overview "+name,!!item)
            if (!item) continue
            const pos=item.mapToItem(stage,0,0)
            assertTrue("bounded control "+name,pos.x>=0 && pos.x>=prior-0.2 && pos.x+item.width<=stage.width && pos.y+item.height<=stage.height)
            prior=pos.x+item.width
            labels(item,texts)
            assertTrue("visible caption "+name,texts.length>0)
            for (const t of texts) {
                console.log("NAVLABEL",name,t.text,t.font.family,t.font.pixelSize,Math.round(t.width),Math.round(t.contentWidth),t.truncated)
                assertTrue("caption readable "+name,t.font.pixelSize>=12 && !t.truncated)
            }
        }
        assertTrue("overview no native Wallhaven",!visibleNamed(stage,"Wallhaven"))
    }
    function runStep(): void {
        switch (phase++) {
        case 0: assertTrue("hover",events.mouseMove(stage,stage.width/2,24,20,Qt.NoButton,Qt.NoModifier)); break
        case 1: assertTrue("expanded",IslandState.mode==="expanded"); layoutAudit(); clickObject("overview-wallpaper"); break
        case 2: assertTrue("direct wallpaper",IslandState.mode==="wallpaper" && lastPanel===""); assertTrue("wallpicker focus",key(Qt.Key_Right)); assertTrue("wallpicker Escape",key(Qt.Key_Escape)); break
        case 3: assertTrue("wallpaper Escape returns overview",IslandState.mode==="expanded"); clickObject("overview-theme"); break
        case 4: assertTrue("direct theme",IslandState.mode==="theme" && lastPanel===""); assertTrue("theme Escape",key(Qt.Key_Escape)); break
        case 5: assertTrue("theme Escape returns overview",IslandState.mode==="expanded"); clickObject("overview-search"); break
        case 6: assertTrue("direct launcher",IslandState.mode==="launcher" && lastPanel===""); const input=visibleNamed(stage,"Tìm ứng dụng hoặc nhập phép tính bắt đầu bằng dấu bằng"); assertTrue("automatic search focus",input && input.activeFocus); assertTrue("Tab tools",key(Qt.Key_Tab)); break
        case 7: {
            const wall=visibleNamed(stage,"Hình nền"); assertTrue("Tab first Wallpaper tool",wall && wall.activeFocus); assertTrue("keyboard activate wallpaper",key(Qt.Key_Return)); break
        }
        case 8: assertTrue("keyboard entered wallpaper",IslandState.mode==="wallpaper" && !lastPanel); assertTrue("Esc wallpaper",key(Qt.Key_Escape)); break
        case 9: assertTrue("launcher parent respected",IslandState.mode==="launcher"); click("Chọn giao diện"); break
        case 10: assertTrue("launcher theme opened",IslandState.mode==="theme"); click("Quay lại"); break
        case 11: assertTrue("theme back launcher",IslandState.mode==="launcher"); click("Wallhaven"); break
        case 12: assertTrue("one explicit external Wallhaven",lastPanel==="wallhaven"); IslandState.show("expanded"); lastPanel=""; break
        case 13: clickObject("overview-controls"); break
        case 14: {
            assertTrue("local controls remain inside",IslandState.mode==="controlCenter" && !lastPanel);
            const networkLink=visibleNamed(stage,I18n.tr("Open network settings"));
            assertTrue("native network secondary link described",networkLink && networkLink.Accessible.description===I18n.tr("Opens Noctalia"));
            const texts=[];
            if (networkLink) labels(networkLink,texts);
            assertTrue("native network secondary arrow visible",texts.some(t=>t.text==="↗"));
            const before=network.wifiEnabled;
            click(I18n.tr("Open network settings"));
            assertTrue("network settings opens only explicit native link",lastPanel==="network"&&network.wifiEnabled===before);
            lastPanel="";
            click("Quay lại"); break
        }
        case 15: assertTrue("controls back",IslandState.mode==="expanded"); clickObject("overview-timer"); break
        case 16: assertTrue("local timer",IslandState.mode==="timer" && !lastPanel); IslandState.show("expanded"); break
        case 17: clickObject("overview-theme"); assertTrue("Esc during morph delivered",key(Qt.Key_Escape)); break
        case 18: assertTrue("Esc during morph collapses",IslandState.mode==="collapsed"); IslandState.show("theme"); break
        case 19: assertTrue("direct keyboard theme page",IslandState.mode==="theme"); assertTrue("direct theme Escape delivered",key(Qt.Key_Escape)); break
        case 20: assertTrue("direct theme returns to collapsed desktop",IslandState.mode==="collapsed"); IslandState.show("wallpaper"); break
        case 21: assertTrue("direct keyboard wallpaper page",IslandState.mode==="wallpaper"); assertTrue("direct wallpaper Escape delivered",key(Qt.Key_Escape)); break
        case 22: assertTrue("direct wallpaper returns to collapsed desktop",IslandState.mode==="collapsed"); console.log("INTERACTION TESTS:",total-failures,"/",total,"passed"); Qt.exit(failures?1:0); break
        }
    }
    Timer {
        interval: 520
        repeat: true
        running: true
        onTriggered: {
            try { root.runStep() }
            catch (err) { console.error("INTERACTION TEST ERROR", root.phase, err); Qt.exit(1) }
        }
    }
}
