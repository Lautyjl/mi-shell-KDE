import QtQuick
import "../../config"
import "../../theme"

Canvas {
    id: root

    property string name: ""
    property color strokeColor: Theme.textPrimary
    property real size: Math.round(Theme.iconSize * Config.uiScale)
    property real strokeWidth: 1.6
    property bool filled: false

    implicitWidth: Math.round(size)
    implicitHeight: Math.round(size)
    width: Math.round(size)
    height: Math.round(size)
    antialiasing: true
    renderTarget: Canvas.FramebufferObject

    onNameChanged: requestPaint()
    onStrokeColorChanged: requestPaint()
    onSizeChanged: requestPaint()
    onFilledChanged: requestPaint()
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
        case "search":
            ctx.beginPath();
            ctx.arc(6.8, 6.8, 4.4, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(10.1, 10.1);
            ctx.lineTo(13.8, 13.8);
            ctx.stroke();
            break;

        case "apps":
            ctx.beginPath();
            ctx.roundedRect(2.2, 2.2, 4.6, 4.6, 1.2, 1.2);
            ctx.roundedRect(9.2, 2.2, 4.6, 4.6, 1.2, 1.2);
            ctx.roundedRect(2.2, 9.2, 4.6, 4.6, 1.2, 1.2);
            ctx.roundedRect(9.2, 9.2, 4.6, 4.6, 1.2, 1.2);
            ctx.stroke();
            break;

        case "clipboard":
            ctx.beginPath();
            ctx.roundedRect(3.2, 3.6, 9.6, 10.4, 1.6, 1.6);
            ctx.stroke();
            ctx.beginPath();
            ctx.roundedRect(5.6, 1.8, 4.8, 2.8, 1.0, 1.0);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(5.6, 8.0);
            ctx.lineTo(10.4, 8.0);
            ctx.moveTo(5.6, 10.8);
            ctx.lineTo(9.0, 10.8);
            ctx.stroke();
            break;

        case "close":
            ctx.beginPath();
            ctx.moveTo(4.0, 4.0);
            ctx.lineTo(12.0, 12.0);
            ctx.moveTo(12.0, 4.0);
            ctx.lineTo(4.0, 12.0);
            ctx.stroke();
            break;

        case "trash":
            ctx.beginPath();
            ctx.moveTo(2.8, 4.6);
            ctx.lineTo(13.2, 4.6);
            ctx.moveTo(5.8, 2.4);
            ctx.lineTo(10.2, 2.4);
            ctx.stroke();
            ctx.beginPath();
            ctx.roundedRect(4.0, 4.6, 8.0, 9.0, 1.2, 1.2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(6.8, 7.2);
            ctx.lineTo(6.8, 11.2);
            ctx.moveTo(9.2, 7.2);
            ctx.lineTo(9.2, 11.2);
            ctx.stroke();
            break;

        case "pin":
            ctx.beginPath();
            ctx.moveTo(5.2, 2.8);
            ctx.lineTo(10.8, 2.8);
            ctx.lineTo(10.0, 6.8);
            ctx.lineTo(12.2, 9.0);
            ctx.lineTo(3.8, 9.0);
            ctx.lineTo(6.0, 6.8);
            ctx.closePath();
            if (root.filled)
                ctx.fill();
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(8.0, 9.0);
            ctx.lineTo(8.0, 13.6);
            ctx.stroke();
            break;

        case "emoji":
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 5.8, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(6.0, 6.6, 0.75, 0, Math.PI * 2);
            ctx.arc(10.0, 6.6, 0.75, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.arc(8.0, 8.3, 3.0, Math.PI * 0.16, Math.PI * 0.84);
            ctx.stroke();
            break;

        case "wallpaper":
            ctx.beginPath();
            ctx.roundedRect(2.0, 3.0, 12.0, 10.0, 1.6, 1.6);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(5.6, 6.4, 1.2, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.moveTo(3.4, 11.4);
            ctx.lineTo(6.8, 8.2);
            ctx.lineTo(9.4, 10.6);
            ctx.lineTo(11.2, 8.9);
            ctx.lineTo(13.0, 11.4);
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

        case "check":
            ctx.beginPath();
            ctx.moveTo(3.4, 8.2);
            ctx.lineTo(6.6, 11.4);
            ctx.lineTo(12.8, 4.6);
            ctx.stroke();
            break;

        case "expand":
            ctx.beginPath();
            ctx.moveTo(9.4, 2.8);
            ctx.lineTo(13.2, 2.8);
            ctx.lineTo(13.2, 6.6);
            ctx.moveTo(13.0, 3.0);
            ctx.lineTo(9.0, 7.0);
            ctx.moveTo(6.6, 13.2);
            ctx.lineTo(2.8, 13.2);
            ctx.lineTo(2.8, 9.4);
            ctx.moveTo(3.0, 13.0);
            ctx.lineTo(7.0, 9.0);
            ctx.stroke();
            break;

        case "collapse":
            ctx.beginPath();
            ctx.moveTo(13.2, 2.8);
            ctx.lineTo(9.2, 6.8);
            ctx.moveTo(9.2, 3.2);
            ctx.lineTo(9.2, 6.8);
            ctx.lineTo(12.8, 6.8);
            ctx.moveTo(2.8, 13.2);
            ctx.lineTo(6.8, 9.2);
            ctx.moveTo(6.8, 12.8);
            ctx.lineTo(6.8, 9.2);
            ctx.lineTo(3.2, 9.2);
            ctx.stroke();
            break;
        }

        ctx.restore();
    }
}
