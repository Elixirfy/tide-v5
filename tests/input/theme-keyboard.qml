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
        property int schemeActionCount: 0
        property string lastSchemeAction: ""
        property int modeActionCount: 0
        property string lastModeAction: ""
        property string currentThemeId: "wallpaper:m3-monochrome"
        property string configuredThemeId: "wallpaper:m3-monochrome"
        readonly property var builtinSchemes: [{"name":"Ayu","dark":{"surface":"#0b0e14","colors":["#e6b450","#aad94c","#39bae6","#d95757"]},"light":{"surface":"#f8f9fa","colors":["#ff8f40","#86b300","#55b4d4","#e65050"]}},{"name":"Catppuccin","dark":{"surface":"#1e1e2e","colors":["#cba6f7","#fab387","#94e2d5","#f38ba8"]},"light":{"surface":"#eff1f5","colors":["#8839ef","#fe640b","#40a02b","#d20f39"]}},{"name":"Dracula","dark":{"surface":"#282a36","colors":["#bd93f9","#ff79c6","#8be9fd","#ff5555"]},"light":{"surface":"#f8f8f2","colors":["#8332f4","#ff1399","#0398b9","#ff5555"]}},{"name":"Eldritch","dark":{"surface":"#212337","colors":["#37f499","#04d1f9","#a48cf2","#f16c75"]},"light":{"surface":"#f0f3f4","colors":["#fb5bb6","#0ad6ff","#8a69f7","#fb5b66"]}},{"name":"Gruvbox","dark":{"surface":"#282828","colors":["#b8bb26","#fabd2f","#83a598","#fb4934"]},"light":{"surface":"#fbf1c7","colors":["#98971a","#d79921","#458588","#cc241d"]}},{"name":"Kanagawa","dark":{"surface":"#1f1f28","colors":["#76946a","#c0a36e","#7e9cd8","#c34043"]},"light":{"surface":"#f2ecbc","colors":["#6f894e","#77713f","#4d699b","#c84053"]}},{"name":"Noctalia","dark":{"surface":"#15162e","colors":["#f7e9a8","#b3b8ed","#a0ddc0","#ed8296"]},"light":{"surface":"#dcddea","colors":["#5058b1","#555e88","#3b4168","#a53c59"]}},{"name":"Nord","dark":{"surface":"#2e3440","colors":["#8fbcbb","#88c0d0","#5e81ac","#bf616a"]},"light":{"surface":"#eceff4","colors":["#5e81ac","#64adc2","#6fa9a8","#bf616a"]}},{"name":"Rosé Pine","dark":{"surface":"#191724","colors":["#ebbcba","#9ccfd8","#31748f","#eb6f92"]},"light":{"surface":"#fffaf3","colors":["#d7827e","#56949f","#286983","#b4637a"]}},{"name":"Tokyo-Night","dark":{"surface":"#1a1b26","colors":["#7aa2f7","#bb9af7","#9ece6a","#f7768e"]},"light":{"surface":"#e1e2e7","colors":["#2e7de9","#9854f1","#587539","#f52a65"]}}]
        readonly property var themeSchemes: [{id:"wallpaper:m3-monochrome",name:"Current wallpaper",source:"wallpaper",preset:"m3-monochrome",surface:"#17202b",selectable:true,colors:[]}].concat(builtinSchemes.map(entry=>{ const swatch=themeMode==="light"?entry.light:entry.dark; return {id:"builtin:"+entry.name,name:entry.name,source:"builtin",preset:entry.name,surface:swatch.surface,selectable:true,colors:swatch.colors}; })).concat([{id:"readonly:probe",name:"Read-only probe",source:"builtin",preset:"",surface:"#304357",selectable:false,colors:[]}])
        function refreshSchemes(): void {}
        function selectScheme(id): bool { if (!themeSchemes.some(s=>s.id===id)) return false; ++schemeActionCount; lastSchemeAction=id; configuredThemeId=id; currentThemeId=id; console.log("FIXTURE scheme",id,schemeActionCount); return true }

        property string themeConfiguredMode: "dark"
        property bool sessionAvailable: true
        property bool sessionBusy: false
        property string lastSession: ""
        property int wallpaperActionCount: 0
        property string lastWallpaperAction: ""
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
        function applyWallpaper(path): bool { if (!wallpapers.some(w=>w.path===path)) return false; ++wallpaperActionCount; lastWallpaperAction=path; wallpaperCurrent = path; console.log("FIXTURE wallpaper",path,wallpaperActionCount); return true }
        function setTheme(mode): bool { if (!["dark","light","auto"].includes(mode)) return false; ++modeActionCount; lastModeAction=mode; themeConfiguredMode = mode; themeMode = mode === "auto" ? "dark" : mode; return true }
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
    function check(label,condition): void {
        ++total; if (!condition) ++failures;
        console.log(condition ? "PASS" : "FAIL",label)
    }
    function findItem(item,predicate) {
        if (!item || !item.visible || item.opacity < 0.01 || !item.enabled) return null
        if (predicate(item)) return item
        for (const child of item.children || []) { const hit=findItem(child,predicate); if (hit) return hit }
        return null
    }
    function named(label) { return findItem(stage,item => item.Accessible.name===ExpectedLabels.label(label)) }
    function click(label) {
        const target=named(label)
        const ok=!!target && events.mouseClick(target,target.width/2,target.height/2,Qt.LeftButton,Qt.NoModifier,15)
        check("QtTest clicked "+label,ok)
        return ok
    }
    function key(code) { const ok=events.keyClick(code,Qt.NoModifier,15); check("QtTest delivered key "+code,ok); return ok }
    function wheel(item,delta) {
        const ok=!!item && events.mouseWheel(item,item.width/2,item.height/2,Qt.NoButton,Qt.NoModifier,0,delta,15)
        check("QtTest delivered wheel "+delta,ok); return ok
    }
    function activeFocusItem() { return findItem(stage,item=>item.activeFocus===true) }
    function textSummary(item,out) {
        if (!item || !item.visible || item.opacity<0.01) return
        if (typeof item.text==='string' && item.text.trim()) out.push(item.text)
        for (const child of item.children||[]) textSummary(child,out)
    }
    function collect(item,predicate,out) {
        if (!item || !item.visible) return
        if (predicate(item)) out.push(item)
        for(const child of item.children||[]) collect(child,predicate,out)
    }
    function verifyFog(p, names): void {
        for (const name of names) {
            const overlays=[]; collect(p,item=>item.objectName===name,overlays);
            const fog=overlays[0], stops=fog?.gradient?.stops || [];
            const a=Array.from(stops,stop=>Number(stop.color.a)); const pos=Array.from(stops,stop=>Number(stop.position));
            const reverse=name.endsWith("bottom")||name.endsWith("right");
            console.log("FOG_GRADIENT",name,"size",fog?.width,fog?.height,"enabled",fog?.enabled,"stops",JSON.stringify(pos),JSON.stringify(a));
            const alpha=reverse?a.slice().reverse():a;
            check("Spatial fog gradient exists and cannot intercept input: "+name,!!fog && !fog.enabled && fog.width>0 && fog.height>0 && a.length===5 && alpha[0]>.97 && alpha[4]<.01 && alpha.every((val,index)=>index===0||val<alpha[index-1]));
        }
    }
    function checkThemeFade(): void {
        const p=picker(),rows=[]
        collect(p,item=>item.objectName==="theme-carousel-card" && !!item.scheme,rows)
        const by={}; for(const row of rows) if(row.scheme) by[Math.round(row.carouselDistance)]=row.opacity
        console.log("THEME_EDGE_OPACITY",JSON.stringify(by))
        const hero=named("Áp dụng bản xem trước")
        check("Selected theme hero fully opaque",!!hero&&hero.opacity>.98)
        check("Theme does not use uniform item opacity; spatial overlay supplies feather",[-2,-1,1,2].every(i=>by[i]>.98)); verifyFog(p,["theme-edge-fog-top","theme-edge-fog-bottom"])
    }
    function wallpaperPicker() { return findItem(stage,item=>item.objectName === "island-wallpaper") }
    function assertWallpaper(path,count,current): void {
        const p=wallpaperPicker(); check("Wallpaper preview "+path,!!p&&p.focusedPath===path)
        check("Wallpaper actual current/count unchanged as expected",control.wallpaperActionCount===count && control.wallpaperCurrent===current)
    }
    function checkWallpaperFade(): void {
        const p=wallpaperPicker(),slides=[]
        collect(p,item=>item.objectName==="wallpaper-carousel-card" && !!item.entry,slides)
        const by={}; for(const slide of slides) by[Math.round(slide.carouselDistance)]=slide.opacity
        console.log("WALLPAPER_EDGE_OPACITY",JSON.stringify(by))
        check("Wallpaper selected center opaque",by[0]>.98)
        check("Wallpaper does not use uniform item opacity; spatial overlay supplies feather",[-2,-1,1,2].every(i=>by[i]>.98)); verifyFog(p,["wallpaper-edge-fog-left","wallpaper-edge-fog-right"])
    }
    function picker() { return findItem(stage,item=>item.objectName === "island-theme") }
    function assertPreview(id): void { const p=picker(); check("Preview ID "+id,!!p && p.previewId===id); }
    function assertNoApply(count,id): void { check("No system scheme mutation; count "+count,control.schemeActionCount===count && control.currentThemeId===id) }
    function assertFocus(): void { const p=picker(); check("Theme keyboard focus retained",!!p && p.activeFocus) }
    function done(): void {
        const list=[]; textSummary(stage,list); console.log("FINAL_VISIBLE_TEXT",JSON.stringify([...new Set(list)]));
        console.log("THEME_KEYBOARD_TESTS:",total-failures,"/",total,"passed",Qt.locale().name); Qt.exit(failures?1:0)
    }
    property int phase: 0
    function runPhase(): void {
        switch(phase++) {
        case 0: IslandState.show("launcher"); IslandState.show("theme"); break
        case 1:
            check("Native theme page open",IslandState.mode==="theme"); assertFocus(); assertPreview("wallpaper:m3-monochrome");
            assertNoApply(0,"wallpaper:m3-monochrome"); checkThemeFade(); key(Qt.Key_Up); break
        case 2:
            assertPreview("readonly:probe"); check("Read-only row cannot apply",!picker().canApply); key(Qt.Key_Return); break
        case 3: assertNoApply(0,"wallpaper:m3-monochrome"); key(Qt.Key_Down); break
        case 4: assertPreview("wallpaper:m3-monochrome"); key(Qt.Key_Down); break
        case 5: assertPreview("builtin:Ayu"); assertNoApply(0,"wallpaper:m3-monochrome"); assertFocus(); key(Qt.Key_Right); break
        case 6: assertPreview("builtin:Catppuccin"); assertNoApply(0,"wallpaper:m3-monochrome"); wheel(picker(),-120); break
        case 7: {
            assertPreview("builtin:Dracula"); assertFocus(); assertNoApply(0,"wallpaper:m3-monochrome");
            const p=picker(),loc=p.mapToItem(stage,p.width/2,10);
            check("Move pointer to neutral header",events.mouseMove(stage,loc.x,loc.y,20,Qt.NoButton,Qt.NoModifier)); break
        }
        case 8: {
            const row=named("Bảng màu Eldritch"),loc=row?.mapToItem(stage,row.width/2,row.height/2);
            check("QtTest hover next neighbor delivered",!!row&&events.mouseMove(stage,loc.x,loc.y,20,Qt.NoButton,Qt.NoModifier)); break
        }
        case 9:
            console.log("HOVER_STATE",picker().focusedId,picker().previewId)
            assertPreview("builtin:Dracula"); check("Hover visual only leaves preview focus unchanged",picker().focusedId==="builtin:Dracula"); assertNoApply(0,"wallpaper:m3-monochrome");
            click("Bảng màu Gruvbox"); break
        case 10: {
            const p=picker(); check("Click selects local browse focus",p.focusedId==="builtin:Gruvbox");
            check("Local focus selection retained",p.activeFocus); assertNoApply(0,"wallpaper:m3-monochrome");
            const hero=named("Áp dụng bản xem trước"); check("Move pointer onto centered preview",!!hero&&events.mouseMove(hero,hero.width/2,hero.height/2,20,Qt.NoButton,Qt.NoModifier)); break
        }
        case 11:
            assertPreview("builtin:Gruvbox"); check("Preview now explicitly applyable",picker().canApply); assertNoApply(0,"wallpaper:m3-monochrome"); key(Qt.Key_Return); break
        case 12:
            check("Enter applies exact highlighted fixed scheme once",control.schemeActionCount===1 && control.lastSchemeAction==="builtin:Gruvbox" && control.currentThemeId==="builtin:Gruvbox" && control.configuredThemeId==="builtin:Gruvbox");
            check("Applied badge reads fixture current ID",picker().previewApplied); assertFocus(); key(Qt.Key_Down); break
        case 13: assertPreview("builtin:Kanagawa"); assertNoApply(1,"builtin:Gruvbox"); key(Qt.Key_Escape); break
        case 14:
            check("Esc cancels preview and returns launcher",IslandState.mode==="launcher"); assertNoApply(1,"builtin:Gruvbox");
            check("Launcher retained keyboard focus",!!named("Tìm ứng dụng hoặc nhập phép tính bắt đầu bằng dấu bằng") && named("Tìm ứng dụng hoặc nhập phép tính bắt đầu bằng dấu bằng").activeFocus);
            click("Chọn giao diện"); break
        case 15:
            assertPreview("builtin:Gruvbox"); assertFocus(); check("Reopening restores applied fixed default",picker().previewApplied);
            // Browse back through five schemes to wallpaper without system writes.
            for(let i=0;i<5;i++) key(Qt.Key_Up); break
        case 16:
            assertPreview("wallpaper:m3-monochrome"); assertNoApply(1,"builtin:Gruvbox");
            // The hero is an explicit commit target; neighbor rows are not.
            click("Áp dụng bản xem trước"); break
        case 17:
            check("Explicit hero applies wallpaper-derived source exactly once",control.schemeActionCount===2 && control.lastSchemeAction==="wallpaper:m3-monochrome" && control.currentThemeId==="wallpaper:m3-monochrome" && control.configuredThemeId==="wallpaper:m3-monochrome");
            check("Applied badge reflects wallpaper source",picker().previewApplied); assertFocus(); key(Qt.Key_Down); break
        case 18:
            assertPreview("builtin:Ayu"); assertNoApply(2,"wallpaper:m3-monochrome");
            // Simulate asynchronous authoritative external Noctalia readback, not a local selectScheme call.
            control.currentThemeId="builtin:Nord"; break
        case 19:
            check("External favorite override updates effective source without changing committed default",picker().schemeId==="builtin:Nord" && picker().configuredSchemeId==="wallpaper:m3-monochrome" && picker().wallpaperOverride && !picker().previewApplied);
            assertPreview("builtin:Ayu"); assertNoApply(2,"builtin:Nord"); key(Qt.Key_Escape); break
        case 20:
            check("Esc preserves externally committed source",IslandState.mode==="launcher" && control.currentThemeId==="builtin:Nord" && control.configuredThemeId==="wallpaper:m3-monochrome" && control.schemeActionCount===2);
            click("Chọn giao diện"); break
        case 21:
            assertPreview("builtin:Nord"); check("Reopen follows effective external source but persisted default remains wallpaper",picker().previewApplied && !picker().previewConfigured && picker().canApply); assertFocus(); key(Qt.Key_Return); break
        case 22:
            check("Explicit Enter persists effective favorite as fixed default",control.schemeActionCount===3 && control.lastSchemeAction==="builtin:Nord" && control.configuredThemeId==="builtin:Nord" && control.currentThemeId==="builtin:Nord" && picker().previewConfigured && !picker().wallpaperOverride); key(Qt.Key_Tab); break
        case 23:
            check("Tab focuses local display mode",picker().modeFocus && picker().modePreview==="dark"); key(Qt.Key_Right); break
        case 24:
            check("Mode preview is local",picker().modePreview==="light" && control.modeActionCount===0 && control.themeConfiguredMode==="dark"); assertFocus(); key(Qt.Key_Return); break
        case 25:
            check("Enter commits exact mode once",control.modeActionCount===1 && control.lastModeAction==="light" && control.themeConfiguredMode==="light"); assertFocus(); key(Qt.Key_Tab); break
        case 26:
            check("Mode focus starts from applied light",picker().modeFocus && picker().modePreview==="light"); wheel(picker(),-120); break
        case 27:
            check("Wheel previews Auto without apply",picker().modePreview==="auto" && control.themeConfiguredMode==="light" && control.modeActionCount===1); key(Qt.Key_Escape); break
        case 28:
            check("Esc cancels mode preview",IslandState.mode==="launcher" && control.modeActionCount===1 && control.themeConfiguredMode==="light");
            check("Exactly three explicit scheme writes, none from browse",control.schemeActionCount===3); click("Hình nền"); break
        case 29: {
            check("Native wallpaper picker opened",IslandState.mode==="wallpaper"); const p=wallpaperPicker();
            check("Wallpaper keyboard focus acquired",!!p&&p.activeFocus); assertWallpaper("demo-night",0,"demo-night");
            const loc=p.mapToItem(stage,p.width/2,9); check("Move pointer to neutral wallpaper header",events.mouseMove(stage,loc.x,loc.y,20,Qt.NoButton,Qt.NoModifier)); break
        }
        case 30: checkWallpaperFade(); key(Qt.Key_Right); break
        case 31:
            assertWallpaper("demo-pines",0,"demo-night"); check("Wallpaper keyboard focus retained",wallpaperPicker().activeFocus); wheel(wallpaperPicker(),-120); break
        case 32: {
            assertWallpaper("demo-water",0,"demo-night"); const row=named("Chọn hình nền Pines · demo");
            const loc=row?.mapToItem(stage,row.width/2,row.height/2); check("Wallpaper neighbor hover delivered",!!row&&events.mouseMove(stage,loc.x,loc.y,20,Qt.NoButton,Qt.NoModifier)); break
        }
        case 33:
            check("Wallpaper hover never applies",control.wallpaperActionCount===0 && control.wallpaperCurrent==="demo-night"); click("Chọn hình nền Dunes · demo"); break
        case 34: assertWallpaper("demo-dunes",0,"demo-night"); key(Qt.Key_Return); break
        case 35:
            assertWallpaper("demo-dunes",1,"demo-dunes"); check("Wallpaper Enter exact path",control.lastWallpaperAction==="demo-dunes");
            check("Applying wallpaper preserves last external fixed theme",control.currentThemeId==="builtin:Nord" && control.configuredThemeId==="builtin:Nord" && control.schemeActionCount===3); key(Qt.Key_Left); break
        case 36: assertWallpaper("demo-mist",1,"demo-dunes"); key(Qt.Key_Escape); break
        case 37:
            check("Wallpaper Escape cancels browse and returns launcher",IslandState.mode==="launcher" && control.wallpaperCurrent==="demo-dunes" && control.wallpaperActionCount===1); click("Hình nền"); break
        case 38:
            assertWallpaper("demo-dunes",1,"demo-dunes");
            control.currentThemeId="wallpaper:m3-monochrome"; control.configuredThemeId="wallpaper:m3-monochrome"; control.wallpaperCurrent="demo-pines"; break
        case 39:
            assertWallpaper("demo-pines",1,"demo-pines"); check("External wallpaper/theme readback used",wallpaperPicker().previewApplied && control.currentThemeId==="wallpaper:m3-monochrome" && control.configuredThemeId==="wallpaper:m3-monochrome");
            wheel(wallpaperPicker(),-120); break
        case 40: assertWallpaper("demo-water",1,"demo-pines"); click("Áp dụng"); break
        case 41:
            assertWallpaper("demo-water",2,"demo-water"); check("Explicit Apply exact path; wallpaper-derived theme source remains",control.lastWallpaperAction==="demo-water" && control.currentThemeId==="wallpaper:m3-monochrome" && control.configuredThemeId==="wallpaper:m3-monochrome" && control.schemeActionCount===3);
            check("Move pointer outside keyboard wallpaper panel",events.mouseMove(stage,50,stage.height-30,15,Qt.NoButton,Qt.NoModifier)); break
        case 42: break
        case 43: break
        case 44:
            check("Wallpaper survives pointer leave as keyboard panel",IslandState.mode==="wallpaper" && wallpaperPicker().activeFocus); key(Qt.Key_Escape); break
        case 45:
            check("Wallpaper final Escape preserves last committed path",IslandState.mode==="launcher" && control.wallpaperActionCount===2 && control.wallpaperCurrent==="demo-water"); done(); break
        }
    }
    Timer { interval:520; repeat:true; running:true; onTriggered: { try { root.runPhase() } catch(err) { console.error("THEME KEYBOARD ERROR",root.phase,err); Qt.exit(1) } } }
}
