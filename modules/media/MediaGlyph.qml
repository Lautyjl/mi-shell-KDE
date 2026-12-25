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
        case "play":
            ctx.beginPath();
            ctx.moveTo(4.6, 2.8);
            ctx.lineTo(13.0, 8.0);
            ctx.lineTo(4.6, 13.2);
            ctx.closePath();
            ctx.fill();
            break;

        case "pause":
            ctx.beginPath();
            ctx.roundedRect(3.8, 3.0, 3.0, 10.0, 0.9, 0.9);
            ctx.roundedRect(9.2, 3.0, 3.0, 10.0, 0.9, 0.9);
            ctx.fill();
            break;

        case "prev":
            ctx.beginPath();
            ctx.moveTo(3.4, 3.4);
            ctx.lineTo(3.4, 12.6);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(12.4, 3.4);
            ctx.lineTo(5.8, 8.0);
            ctx.lineTo(12.4, 12.6);
            ctx.closePath();
            ctx.fill();
            break;

        case "next":
            ctx.beginPath();
            ctx.moveTo(12.6, 3.4);
            ctx.lineTo(12.6, 12.6);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(3.6, 3.4);
            ctx.lineTo(10.2, 8.0);
            ctx.lineTo(3.6, 12.6);
            ctx.closePath();
            ctx.fill();
            break;

        case "music":
            ctx.beginPath();
            ctx.moveTo(6.6, 11.4);
            ctx.lineTo(6.6, 3.6);
            ctx.lineTo(12.8, 2.4);
            ctx.lineTo(12.8, 10.0);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(4.8, 11.8, 2.0, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.arc(11.0, 10.4, 2.0, 0, Math.PI * 2);
            ctx.fill();
            break;

        case "close":
            ctx.beginPath();
            ctx.moveTo(4.0, 4.0);
            ctx.lineTo(12.0, 12.0);
            ctx.moveTo(12.0, 4.0);
            ctx.lineTo(4.0, 12.0);
            ctx.stroke();
            break;

        case "external":
            ctx.beginPath();
            ctx.moveTo(9.0, 3.0);
            ctx.lineTo(13.0, 3.0);
            ctx.lineTo(13.0, 7.0);
            ctx.moveTo(12.8, 3.2);
            ctx.lineTo(7.4, 8.6);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(7.2, 3.6);
            ctx.lineTo(4.2, 3.6);
            ctx.quadraticCurveTo(3.0, 3.6, 3.0, 4.8);
            ctx.lineTo(3.0, 11.8);
            ctx.quadraticCurveTo(3.0, 13.0, 4.2, 13.0);
            ctx.lineTo(11.2, 13.0);
            ctx.quadraticCurveTo(12.4, 13.0, 12.4, 11.8);
            ctx.lineTo(12.4, 8.8);
            ctx.stroke();
            break;

        case "waves":
            ctx.beginPath();
            ctx.moveTo(2.4, 8.0);
            ctx.lineTo(2.4, 8.0);
            ctx.moveTo(4.6, 5.4);
            ctx.lineTo(4.6, 10.6);
            ctx.moveTo(7.0, 2.8);
            ctx.lineTo(7.0, 13.2);
            ctx.moveTo(9.4, 4.6);
            ctx.lineTo(9.4, 11.4);
            ctx.moveTo(11.8, 6.2);
            ctx.lineTo(11.8, 9.8);
            ctx.moveTo(13.8, 7.4);
            ctx.lineTo(13.8, 8.6);
            ctx.stroke();
            break;

        case "classic":
            ctx.beginPath();
            ctx.roundedRect(2.6, 3.2, 4.6, 4.6, 1.0, 1.0);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(8.8, 4.6);
            ctx.lineTo(13.4, 4.6);
            ctx.moveTo(8.8, 7.2);
            ctx.lineTo(12.4, 7.2);
            ctx.moveTo(2.8, 10.8);
            ctx.lineTo(13.4, 10.8);
            ctx.moveTo(2.8, 13.0);
            ctx.lineTo(10.0, 13.0);
            ctx.stroke();
            break;
        }

        ctx.restore();
    }
}
