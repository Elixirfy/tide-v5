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
        function toggleDnd(): void { root.dndWrites++; dndEnabled = !dndEnabled }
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
    property var queue: []
    property int dndWrites: 0
    property int toggleChanges: 0
    property int snapshots: 0
    property int snapshotFailures: 0
    property real ccWidth: 0
    property real ccHeight: 0
    property string expectedToggleName: Quickshell.env("ISLAND_TEST_TOGGLE_LABEL")
    property string toggleObjectName: Quickshell.env("ISLAND_TEST_TOGGLE_OBJECT")
    Connections { target: NotificationPreference; function onEnabledChanged(){root.toggleChanges++} }

    function itemByName(item,name) {
        if (!item || !item.visible || !item.enabled || item.opacity<.01) return null;
        if (item.objectName === name) return item;
        for (const child of item.children || []) { const found=itemByName(child,name); if(found)return found; }
        return null;
    }
    function byAccessible(item,name) {
        if (!item || !item.visible || !item.enabled || item.opacity<.01) return null;
        if (item.Accessible.name === name && item.width > 0 && item.height > 0) return item;
        for (const child of item.children || []) { const found=byAccessible(child,name); if(found)return found; }
        return null;
    }
    function toggleTarget(){return toggleObjectName ? itemByName(stage,toggleObjectName):byAccessible(stage,expectedToggleName)}
    function clickToggle(fraction) {
        const t=toggleTarget();
        if (!t) {assertTrue("Preview toggle is visible and enabled",false);return false}
        const p=t.mapToItem(stage,t.width*(fraction||.5),t.height/2)
        assertTrue("Toggle center within visible scene",p.x>=0&&p.x<=stage.width&&p.y>=0&&p.y<=stage.height)
        events.mouseMove(stage,p.x,p.y,20,Qt.NoButton,Qt.NoModifier);
        const delivered=events.mouseClick(stage,p.x,p.y,Qt.LeftButton,Qt.NoModifier,20)
        assertTrue("QtTest click preview toggle",delivered);
        return delivered;
    }
    function moveAway(){return events.mouseMove(stage,4,Math.max(120,stage.height-4),20,Qt.NoButton,Qt.NoModifier)}
    function showCC(){moveAway();IslandState.show("controlCenter")}
    function mode(expected,label){assertTrue(label+" actual="+IslandState.mode,IslandState.mode===expected)}
    function clean(){return !IslandState.notificationActive&&!IslandState.notificationApp&&!IslandState.notificationTitle&&!IslandState.notificationBody&&!IslandState.notificationDesktopEntry&&!IslandState.notificationIconFile}
    function notify(label){return IslandState.notifyRich("Synthetic only","Sender "+label,"Body "+label,"org.example.Chat","")}
    function selected(expected,label){
        const t=toggleTarget();
        assertTrue(label+" enabled flag", NotificationPreference.enabled===expected);
        if (!t){assertTrue(label+" toggle found",false);return}
        assertTrue(label+" accessible name",t.Accessible.name===expectedToggleName || !expectedToggleName)
        assertTrue(label+" explicit state and scope label",hasVisibleText(t,(Qt.locale().name.startsWith("vi")?(expected?"Đã bật":"Tắt"):(expected?"On":"Off"))+" · "+(Qt.locale().name.startsWith("vi")?"Chỉ trên Island":"Island only")));
        const state=typeof t.checked === "boolean" ? t.checked : typeof t.selected === "boolean" ? t.selected : t.Accessible.checked;
        assertTrue(label+" rendered checked/selected state",state===expected);
    }
    function textFit(item){if(!item||!item.visible)return true;if(typeof item.text==="string"&&item.truncated)return false;return (item.children||[]).every(c=>textFit(c))}
    function checkGeometry() {
        const t=toggleTarget(); if (!t){assertTrue("Toggle found for geometry",false);return}
        const tl=t.mapToItem(stage,0,0), br=t.mapToItem(stage,t.width,t.height);
        const d=visibleNamed(stage,"Yên lặng");
        assertTrue("toggle whole control within island",tl.x>=island.x-1&&br.x<=island.x+island.width+1&&tl.y>=island.y-1&&br.y<=island.y+island.height+1);
        assertTrue("toggle target at least 32x32",t.width>=32&&t.height>=32);
        assertTrue("toggle title/detail text fits without elide",textFit(t));
        if(d){const a=d.mapToItem(stage,0,0),b=d.mapToItem(stage,d.width,d.height); assertTrue("Preview/DND targets independent non-overlapping",br.x<=a.x||tl.x>=b.x||br.y<=a.y||tl.y>=b.y)}
        assertTrue("CC dimensions stable",Math.abs(island.width-ccWidth)<1&&Math.abs(island.height-ccHeight)<1)
    }
    function snap(name){
        snapshots++;
        stage.grabToImage(result=>{
            if(!result.saveToFile(root.outputDir+"/"+name+".png")) snapshotFailures++;
            snapshots--;
        })
    }
    function stageDo(ms,label,fn){queue.push({wait:ms,label:label,fn:fn})}
    function setup(){
        Config.notificationTimeout=1800;
        if(Quickshell.env("ISLAND_TEST_TOGGLE_ACTIVITY")==="1"){
            stageDo(250,"CC via explicit keyboard route with pointer away",()=>{showCC();assertTrue("pointer outside",!IslandState.pointerInside)});
            stageDo(420,"Tab actual switch focus",()=>{
                let t=toggleTarget();
                for(let i=0;t&&!t.activeFocus&&i<20;i++)key(Qt.Key_Tab);
                assertTrue("switch keyboard focused",!!t&&t.activeFocus);
            });
            for(let i=0;i<8;i++){
                stageDo(650,"repeated keyboard activity "+i,()=>{
                    mode("controlCenter","CC remains during active keyboard use");
                    const n=toggleChanges;
                    key(i%2?Qt.Key_Space:Qt.Key_Return);
                    assertTrue("each actual key toggles exactly once",toggleChanges===n+1);
                });
            }
            stageDo(300,"after continued keys > default timeout",()=>mode("controlCenter","CC survives 5.2s+ active keyboard"));
            stageDo(4800,"inactive pointer-out after last key",()=>mode("collapsed","CC still collapses when idle, not sticky"));
            stageDo(100,"finish activity",()=>{console.log("USER_TOGGLE_TESTS",total-failures,"/",total,"passed");Qt.exit(failures?1:0)});
            next();return;
        }
        stageDo(250,"fresh HOME and notification before opening CC",()=>{assertTrue("fresh HOME preview preference ready and enabled",NotificationPreference.ready&&NotificationPreference.enabled);assertTrue("start real synthetic preview",notify("before-open"));mode("notification","before-open banner mode")});
        stageDo(350,"open Control Center while banner active",()=>{showCC();assertTrue("explicit panel clears previous notification",clean());});
        stageDo(420,"initial on state",()=>{mode("controlCenter","CC settled");selected(true,"initial");ccWidth=island.width;ccHeight=island.height;checkGeometry();assertTrue("distinct native DND default off",!control.dndEnabled);snap("cc-on");});
        stageDo(200,"keyboard Tab navigates to preview switch",()=>{
            let t=toggleTarget();
            for(let i=0;t&&!t.activeFocus&&i<20;i++)key(Qt.Key_Tab);
            assertTrue("Tab reaches preview toggle",!!t&&t.activeFocus);
            snap("cc-focus");
        });
        stageDo(200,"Space key toggles preview",()=>assertTrue("Space key delivered",key(Qt.Key_Space)));
        stageDo(180,"keyboard toggles off only previews",()=>{selected(false,"space toggled off");assertTrue("native DND untouched",!control.dndEnabled&&dndWrites===0);snap("cc-off");checkGeometry()});
        stageDo(160,"Return key toggles on",()=>{assertTrue("Return key delivered",key(Qt.Key_Return));});
        stageDo(180,"Return toggled on",()=>{selected(true,"return toggled on");clickToggle(.35)});
        stageDo(180,"label click toggled off",()=>{selected(false,"off by label");clickToggle(.35)});
        stageDo(160,"on via label",()=>{selected(true,"on by label");assertTrue("DND still untouched",!control.dndEnabled&&dndWrites===0);click("Yên lặng")});
        stageDo(120,"native DND on remains independent",()=>{assertTrue("DND control activated independently",control.dndEnabled&&dndWrites===1);selected(true,"preview still on");clickToggle(.88);});
        stageDo(140,"switch can be off while native DND on",()=>{selected(false,"preview off DND on");assertTrue("native DND stays on",control.dndEnabled&&dndWrites===1);snap("cc-both-disabled");});
        stageDo(100,"DND unavailable, preview still interactive",()=>{control.dndAvailable=false;selected(false,"DND unavailable");clickToggle(.5);});
        stageDo(160,"local preview can be on independent of unavailable DND",()=>{selected(true,"local remains usable");assertTrue("native DND state unchanged",control.dndEnabled&&dndWrites===1);control.dndAvailable=true;click("Yên lặng");});
        stageDo(160,"rapid alternating clicks",()=>{
            assertTrue("DND off after native tile pressed",!control.dndEnabled&&dndWrites===2);
            const n=toggleChanges;
            for(let i=0;i<5;i++)clickToggle(.65);
            assertTrue("five toggles each exactly once",toggleChanges===n+5);
            selected(false,"odd rapid clicks leave previews off");
            assertTrue("rapid clicks did not invoke DND",dndWrites===2&&!control.dndEnabled);
        });
        stageDo(140,"escape closes CC from focused switch",()=>{assertTrue("Esc delivered",key(Qt.Key_Escape));});
        stageDo(400,"disabled setting persists, no old data",()=>{mode("collapsed","CC closed");moveAway();assertTrue("preview still disabled",!NotificationPreference.enabled);assertTrue("new synthetic preview rejected while off",!notify("while-off"));assertTrue("no preview content retained",clean());mode("collapsed","still collapsed after rejected");assertTrue("OSD remains available when notification preview off",IslandState.osd("volume",.55,false));mode("osd","OSD not disabled by preview toggle");});
        stageDo(100,"reopen CC",()=>showCC());
        stageDo(420,"disabled setting persists across page",()=>{selected(false,"reopened");checkGeometry();clickToggle(.35);});
        stageDo(200,"re-enabled, explicit panel still wins",()=>{selected(true,"re-enabled");assertTrue("CC active rejects synthetic arrival",!notify("during-cc"));assertTrue("no stored during CC",clean());key(Qt.Key_Escape);});
        stageDo(450,"new synthetic arrival after enable",()=>{moveAway();mode("collapsed","CC closed again");assertTrue("new fresh preview accepted after enable",notify("fresh"));});
        stageDo(380,"fresh notification visible",()=>{mode("notification","fresh banner visible");assertTrue("only new notification content",hasVisibleText(stage,"Sender fresh")&&!hasVisibleText(stage,"Sender before-open")&&!hasVisibleText(stage,"Sender while-off"));assertTrue("notification geometry stays bounded",Math.abs(island.height-78)<1&&island.width<=Math.min(560,stage.width-16)+1);snap("fresh-notification");});
        stageDo(100,"clear with preference off directly while banner active",()=>{NotificationPreference.setEnabled(false);assertTrue("active content immediately purged when preference disabled",clean());});
        stageDo(400,"no resurrection on re-enable",()=>{mode("collapsed","banner closed after disable");NotificationPreference.setEnabled(true);assertTrue("old content not restored on enable",clean());mode("collapsed","re-enabled remains collapsed");});
        stageDo(200,"hard override disabled CC state",()=>{Config.enableNotificationIsland=false;showCC()});
        stageDo(420,"hard override is visible and not toggleable",()=>{
            assertTrue("hard config override disables effective previews",!NotificationPreference.enabled&&!NotificationPreference.canToggle);
            assertTrue("hard override explains disabled state",hasVisibleText(stage,Qt.locale().name.startsWith("vi")?"Đã tắt trong cấu hình":"Disabled in config"));
            assertTrue("cannot toggle disabled switch by tab",!toggleTarget());
            assertTrue("requested state preserved while gated",NotificationPreference.requested);
            snap("cc-hard-disabled");
        });
        stageDo(150,"recover hard override and ensure history remains independent",()=>{Config.enableNotificationIsland=true;NotificationPreference.setEnabled(false);});
        stageDo(180,"Noctalia history accessible while previews off",()=>{
            selected(false,"local previews off before history");
            const label=Qt.locale().name.startsWith("vi")?"Lịch sử thông báo Noctalia":"Noctalia notification history";
            const history=byAccessible(stage,label);
            if(!history){assertTrue("Native Noctalia history button exists",false);return}
            const point=history.mapToItem(stage,history.width/2,history.height/2);
            assertTrue("actual history click delivered",events.mouseClick(stage,point.x,point.y,Qt.LeftButton,Qt.NoModifier,20));
            assertTrue("history still opens independently",lastPanel==="notifications");
        });
        stageDo(220,"finish",()=>{assertTrue("all screenshots captured",snapshots===0&&snapshotFailures===0);console.log("USER_TOGGLE_TESTS",total-failures,"/",total,"passed");Qt.exit(failures?1:0)});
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
