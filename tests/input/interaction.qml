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
    function runStep(): void {
        switch (phase++) {
        case 0:
            assertTrue("QtTest hover delivered",events.mouseMove(stage,640,24,20,Qt.NoButton,Qt.NoModifier)); break
        case 1:
            assertTrue("Hover opened Island",IslandState.mode === "expanded"); click("Desktop 3"); break
        case 2:
            assertTrue("Workspace pill changed active",workspace.current === "demo3"); click("Chọn desktop"); break
        case 3:
            assertTrue("Workspace picker opened",IslandState.mode === "workspacePicker"); click("Desktop 1"); break
        case 4:
            assertTrue("Workspace picker switched and collapsed",workspace.current === "demo1" && IslandState.mode === "collapsed");
            assertTrue("QtTest expand click",events.mouseClick(stage,640,24,Qt.LeftButton,Qt.NoModifier,20)); break
        case 5:
            click("Chọn desktop"); break
        case 6:
            assertTrue("Picker keyboard Down delivered",key(Qt.Key_Down)); assertTrue("Picker keyboard Enter delivered",key(Qt.Key_Return)); break
        case 7:
            assertTrue("Picker keyboard switched to next desktop",workspace.current === "demo2" && IslandState.mode === "collapsed");
            assertTrue("QtTest expand click",events.mouseClick(stage,640,24,Qt.LeftButton,Qt.NoModifier,20)); break
        case 8: lastPanel=""; click("Hình nền"); break
        case 9:
            assertTrue("Overview wallpaper opens Tide picker, not a native handoff",IslandState.mode==="wallpaper"&&lastPanel===""); click("Quay lại"); break
        case 10:
            assertTrue("Direct wallpaper Back restores overview",IslandState.mode==="expanded"&&lastPanel===""); click("Tạm dừng Preview track"); break
        case 11:
            assertTrue("Media card paused",!media.playing); click("Phát Preview track"); break
        case 12:
            assertTrue("Media card resumed",media.playing); click("Tạm dừng Preview track",0.5,Qt.RightButton); break
        case 13:
            assertTrue("Media next track",media.title === "Next preview track"); click("Mở ứng dụng hoặc máy tính"); break
        case 14:
            assertTrue("Launcher opened",IslandState.mode === "launcher"); typeText("=2+3*4"); break
        case 15: {
            const result = visibleNamed(stage,"Kết quả phép tính")
            assertTrue("Calculator typed query returns 14",result && result.text === "14")
            assertTrue("Launcher Escape delivered",key(Qt.Key_Escape)); break
        }
        case 16:
            assertTrue("Launcher Escape collapsed or returned",IslandState.mode === "collapsed" || IslandState.mode === "expanded")
            if (IslandState.mode === "collapsed") assertTrue("QtTest expand click",events.mouseClick(stage,640,24,Qt.LeftButton,Qt.NoModifier,20)); break
        case 17:
            assertTrue("Island expanded again",IslandState.mode === "expanded"); click("Mở ứng dụng hoặc máy tính"); break
        case 18:
            typeText("Tide Preview Test"); break
        case 19:
            assertTrue("Launcher search filters to isolated test entry",!!visibleNamed(stage,"Tide Preview Test") && !visibleNamed(stage,"Kitty"));
            click("Tide Preview Test"); break
        case 20:
            assertTrue("Safe fixture launch collapsed or returned",IslandState.mode === "collapsed" || IslandState.mode === "expanded");
            if (IslandState.mode === "collapsed") assertTrue("QtTest expand click",events.mouseClick(stage,640,24,Qt.LeftButton,Qt.NoModifier,20)); break
        case 21:
            click("Mở lịch"); break
        case 22:
            assertTrue("Calendar page selected",IslandState.mode === "calendar"); click("Tháng sau"); break
        case 23: {
            const month = visibleNamed(stage,"Về tổng quan"); assertTrue("Calendar month navigation",month && month.text.includes("2027") && month.text.toLowerCase().includes(Qt.locale().monthName(1, Locale.LongFormat).toLowerCase())); click("Về tổng quan"); break
        }
        case 24:
            assertTrue("Calendar returns overview", IslandState.mode === "expanded"); click("Hẹn giờ"); break
        case 25:
            assertTrue("Timer page selected",IslandState.mode === "timer"); click("1 phút"); break
        case 26:
            assertTrue("Timer preset selected", countdown.durationSeconds === 60); click("Bắt đầu"); break
        case 27:
            assertTrue("Timer is running",countdown.running); click("Tạm dừng"); break
        case 28:
            assertTrue("Timer paused",!countdown.running); click("Đặt lại"); break
        case 29:
            assertTrue("Timer reset",countdown.formatted === "01:00");
            if (visibleNamed(stage,"Tổng quan")) click("Tổng quan"); else if (visibleNamed(stage,"Quay lại")) click("Quay lại");
            else { assertTrue("Timer Escape delivered", key(Qt.Key_Escape)); }
            break
        case 30:
            if (IslandState.mode === "collapsed") assertTrue("QtTest expand click",events.mouseClick(stage,640,24,Qt.LeftButton,Qt.NoModifier,20)); break
        case 31:
            assertTrue("Timer returned or reopened overview",IslandState.mode === "expanded"); click("Mở bảng điều khiển"); break
        case 32:
            assertTrue("Control Center selected",IslandState.mode === "controlCenter"); click("Wi-Fi"); break
        case 33:
            assertTrue("Wi-Fi toggled in fixture",!network.wifiEnabled); click("Âm thanh"); break
        case 34:
            assertTrue("Mute toggled",audio.muted); click("Yên lặng"); break
        case 35:
            assertTrue("DND toggled in fixture",control.dndEnabled); click("Ánh sáng đêm"); break
        case 36:
            assertTrue("Night light toggled in fixture",control.nightLightEnabled); click("Bật hoặc tắt mic"); assertTrue("Mic toggled in fixture",audio.micMuted); click("Âm lượng",0.30); break
        case 37:
            assertTrue("Audio slider changed fixture",audio.volume > 0.15 && audio.volume < 0.45); click("Độ sáng",0.43); break
        case 38:
            assertTrue("Brightness slider changed fixture",brightness.level > 0.30 && brightness.level < 0.60); click("Ghim bảng điều khiển"); break
        case 39:
            assertTrue("Control Center pinned",IslandState.pinned); click("Bỏ ghim bảng điều khiển"); break
        case 40:
            assertTrue("Control Center unpinned",!IslandState.pinned); assertTrue("QtTest move away delivered", events.mouseMove(stage,100,690,20,Qt.NoButton,Qt.NoModifier)); break
        case 41: break
        case 42:
            assertTrue("Pointer leave collapsed",IslandState.mode === "collapsed"); assertTrue("QtTest collapsed click delivered",events.mouseClick(stage,640,24,Qt.LeftButton,Qt.NoModifier,20)); break
        case 43:
            assertTrue("Collapsed click expands",IslandState.mode === "expanded"); click("Mở ứng dụng hoặc máy tính"); break
        case 44: click("Chọn giao diện"); break
        case 45:
            assertTrue("Native theme page opened",IslandState.mode === "theme"); assertTrue("QtTest Tab mode",key(Qt.Key_Tab)); assertTrue("QtTest preview Light",key(Qt.Key_Right)); assertTrue("QtTest explicit mode apply",key(Qt.Key_Return)); break
        case 46:
            assertTrue("Theme selection changed fixture",control.themeConfiguredMode === "light"); assertTrue("QtTest Tab mode",key(Qt.Key_Tab)); assertTrue("QtTest preview Auto",key(Qt.Key_Right)); assertTrue("QtTest explicit mode apply",key(Qt.Key_Return)); break
        case 47:
            assertTrue("Automatic theme selected fixture",control.themeConfiguredMode === "auto"); assertTrue("QtTest preview scheme",key(Qt.Key_Down)); assertTrue("QtTest explicit scheme apply",key(Qt.Key_Return)); break
        case 48:
            assertTrue("Named scheme selection updates only fixture",control.currentThemeId === "builtin:Ayu"); click("Quay lại"); break
        case 49:
            assertTrue("Theme page returned to launcher",IslandState.mode === "launcher"); click("Menu nguồn"); break
        case 50:
            assertTrue("Native power page opened",IslandState.mode === "power"); click("Tắt máy"); break
        case 51:
            assertTrue("Power confirmation required without executing",control.lastSession === "" && !!visibleNamed(stage,"Xác nhận")); click("Hủy"); break
        case 52:
            assertTrue("Power confirmation canceled safely",control.lastSession === "" && !visibleNamed(stage,"Xác nhận")); click("Ngủ"); break
        case 53:
            assertTrue("Suspend confirmation present without executing",control.lastSession === "" && !!visibleNamed(stage,"Xác nhận")); click("Xác nhận"); break
        case 54:
            assertTrue("Confirmed action invokes only fixture session",control.lastSession === "suspend" && IslandState.mode === "collapsed");
            assertTrue("QtTest expand click",events.mouseClick(stage,640,24,Qt.LeftButton,Qt.NoModifier,20)); break
        case 55: click("Mở ứng dụng hoặc máy tính"); break
        case 56: click("Hình nền"); break
        case 57:
            assertTrue("Native wallpaper carousel opened",IslandState.mode === "wallpaper"); click("Chọn hình nền Dunes · demo"); break
        case 58: click("Áp dụng"); break
        case 59:
            assertTrue("Wallpaper apply changed only fixture",control.wallpaperCurrent === "demo-dunes"); lastPanel=""; click("Wallhaven"); break
        case 60:
            assertTrue("Wallhaven from wallpaper page emitted action",lastPanel === "wallhaven");
            IslandState.show("collapsed"); lastPanel="";
            assertTrue("Fixture app notification accepted",IslandState.notifyRich("Demo Mail","Minh","Hẹn gặp lúc 12:30 ✨ <custom> &lt;tag&gt;","org.example.Chat","")); break
        case 61:
            assertTrue("Notification summary/body visible",IslandState.mode === "notification" && hasVisibleText(stage,"Minh") && hasVisibleText(stage,"Hẹn gặp lúc 12:30") && hasVisibleText(stage,"<custom> &lt;tag&gt;"));
            assertTrue("Application name is not a visible label",!hasVisibleText(stage,"Demo Mail"));
            click("Mở lịch sử thông báo"); break
        case 62:
            assertTrue("Notification history handoff clears all preview text",lastPanel === "notifications" && !IslandState.notificationActive && !IslandState.notificationTitle && !IslandState.notificationBody);
            assertTrue("Second fixture notification accepted",IslandState.notify("Demo Calendar","","")); break
        case 63:
            assertTrue("App-only fallback visible with no app label",IslandState.mode === "notification" && !hasVisibleText(stage,"Demo Calendar") && !IslandState.notificationTitle && !IslandState.notificationBody);
            click("Ẩn thông báo trên Island"); break
        case 64:
            assertTrue("Dismiss clears only Island notification preview",!IslandState.notificationActive && IslandState.mode === "collapsed");
            console.log("INTERACTION TESTS:",total-failures,"/",total,"passed"); Qt.exit(failures ? 1 : 0); break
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
