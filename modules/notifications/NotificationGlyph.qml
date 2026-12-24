import QtQuick
import "../../config"
import "../../theme"

Canvas {
    id: root

    property string name: ""
    property color strokeColor: Theme.textPrimary
    property real size: Math.round(Theme.iconSize * Config.uiScale)
    property real strokeWidth: 1.6

    implicitWidth: Math.round(size)
    implicitHeight: Math.round(size)
    width: Math.round(size)
    height: Math.round(size)
    antialiasing: true
    renderTarget: Canvas.FramebufferObject

    onNameChanged: requestPaint()
    onStrokeColorChanged: requestPaint()
    onSizeChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        const w = width;
        const h = height;
        ctx.reset();
        if (w <= 0 || h <= 0)
            return;

        ctx.strokeStyle = strokeColor;
        ctx.fillStyle = strokeColor;
        ctx.lineWidth = Math.max(1.2, strokeWidth * (w / 16.0));
        ctx.lineCap = "round";
        ctx.lineJoin = "round";

        const s = Math.min(w, h) / 16.0;
        ctx.save();
        ctx.translate((w - 16 * s) / 2, (h - 16 * s) / 2);
        ctx.scale(s, s);

        switch (root.name) {
        case "bell":
        case "bell_off":
            ctx.beginPath();
            ctx.arc(8.0, 6.2, 3.8, Math.PI, 0, false);
            ctx.lineTo(12.8, 11.4);
            ctx.lineTo(3.2, 11.4);
            ctx.closePath();
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(8.0, 12.6, 1.3, 0, Math.PI, false);
            ctx.stroke();
            if (root.name === "bell_off") {
                ctx.beginPath();
                ctx.moveTo(2.4, 2.4);
                ctx.lineTo(13.6, 13.6);
                ctx.stroke();
            }
            break;

        case "close":
            ctx.beginPath();
            ctx.moveTo(4.2, 4.2);
            ctx.lineTo(11.8, 11.8);
            ctx.moveTo(11.8, 4.2);
            ctx.lineTo(4.2, 11.8);
            ctx.stroke();
            break;

        case "trash":
            ctx.beginPath();
            ctx.moveTo(3.2, 4.6);
            ctx.lineTo(12.8, 4.6);
            ctx.moveTo(6.2, 4.6);
            ctx.lineTo(6.6, 2.8);
            ctx.lineTo(9.4, 2.8);
            ctx.lineTo(9.8, 4.6);
            ctx.moveTo(4.6, 4.6);
            ctx.lineTo(5.2, 13.2);
            ctx.lineTo(10.8, 13.2);
            ctx.lineTo(11.4, 4.6);
            ctx.stroke();
            break;

        case "refresh":
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 4.8, -Math.PI * 0.65, Math.PI * 1.05);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(5.6, 2.8);
            ctx.lineTo(5.4, 5.6);
            ctx.lineTo(8.2, 5.2);
            ctx.stroke();
            break;
        }

        ctx.restore();
    }
}
