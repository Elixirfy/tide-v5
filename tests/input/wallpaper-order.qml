import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import "components"
import "services"

ShellRoot {
    id: root
    readonly property string fixture: Quickshell.env("ISLAND_FIXTURE_SETTINGS_DIR")
    readonly property string folder: fixture + "/order"
    property string expected: "a.png,b.png,m.png,qmr7or.png,z.png"
    property var committed: []
    property int stage: 0
    property int age: 0
    property int checks: 0
    property int failures: 0
    WallpaperService {
        id: service
        executable: "noctalia-kwe"
        outputName: "TEST-1"
        onApplied: path => root.committed = root.committed.concat(path.slice(path.lastIndexOf("/")+1))
        onFailed: reason => {root.check("unexpected backend error: "+reason,false)}
    }
    QtObject {
        id: control
        readonly property var wallpapers: service.wallpapers
        readonly property string wallpaperCurrent: service.current
        readonly property bool wallpaperAvailable: service.available
        readonly property bool wallpaperBusy: service.busy
        function refreshWallpapers(): void { service.refresh(); }
        function applyWallpaper(path): bool { return service.apply(path); }
    }
    FloatingWindow {
        implicitWidth: Number(Quickshell.env("ISLAND_PREVIEW_WIDTH") || 920)
        implicitHeight: 246
        color: "#20242c"
        WallpaperView {
            id: picker
            anchors.fill: parent
            shown: true
            control: control
        }
    }
    TestEvent {id: events}
    Process {id: external}
    function center(item): string {
        if (!item || !item.visible) return "";
        if (item.objectName==="wallpaper-carousel-card" && Math.abs(item.carouselDistance)<.01)
            return item.entry?.path || "";
        for (const child of (item.children || [])) {
            const path=center(child);
            if (path) return path;
        }
        return "";
    }
    function names(): string { return service.wallpapers.map(row=>row.name).join(","); }
    function check(label, ok): void {
        checks++;
        if (!ok) failures++;
        console.log(ok?"PASS":"FAIL",label,JSON.stringify({order:names(),focus:picker.focusedPath,
            center:center(picker),current:service.current,commits:committed}));
    }
    function settled(name): bool {
        const path=folder+"/"+name;
        return picker.focusedPath===path && center(picker)===path && !picker.carouselMoving;
    }
    function consistent(name): bool {
        return settled(name) && picker.previewApplied && service.current===folder+"/"+name
            && names()===expected;
    }
    function key(code): void {check("QtTest key "+code,events.keyClick(code,Qt.NoModifier,10));}
    function advance(): void {stage++; age=0;}
    function applyTwice(): void {
        key(Qt.Key_Return);key(Qt.Key_Return);
        check("explicit apply enters single pending transaction",service.busy);
    }
    function ready(): bool { return !service.busy && age>=500; }
    Timer {
        interval: 50; repeat: true; running: true
        onTriggered: {
            root.age+=50;
            if(root.age>7000){root.check("stage timeout "+root.stage,false); Qt.exit(1);return;}
            switch(root.stage) {
            case 0:
                if(!root.ready() || !service.available)return;
                root.check("initial qmr7or position is sorted by path",root.consistent("qmr7or.png"));
                root.key(Qt.Key_Left);root.key(Qt.Key_Left);root.key(Qt.Key_Left);
                root.check("rapid navigation far from qmr7or retains glide",picker.carouselMoving);
                root.advance();break;
            case 1:
                if(!root.ready())return;
                root.check("a is centered before apply",root.settled("a.png"));
                root.applyTwice(); root.advance();break;
            case 2:
                if(!root.ready())return;
                root.check("apply a preserves order and qmr7or neighbor position",root.consistent("a.png")&&root.committed.join()==="a.png");
                root.key(Qt.Key_Right);root.key(Qt.Key_Right);root.key(Qt.Key_Right);root.key(Qt.Key_Right);
                root.key(Qt.Key_Left);root.key(Qt.Key_Right);
                root.check("rapid reversal stays animated",picker.carouselMoving&&picker.focusedPath===root.folder+"/z.png");
                root.advance();break;
            case 3:
                if(!root.ready())return;
                root.check("z is centered before apply",root.settled("z.png"));
                root.applyTwice();root.advance();break;
            case 4:
                if(!root.ready())return;
                root.check("far z readback preserves every path in order",root.consistent("z.png")&&root.committed.join()==="a.png,z.png");
                external.command=["update-fixture",JSON.stringify({resolved_mode:"light",configured_mode:"auto",theme_source:"wallpaper",preset:"m3-content"})];
                external.running=true;root.advance();break;
            case 5:
                if(external.running)return;
                service.refresh();root.advance();break;
            case 6:
                if(!root.ready())return;
                root.check("external theme mode refresh in same folder preserves order",root.consistent("z.png"));
                root.key(Qt.Key_Left);root.key(Qt.Key_Left);root.advance();break;
            case 7:
                if(!root.ready())return;
                root.check("m centered after moving two positions",root.settled("m.png"));
                root.applyTwice();root.advance();break;
            case 8:
                if(!root.ready())return;
                root.check("apply m under wallpaper-derived theme retains catalog",root.consistent("m.png")&&root.committed.join()==="a.png,z.png,m.png");
                root.key(Qt.Key_Right);root.advance();break;
            case 9:
                if(!root.ready())return;
                root.check("qmr7or centered at original position",root.settled("qmr7or.png"));
                root.applyTwice();root.advance();break;
            case 10:
                if(!root.ready())return;
                root.check("apply qmr7or itself does not jump",root.consistent("qmr7or.png")&&root.committed.join()==="a.png,z.png,m.png,qmr7or.png");
                external.command=["sh","-c","rm -- \"$1/b.png\" && cp -- \"$1/a.png\" \"$1/c.png\"","fixture",root.folder];
                external.running=true;root.advance();break;
            case 11:
                if(external.running)return;
                root.expected="a.png,c.png,m.png,qmr7or.png,z.png";
                service.refresh();root.advance();break;
            case 12:
                if(!root.ready())return;
                root.check("new/remove updates only real membership, stable current",root.consistent("qmr7or.png"));
                external.command=["sh","-c","cp -- \"$1/extra/\"*.png \"$1/order/\"","fixture",root.fixture];
                external.running=true;root.advance();break;
            case 13:
                if(external.running)return;
                external.command=["update-fixture",JSON.stringify({current:root.folder+"/zz-extra.png"})];
                external.running=true;root.advance();break;
            case 14:
                if(external.running)return;
                service.refresh();root.advance();break;
            case 15:
                if(!root.ready())return;
                root.expected=root.names();
                root.check("capped catalog includes externally selected same-directory current",service.wallpapers.length===40&&service.wallpapers.some(w=>w.name==="zz-extra.png")&&service.current===root.folder+"/zz-extra.png");
                // Explicitly focus the first listed path, which is retained
                // even though the previous current entered outside the cap.
                picker.focusEntry(service.wallpapers[0],0);
                root.advance();break;
            case 16:
                if(!root.ready())return;
                root.check("first capped catalog path centered",root.settled(service.wallpapers[0].name));
                root.applyTwice();root.advance();break;
            case 17:
                if(!root.ready())return;
                root.check("cap membership and full order identical after apply",root.consistent(service.wallpapers[0].name)
                    && service.wallpapers.some(w=>w.name==="zz-extra.png")&&root.committed.length===5);
                console.log("WALLPAPER_ORDER_RESULT checks="+root.checks+" failures="+root.failures);
                Qt.exit(root.failures?1:0);break;
            }
        }
    }
}
