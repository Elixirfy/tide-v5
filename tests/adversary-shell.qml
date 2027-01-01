// Actual service source. External commands are fixture-only.
import QtQuick
import Quickshell
import Quickshell.Io
import "services"

ShellRoot {
    id: root
    property string dir: Quickshell.env("ISLAND_FIXTURE_SETTINGS_DIR")
    property string phase: Quickshell.env("ISLAND_ADVERSARY_PHASE")
    property int stage: 0
    property int age: 0
    property int failed: 0
    property int passed: 0
    property bool staleConfigPublished: false
    property var events: []
    property var calls: []
    property bool screenshot: false
    KWinWorkspaces { id: workspace }
    BrightnessService { id: brightness; outputName: "TEST-1" }
    MediaService { id: media }
    AudioService { id: audio }
    BatteryService { id: battery }
    NetworkService { id: network }
    WallpaperService {
        id: wall
        outputName: "TEST-1"
        executable: "noctalia-kwe"
        onFailed: reason => root.events.push("wall-failed:"+reason)
        onApplied: path => root.events.push("wall-applied:"+path)
    }
    NoctaliaBridge {
        id: bridge; outputName: "TEST-1"
        onFailed: panel => root.events.push("bridge-failed:"+panel)
        onOpened: panel => root.events.push("bridge-opened:"+panel)
        onScreenshotRequested: root.screenshot = true
    }
    PaletteChooserService {
        id: palettes; executable: "noctalia-kwe"
        onFailed: reason => root.events.push("palette-failed:"+reason)
    }
    Process { id: external }
    function setup(data): void {
        external.command = ["update-fixture", JSON.stringify(data)]; external.running = true;
    }
    function bus(data): void {
        external.command = ["busctl"].concat(data); external.running = true;
    }
    function check(label, ok, actual): void {
        console.log((ok?"PASS ":"FAIL ")+label+" | "+JSON.stringify(actual));
        if(ok) passed++; else failed++;
    }
    function advance(): void { stage++; age=0; }
    function finish(): void { console.log("ADVERSARY COMPLETED "+phase+" pass="+passed+" fail="+failed); Qt.quit(); }
    Timer {
        running: true; repeat: true; interval: 40
        onTriggered: {
            root.age+=40;
            if(root.age>7600) { root.check("stage timeout",false,{phase:root.phase,stage:root.stage}); root.finish(); return; }
            if(root.phase==="wallpaper") {
                switch(root.stage) {
                case 0:
                    wall.refresh(); root.advance(); break;
                case 1:
                    if(wall.busy||root.age<1000) return;
                    root.check("auto resolves actual light directory",wall.directory===root.dir+"/light"&&wall.wallpapers.some(x=>x.name==="light.png")&&!wall.wallpapers.some(x=>x.name==="base.png"),{dir:wall.directory,files:wall.wallpapers.map(x=>x.name)});
                    root.setup({configured_mode:"dark",resolved_mode:"dark",per_monitor:true});
                    root.advance(); break;
                case 2:
                    if(external.running) return;
                    wall.refresh();root.advance();break;
                case 3:
                    if(wall.busy||root.age<600)return;
                    root.check("monitor generic overrides global dark",wall.directory===root.dir+"/monitor"&&wall.wallpapers.some(x=>x.name==="monitor.png"),{dir:wall.directory,files:wall.wallpapers.map(x=>x.name)});
                    root.setup({monitor_dark:true});root.advance();break;
                case 4:
                    if(external.running)return;
                    wall.refresh(); root.advance();break;
                case 5:
                    if(wall.busy||root.age<600)return;
                    root.check("monitor dark overrides monitor base",wall.directory===root.dir+"/monitor-dark",{dir:wall.directory});
                    root.setup({wall_fail:true});root.advance();break;
                case 6:
                    if(external.running)return;
                    const candidate=wall.wallpapers.find(x=>x.name==="monitor-dark.png");
                    root.check("fixture apply submitted",candidate&&wall.apply(candidate.path),{path:candidate?.path});
                    root.advance();break;
                case 7:
                    if(wall.busy||root.age<1000)return;
                    root.check("failed setter not applied and actual current retained",events.includes("wall-failed:apply")&&!events.some(x=>x.startsWith("wall-applied:"))&&wall.current===root.dir+"/old.png",{events:events,current:wall.current});
                    root.setup({wall_fail:false,wall_noack:true});root.advance();break;
                case 8:
                    if(external.running)return;
                    wall.apply(wall.wallpapers.find(x=>x.name==="monitor-dark.png").path);root.advance();break;
                case 9:
                    if(wall.busy||root.age<1000)return;
                    root.check("empty success response must not emit applied",!events.some(x=>x.startsWith("wall-applied:"))&&wall.current===root.dir+"/old.png",{events:events,current:wall.current});
                    root.setup({wall_noack:false,per_monitor:false,configured_mode:"auto",resolved_mode:"light"});
                    root.advance();break;
                case 10:
                    if(external.running)return;
                    root.check("stale selected candidate accepted for revalidation only",wall.apply(root.dir+"/monitor-dark/monitor-dark.png"),{dir:wall.directory});
                    root.advance();break;
                case 11:
                    if(wall.busy||root.age<1300)return;
                    root.check("stale path never committed after external source change",wall.current===root.dir+"/old.png"&&events.includes("wall-failed:stale"),{current:wall.current,events:events});
                    if (typeof wall.observing==="boolean") wall.observing=true;
                    root.setup({current:root.dir+"/base/base.png",resolved_mode:"dark"});
                    root.advance();break;
                case 12:
                    if(root.age<4600)return;
                    if(wall.busy)return;
                    root.check("visible picker follows external current and directory",wall.current===root.dir+"/base/base.png"&&wall.directory===root.dir+"/dark",{current:wall.current,dir:wall.directory});
                    if (typeof wall.observing==="boolean") wall.observing=false;
                    root.check("duplicate spaces cannot target another native file",!wall.wallpapers.some(x=>x.name==="safe  name.png")&&!wall.apply(root.dir+"/dark/safe  name.png"),wall.wallpapers.map(x=>x.name));
                    root.check("single space path still selectable",wall.apply(root.dir+"/dark/safe name.png"),{files:wall.wallpapers.map(x=>x.name)});
                    root.advance();break;
                case 13:
                    if(wall.busy||root.age<1000)return;
                    root.check("successful ack and current readback agree",wall.current===root.dir+"/dark/safe name.png"&&events.includes("wall-applied:"+root.dir+"/dark/safe name.png"),{current:wall.current,events:events});
                    root.check("valid second selection queued",wall.apply(root.dir+"/dark/dark.png"),{current:wall.current});
                    wall.outputName="TEST-2";
                    root.advance();break;
                case 14:
                    if(wall.busy||root.age<1000)return;
                    root.check("output changes before validation reject pending old target",events.includes("wall-failed:output")&&!events.includes("wall-applied:"+root.dir+"/dark/dark.png"),events);
                    root.setup({resolved_mode:"bogus"});root.advance();break;
                case 15:
                    if(external.running)return;
                    wall.refresh();root.advance();break;
                case 16:
                    if(wall.busy||root.age<700)return;
                    root.check("malformed resolved theme invalidates wallpaper metadata",!wall.available&&wall.wallpapers.length===0,{current:wall.current,dir:wall.directory,available:wall.available});
                    root.finish();break;
                }
            } else if(root.phase==="wallpaper-default") {
                const pictures = root.dir + "/home/Pictures";
                switch(root.stage) {
                case 0:
                    wall.refresh(); root.advance(); break;
                case 1:
                    if(wall.busy || root.age < 500) return;
                    root.check("empty native dirs resolve Pictures with five regular images",
                        wall.directory===pictures && wall.wallpapers.length===5 && wall.current===pictures+"/current.jpg"
                        && wall.wallpapers.map(w=>w.name).join(",")==="current.jpg,four.png,one.jpg,three.png,two.jpg" && !wall.wallpapers.some(w=>w.name==="escape.png"||w.name==="private.png"),
                        {directory:wall.directory,files:wall.wallpapers.map(w=>w.name)});
                    root.check("default-folder selection submitted",wall.apply(pictures+"/three.png"),{busy:wall.busy});
                    root.advance(); break;
                case 2:
                    if(wall.busy || root.age < 500) return;
                    root.check("default-folder commit acknowledged and read back",wall.current===pictures+"/three.png"
                        && events.includes("wall-applied:"+pictures+"/three.png")
                        && wall.wallpapers.map(w=>w.name).join(",")==="current.jpg,four.png,one.jpg,three.png,two.jpg",{events:events,current:wall.current});
                    root.setup({wallpaper_defaults:false}); root.advance(); break;
                case 3:
                    if(external.running)return;
                    root.check("old fallback selection queues revalidation",wall.apply(pictures+"/one.jpg"),{directory:wall.directory});
                    root.advance(); break;
                case 4:
                    if(wall.busy || root.age < 500)return;
                    root.check("new configured source refuses stale fallback selection",
                        wall.directory===root.dir+"/dark" && wall.current===pictures+"/three.png"
                        && events.includes("wall-failed:stale") && !events.includes("wall-applied:"+pictures+"/one.jpg")
                        && !wall.wallpapers.some(w=>w.path===pictures+"/one.jpg"),{events:events,directory:wall.directory});
                    root.setup({wallpaper_defaults:true,current:root.dir+"/old.png"});
                    root.advance();break;
                case 5:
                    if(external.running)return;
                    wall.refresh();root.advance();break;
                case 6:
                    if(wall.busy || root.age < 500)return;
                    root.check("current outside default stays separate; no parent-directory scan",
                        wall.directory===pictures && wall.wallpapers.length===6 && wall.wallpapers[5].path===root.dir+"/old.png"
                        && wall.wallpapers.slice(0,5).every(w=>w.path.startsWith(pictures+"/")),{files:wall.wallpapers.map(w=>w.path)});
                    root.setup({current:"color:#123456"});root.advance();break;
                case 7:
                    if(external.running)return;
                    wall.refresh();root.advance();break;
                case 8:
                    if(wall.busy || root.age < 500)return;
                    root.check("solid-color or no current still shows default directory",wall.current===""&&wall.wallpapers.length===5
                        && wall.directory===pictures,{directory:wall.directory,count:wall.wallpapers.length});
                    root.setup({current:pictures+"/current.jpg",wallpaper_directory:root.dir+"/alias"});root.advance();break;
                case 9:
                    if(external.running)return;
                    wall.refresh();root.advance();break;
                case 10:
                    if(wall.busy || root.age < 500)return;
                    root.check("explicit symlink does not fall back or enumerate target",
                        wall.directory==="" && wall.wallpapers.length===1 && wall.wallpapers[0].path===wall.current,
                        {directory:wall.directory,files:wall.wallpapers.map(w=>w.path)});
                    root.finish();break;
                }
            } else if(root.phase==="workspace") {
                switch(root.stage) {
                case 0:
                    if(!workspace.available)return;
                    root.check("real QS workspace initial, unknown UUID blocked",workspace.desktops.length===3&&!workspace.switchTo("nope"),{current:workspace.current});
                    root.bus(["--fixture-response","empty"]);root.advance();break;
                case 1:
                    if(root.age<600)return;
                    root.check("empty success snapshot clears stale workspace",!workspace.available&&workspace.desktops.length===0,{available:workspace.available,desks:workspace.desktops.length,current:workspace.current});
                    root.bus(["--fixture-response","valid"]);root.advance();break;
                case 2:
                    if(!workspace.available)return;
                    root.bus(["--fixture-response","duplicate"]);root.advance();break;
                case 3:
                    if(root.age<600)return;
                    root.check("duplicate desktop UUID schema rejected",!workspace.available&&workspace.desktops.length===0,{available:workspace.available,desks:workspace.desktops});
                    root.bus(["--fixture-response","garbage"]);root.advance();break;
                case 4:
                    if(root.age<600)return;
                    root.check("malformed JSON clears list",!workspace.available&&workspace.desktops.length===0,{available:workspace.available,desks:workspace.desktops});
                    root.bus(["--fixture-response","valid"]);root.advance();break;
                case 5:
                    if(!workspace.available)return;
                    root.bus(["--fixture-response","timeout"]);root.advance();break;
                case 6:
                    if(root.age<1000)return;
                    root.check("timeout clears list rather than stale availability",!workspace.available&&workspace.desktops.length===0,{available:workspace.available});
                    root.bus(["--fixture-response","valid"]);root.advance();break;
                case 7:
                    if(!workspace.available)return;
                    workspace.switchTo("desk-2");workspace.switchTo("desk-3");root.bus(["--fixture-remove"]);root.advance();break;
                case 8:
                    if(root.age<900)return;
                    root.check("removed queued target cannot become active",workspace.current==="desk-2"&&workspace.desktops.length===2&&!workspace.switchTo("desk-3"),{current:workspace.current,desks:workspace.desktops});
                    root.finish();break;
                }
            } else if(root.phase==="handoff") {
                switch(root.stage) {
                case 0:
                    if(!bridge.discovered||root.age<500)return;
                    root.check("no real hardware no player and no screenshot capability",!brightness.available&&!media.available&&!audio.available&&!network.available&&!battery.available&&!bridge.screenshotAvailable,{screen:bridge.screenshotAvailable,audio:audio.available,network:network.available,media:media.available,battery:battery.available,brightness:brightness.available});
                    bridge.open("screenshot");
                    root.check("unavailable selector rejected",events.includes("bridge-failed:screenshot")&&!screenshot,{events:events,screenshot:screenshot});
                    root.check("dangerous actions unconfirmed blocked",!bridge.sessionAction("reboot",false)&&!bridge.sessionAction("powerOff",false)&&!bridge.sessionAction("logout",false)&&!bridge.sessionAction("not-command",true),{busy:bridge.sessionBusy});
                    root.setup({panel:"empty"});root.advance();break;
                case 1:
                    if(external.running)return;
                    bridge.open("wallhaven");root.advance();break;
                case 2:
                    if(root.age<500)return;
                    root.check("empty response must not report panel opened",!events.includes("bridge-opened:wallhaven")&&events.includes("bridge-failed:wallhaven"),events);
                    root.setup({panel:"timeout"}); root.advance();break;
                case 3:
                    if(external.running)return;
                    bridge.open("network");root.advance();break;
                case 4:
                    if(root.age<800)return;
                    root.check("timeout not reported opened",events.includes("bridge-failed:network")&&!events.includes("bridge-opened:network"),events);
                    root.setup({panel:"ok",dnd:"bogus",resolved_mode:"bogus"});root.advance();break;
                case 5:
                    if(external.running)return;
                    bridge.refreshStatus();root.advance();break;
                case 6:
                    if(root.age<650)return;
                    root.check("malformed DND/theme status not available",!bridge.dndAvailable&&!bridge.themeAvailable&&!bridge.setTheme("dark"),{theme:bridge.themeMode,dnd:bridge.dndAvailable});
                    root.setup({panel:"ok",dnd:"off",resolved_mode:"dark"});root.advance();break;
                case 7:
                    if(external.running)return;
                    bridge.refreshStatus();bridge.open("bluetooth");root.advance();break;
                case 8:
                    if(root.age<550)return;
                    root.check("fallback recovers, bluetooth handoff allowed",bridge.dndAvailable&&bridge.themeAvailable&&events.includes("bridge-opened:bluetooth"),{events:events,theme:bridge.themeMode});
                    root.finish();break;
                }
            } else if(root.phase==="theme-race") {
                switch(root.stage) {
                case 0:
                    if(!bridge.discovered)return;
                    bridge.refreshStatus();root.advance();break;
                case 1:
                    if(!bridge.themeAvailable)return;
                    root.check("commit while old config read in flight",bridge.themeConfiguredMode===""&&bridge.setTheme("light"),{configured:bridge.themeConfiguredMode,actual:bridge.themeMode});
                    root.advance();break;
                case 2:
                    if(bridge.themeMode==="light"&&bridge.themeConfiguredMode==="dark")root.staleConfigPublished=true;
                    const confirmed=bridge.themeConfiguredMode==="light"&&bridge.themeMode==="light";
                    if(!confirmed&&root.age<3500)return;
                    root.check("theme mode commit must read back actual configured mode without publishing old response",confirmed&&!root.staleConfigPublished,{configured:bridge.themeConfiguredMode,actual:bridge.themeMode,stale:root.staleConfigPublished});
                    palettes.refresh();root.advance();break;
                case 3:
                    if(palettes.busy||!palettes.available)return;
                    root.setup({scheme_fail:true});root.advance();break;
                case 4:
                    if(external.running)return;
                    root.check("palette submit exact built-in",palettes.select("builtin:Nord"),{active:palettes.currentId,configured:palettes.configuredId});
                    root.advance();break;
                case 5:
                    if(palettes.busy||root.age<500)return;
                    root.check("palette failed command readback authoritative and no false selection",events.includes("palette-failed:palette")&&palettes.currentId==="builtin:Ayu"&&palettes.configuredId==="builtin:Ayu",{events:events,active:palettes.currentId,configured:palettes.configuredId});
                    root.setup({scheme_fail:false,scheme_noack:true});root.advance();break;
                case 6:
                    if(external.running)return;
                    palettes.select("builtin:Nord");root.advance();break;
                case 7:
                    if(palettes.busy||root.age<600)return;
                    root.check("palette empty ack failure, state unchanged",events.filter(x=>x==="palette-failed:palette").length===2&&palettes.currentId==="builtin:Ayu",{events:events,active:palettes.currentId});
                    root.finish();break;
                }
            }
        }
    }
}
