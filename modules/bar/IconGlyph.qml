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
        case "logo":
            // Marca geométrica minimalista (cuatro cuadrados suaves)
            ctx.beginPath();
            ctx.roundedRect(2.2, 2.2, 4.6, 4.6, 1.3, 1.3);
            ctx.roundedRect(9.2, 2.2, 4.6, 4.6, 1.3, 1.3);
            ctx.roundedRect(2.2, 9.2, 4.6, 4.6, 1.3, 1.3);
            ctx.roundedRect(9.2, 9.2, 4.6, 4.6, 1.3, 1.3);
            ctx.fill();
            break;

        case "window":
            ctx.beginPath();
            ctx.roundedRect(2.0, 2.6, 12.0, 10.8, 2.0, 2.0);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(2.0, 5.8);
            ctx.lineTo(14.0, 5.8);
            ctx.stroke();
            break;

        case "volume_high":
        case "volume_low":
        case "volume_muted":
            // Altavoz base
            ctx.beginPath();
            ctx.moveTo(2.2, 6.2);
            ctx.lineTo(5.0, 6.2);
            ctx.lineTo(8.2, 3.2);
            ctx.lineTo(8.2, 12.8);
            ctx.lineTo(5.0, 9.8);
            ctx.lineTo(2.2, 9.8);
            ctx.closePath();
            ctx.stroke();

            if (root.name === "volume_high") {
                ctx.beginPath();
                ctx.arc(8.2, 8.0, 3.0, -0.75, 0.75);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(8.2, 8.0, 5.4, -0.72, 0.72);
                ctx.stroke();
            } else if (root.name === "volume_low") {
                ctx.beginPath();
                ctx.arc(8.2, 8.0, 3.2, -0.75, 0.75);
                ctx.stroke();
            } else {
                ctx.beginPath();
                ctx.moveTo(10.6, 5.8);
                ctx.lineTo(14.2, 10.2);
                ctx.moveTo(14.2, 5.8);
                ctx.lineTo(10.6, 10.2);
                ctx.stroke();
            }
            break;

        case "power":
            ctx.beginPath();
            ctx.arc(8.0, 8.6, 5.0, -Math.PI * 0.28, Math.PI * 1.28);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(8.0, 2.2);
            ctx.lineTo(8.0, 7.6);
            ctx.stroke();
            break;

        case "lock":
            ctx.beginPath();
            ctx.roundedRect(3.2, 7.2, 9.6, 6.6, 1.6, 1.6);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(8.0, 6.2, 2.8, Math.PI, 0, false);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(8.0, 10.4, 0.9, 0, Math.PI * 2);
            ctx.fill();
            break;

        case "reboot":
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 5.0, -Math.PI * 0.65, Math.PI * 1.05);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(5.6, 2.6);
            ctx.lineTo(5.3, 5.6);
            ctx.lineTo(8.3, 5.2);
            ctx.stroke();
            break;

        case "chevron_left":
            ctx.beginPath();
            ctx.moveTo(10.2, 3.6);
            ctx.lineTo(5.8, 8.0);
            ctx.lineTo(10.2, 12.4);
            ctx.stroke();
            break;

        case "chevron_right":
            ctx.beginPath();
            ctx.moveTo(5.8, 3.6);
            ctx.lineTo(10.2, 8.0);
            ctx.lineTo(5.8, 12.4);
            ctx.stroke();
            break;

        case "overview":
            // Tres rectángulos representando la Vista General de ventanas
            ctx.beginPath();
            ctx.roundedRect(1.8, 2.6, 5.4, 4.6, 1.1, 1.1);
            ctx.roundedRect(8.8, 2.6, 5.4, 4.6, 1.1, 1.1);
            ctx.roundedRect(4.2, 8.8, 7.6, 4.6, 1.1, 1.1);
            ctx.stroke();
            break;

        case "sliders":
            // Icono minimalista de ajustes rápidos (dos deslizadores)
            ctx.beginPath();
            ctx.moveTo(2.4, 5.0);
            ctx.lineTo(13.6, 5.0);
            ctx.moveTo(2.4, 11.0);
            ctx.lineTo(13.6, 11.0);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(6.0, 5.0, 1.9, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.arc(10.2, 11.0, 1.9, 0, Math.PI * 2);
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

        case "plus":
            ctx.beginPath();
            ctx.moveTo(8.0, 3.0);
            ctx.lineTo(8.0, 13.0);
            ctx.moveTo(3.0, 8.0);
            ctx.lineTo(13.0, 8.0);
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
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(8.0, 9.0);
            ctx.lineTo(8.0, 13.6);
            ctx.stroke();
            break;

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
        }

        ctx.restore();
    }
}
