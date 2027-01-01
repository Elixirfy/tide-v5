import QtQuick
import "../config"

// Vector glyphs; repaint on appearance changes, never on a timer.
Item {
    id: glyph
    required property string name
    property int size: 18
    property color color: Theme.text
    implicitWidth: size
    implicitHeight: size

    onNameChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()
    onSizeChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        renderTarget: Canvas.Image
        antialiasing: true
        onAvailableChanged: { if (available) requestPaint(); }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            ctx.save();
            ctx.translate((width - Math.min(width, height)) / 2,
                          (height - Math.min(width, height)) / 2);
            ctx.scale(Math.min(width, height) / 24, Math.min(width, height) / 24);
            ctx.strokeStyle = glyph.color;
            ctx.fillStyle = glyph.color;
            ctx.lineWidth = 1.85;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";

            function line(x1, y1, x2, y2) {
                ctx.beginPath(); ctx.moveTo(x1, y1); ctx.lineTo(x2, y2); ctx.stroke();
            }
            function poly(points, closed, filled) {
                if (points.length < 2) return;
                ctx.beginPath(); ctx.moveTo(points[0][0], points[0][1]);
                for (let i = 1; i < points.length; i++) ctx.lineTo(points[i][0], points[i][1]);
                if (closed) ctx.closePath();
                if (filled) ctx.fill(); else ctx.stroke();
            }
            function box(x, y, w, h, r, filled) {
                ctx.beginPath();
                ctx.moveTo(x + r, y); ctx.lineTo(x + w - r, y);
                ctx.quadraticCurveTo(x + w, y, x + w, y + r);
                ctx.lineTo(x + w, y + h - r);
                ctx.quadraticCurveTo(x + w, y + h, x + w - r, y + h);
                ctx.lineTo(x + r, y + h);
                ctx.quadraticCurveTo(x, y + h, x, y + h - r);
                ctx.lineTo(x, y + r);
                ctx.quadraticCurveTo(x, y, x + r, y);
                ctx.closePath();
                if (filled) ctx.fill(); else ctx.stroke();
            }
            function circle(x, y, r, filled) {
                ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2);
                if (filled) ctx.fill(); else ctx.stroke();
            }
            function arc(x, y, r, start, end) {
                ctx.beginPath(); ctx.arc(x, y, r, start, end); ctx.stroke();
            }
            function speaker() {
                poly([[3.5,9],[7,9],[12,5],[12,19],[7,15],[3.5,15]], true, false);
            }
            function microphone() {
                box(9, 3, 6, 12, 3, false);
                ctx.beginPath(); ctx.moveTo(5.5,11);
                ctx.bezierCurveTo(5.5,20,18.5,20,18.5,11); ctx.stroke();
                line(12,18,12,21); line(9,21,15,21);
            }
            function imageFrame(w) {
                box(3,4,w,16,2.5,false);
                circle(8,9,1.5,false);
                poly([[4,17],[10,12],[14,16],[17,12]],false,false);
            }

            switch (glyph.name) {
            case "search":
                circle(10.5,10.5,5.5,false); line(14.5,14.5,20,20); break;
            case "network":
                box(4,4,16,12,2,false); line(12,16,12,20); line(8,20,16,20); break;
            case "minusCircle":
                circle(12,12,8.3,false); line(8,12,16,12); break;
            case "moon":
                ctx.beginPath(); ctx.moveTo(16,3);
                ctx.bezierCurveTo(6,3,2,12,8,18); ctx.bezierCurveTo(12,22,20,19,21,12);
                ctx.bezierCurveTo(15.5,16,10,10,16,3); ctx.closePath(); ctx.fill(); break;
            case "workspace":
                box(3,4,18,13,2,false); line(7,20,17,20); line(12,17,12,20); break;
            case "chevronDown":
                poly([[6,9],[12,15],[18,9]],false,false); break;
            case "battery":
                box(3,7,16,10,2,false); box(19,10,2,4,1,true); break;
            case "lock":
                box(6,10,12,10,2,false); ctx.beginPath(); ctx.arc(12,10,4,-Math.PI,0); ctx.stroke();
                circle(12,15,1,true); break;
            case "logout":
                box(3,4,12,16,2,false); line(9,12,21,12); poly([[17,8],[21,12],[17,16]],false,false); break;
            case "close":
                line(6,6,18,18); line(18,6,6,18); break;
            case "apps":
                for (let x = 4; x <= 14; x += 10)
                    for (let y = 4; y <= 14; y += 10) box(x,y,6,6,1.2,false);
                break;
            case "clipboard":
                box(5,5,14,16,2,false); box(8.5,3,7,5,1.5,false);
                line(9,12,15,12); line(9,16,15,16); break;
            case "photo":
                imageFrame(18); poly([[17,12],[20,15]],false,false); break;
            case "wallhaven":
                box(3,3.5,15,14,2.5,false); circle(7,8,1.3,false);
                poly([[4,14],[9,10.5],[12,13]],false,false);
                circle(17,16.5,3.3,false); line(19.5,19,22,21.5); break;
            case "power":
                arc(12,12.5,7.8,-Math.PI * 0.27,Math.PI * 1.27); line(12,2.5,12,11);
                break;
            case "pin":
            case "pinned":
                poly([[9,4],[15,4],[15,10],[19,14],[19,15],[5,15],[5,14],[9,10]],true,glyph.name === "pinned");
                line(12,15,12,21); break;
            case "wifi":
                arc(12,18,12.2,-Math.PI*0.76,-Math.PI*0.24);
                arc(12,18,8,-Math.PI*0.76,-Math.PI*0.24);
                arc(12,18,3.8,-Math.PI*0.76,-Math.PI*0.24); circle(12,19.8,1.1,true); break;
            case "bluetooth":
                poly([[12,3],[18,9],[6,17]],false,false);
                poly([[12,3],[12,21],[18,15],[6,7]],false,false); break;
            case "mic":
                microphone(); break;
            case "micOff":
                microphone(); line(3,3,21,21); break;
            case "camera":
                box(3,6,12,12,2,false); poly([[15,10],[21,7],[21,17],[15,14]],true,false); break;
            case "screenShare":
                box(3,4,18,13,2,false); line(12,17,12,21); line(8,21,16,21);
                line(12,13,12,7); poly([[9,10],[12,7],[15,10]],false,false); break;
            case "volume":
                speaker(); arc(10,12,6,-0.9,0.9); arc(10,12,10,-0.9,0.9); break;
            case "muted":
                speaker(); line(16,9,21,14); line(21,9,16,14); break;
            case "sun":
                circle(12,12,4.5,false);
                for (let i = 0; i < 8; i++) {
                    const a = i * Math.PI / 4;
                    line(12+6.8*Math.cos(a),12+6.8*Math.sin(a),12+9.5*Math.cos(a),12+9.5*Math.sin(a));
                }
                break;
            case "play":
                poly([[8,5],[19,12],[8,19]],true,true); break;
            case "pause":
                box(7,5,3.7,14,1,true); box(13.4,5,3.7,14,1,true); break;
            case "next":
                poly([[5,5],[16,12],[5,19]],true,true); box(18,5,2.5,14,1,true); break;
            case "previous":
                poly([[19,5],[8,12],[19,19]],true,true); box(3.5,5,2.5,14,1,true); break;
            case "music":
                poly([[9,18],[9,6],[19,4],[19,15.5]],false,false);
                circle(6.6,18,2.4,true); circle(16.6,15.5,2.4,true); break;
            case "left":
                poly([[14.5,5.5],[8,12],[14.5,18.5]],false,false); break;
            case "right":
                poly([[9.5,5.5],[16,12],[9.5,18.5]],false,false); break;
            case "calendar":
                box(3,5,18,16,2.5,false); line(7.5,3,7.5,8); line(16.5,3,16.5,8);
                line(3,10,21,10); circle(8,14,0.9,true); circle(12,14,0.9,true); circle(16,14,0.9,true);
                break;
            case "home":
                poly([[3,10.5],[12,3],[21,10.5]],false,false);
                poly([[5.5,10],[5.5,21],[10,21],[10,14.5],[14,14.5],[14,21],[18.5,21],[18.5,10]],false,false);
                break;
            case "timer":
                circle(12,13.3,7.7,false); line(9,2.5,15,2.5); line(12,3,12,5.4);
                line(12,9,12,13.5); line(12,13.5,15,15); line(17.7,6.5,20,4.5);
                break;
            case "adjust":
                line(4,6,20,6); line(4,12,20,12); line(4,18,20,18);
                // Enlarge the control handles on the stroke to preserve legibility at 14px.
                circle(9,6,2.6,true); circle(15,12,2.6,true); circle(10,18,2.6,true); break;
            case "bell":
            case "bellOff":
                ctx.beginPath(); ctx.moveTo(4.5,17); ctx.lineTo(6.5,14);
                ctx.lineTo(6.5,9); ctx.bezierCurveTo(6.5,2,17.5,2,17.5,9);
                ctx.lineTo(17.5,14); ctx.lineTo(19.5,17); ctx.closePath(); ctx.stroke();
                arc(12,18,3.6,0.35,Math.PI-0.35);
                if (glyph.name === "bellOff") poly([[4,3],[20,21]],false,false);
                break;
            case "reset":
                arc(12,12,7.5,-Math.PI*0.85,Math.PI*0.86);
                poly([[4,3.5],[4,8.5],[9,8.5]],false,false); break;
            default:
                circle(12,12,2,true); break;
            }
            ctx.restore();
        }
    }
}
