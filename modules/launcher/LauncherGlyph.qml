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
        case "grid":
            ctx.beginPath();
            ctx.roundedRect(2.2, 2.2, 4.6, 4.6, 1.2, 1.2);
            ctx.roundedRect(9.2, 2.2, 4.6, 4.6, 1.2, 1.2);
            ctx.roundedRect(2.2, 9.2, 4.6, 4.6, 1.2, 1.2);
            ctx.roundedRect(9.2, 9.2, 4.6, 4.6, 1.2, 1.2);
            ctx.stroke();
            break;

        case "list":
            ctx.beginPath();
            ctx.arc(3.0, 4.0, 0.9, 0, Math.PI * 2);
            ctx.arc(3.0, 8.0, 0.9, 0, Math.PI * 2);
            ctx.arc(3.0, 12.0, 0.9, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.moveTo(6.0, 4.0);
            ctx.lineTo(13.6, 4.0);
            ctx.moveTo(6.0, 8.0);
            ctx.lineTo(13.6, 8.0);
            ctx.moveTo(6.0, 12.0);
            ctx.lineTo(11.4, 12.0);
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

        case "launch":
            ctx.beginPath();
            ctx.moveTo(4.2, 3.2);
            ctx.lineTo(12.8, 8.0);
            ctx.lineTo(4.2, 12.8);
            ctx.closePath();
            if (root.filled)
                ctx.fill();
            else
                ctx.stroke();
            break;

        case "eye":
            ctx.beginPath();
            ctx.moveTo(1.8, 8.0);
            ctx.quadraticCurveTo(8.0, 2.2, 14.2, 8.0);
            ctx.quadraticCurveTo(8.0, 13.8, 1.8, 8.0);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 2.1, 0, Math.PI * 2);
            ctx.stroke();
            break;

        case "eye_off":
            ctx.beginPath();
            ctx.moveTo(1.8, 8.0);
            ctx.quadraticCurveTo(8.0, 2.2, 14.2, 8.0);
            ctx.quadraticCurveTo(8.0, 13.8, 1.8, 8.0);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(2.8, 2.8);
            ctx.lineTo(13.2, 13.2);
            ctx.stroke();
            break;

        case "clock":
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 5.6, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(8.0, 4.6);
            ctx.lineTo(8.0, 8.2);
            ctx.lineTo(10.6, 9.8);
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

        case "power":
            ctx.beginPath();
            ctx.arc(8.0, 8.6, 5.0, -Math.PI * 0.28, Math.PI * 1.28);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(8.0, 2.2);
            ctx.lineTo(8.0, 7.6);
            ctx.stroke();
            break;

        // Glifos del rail vertical de categorías
        case "cat_internet":
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 5.6, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.ellipse(5.3, 2.4, 5.4, 11.2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(2.6, 6.2);
            ctx.lineTo(13.4, 6.2);
            ctx.moveTo(2.6, 9.8);
            ctx.lineTo(13.4, 9.8);
            ctx.stroke();
            break;

        case "cat_games":
            ctx.beginPath();
            ctx.roundedRect(1.8, 4.2, 12.4, 7.6, 3.2, 3.2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(5.2, 6.6);
            ctx.lineTo(5.2, 9.4);
            ctx.moveTo(3.8, 8.0);
            ctx.lineTo(6.6, 8.0);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(10.4, 7.2, 0.7, 0, Math.PI * 2);
            ctx.arc(11.9, 8.8, 0.7, 0, Math.PI * 2);
            ctx.fill();
            break;

        case "cat_dev":
            ctx.beginPath();
            ctx.moveTo(5.6, 4.4);
            ctx.lineTo(2.2, 8.0);
            ctx.lineTo(5.6, 11.6);
            ctx.moveTo(10.4, 4.4);
            ctx.lineTo(13.8, 8.0);
            ctx.lineTo(10.4, 11.6);
            ctx.moveTo(9.0, 3.2);
            ctx.lineTo(7.0, 12.8);
            ctx.stroke();
            break;

        case "cat_media":
            ctx.beginPath();
            ctx.roundedRect(2.0, 3.0, 12.0, 10.0, 2.2, 2.2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(6.6, 5.6);
            ctx.lineTo(10.8, 8.0);
            ctx.lineTo(6.6, 10.4);
            ctx.closePath();
            ctx.stroke();
            break;

        case "cat_office":
            ctx.beginPath();
            ctx.roundedRect(3.2, 2.2, 9.6, 11.6, 1.5, 1.5);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(5.6, 5.6);
            ctx.lineTo(10.4, 5.6);
            ctx.moveTo(5.6, 8.2);
            ctx.lineTo(10.4, 8.2);
            ctx.moveTo(5.6, 10.8);
            ctx.lineTo(8.8, 10.8);
            ctx.stroke();
            break;

        case "cat_graphics":
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 5.6, Math.PI * 0.35, Math.PI * 1.95, false);
            ctx.quadraticCurveTo(9.6, 8.8, 9.4, 13.0);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(5.6, 5.8, 0.85, 0, Math.PI * 2);
            ctx.arc(9.2, 5.2, 0.85, 0, Math.PI * 2);
            ctx.arc(5.2, 9.4, 0.85, 0, Math.PI * 2);
            ctx.fill();
            break;

        case "cat_system":
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 2.2, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 4.6, 0, Math.PI * 2);
            ctx.stroke();
            for (let i = 0; i < 8; i++) {
                const a = (Math.PI * 2 * i) / 8;
                ctx.beginPath();
                ctx.moveTo(8.0 + Math.cos(a) * 4.6, 8.0 + Math.sin(a) * 4.6);
                ctx.lineTo(8.0 + Math.cos(a) * 6.2, 8.0 + Math.sin(a) * 6.2);
                ctx.stroke();
            }
            break;

        case "cat_utility":
            ctx.beginPath();
            ctx.moveTo(8.0, 2.2);
            ctx.lineTo(13.6, 8.0);
            ctx.lineTo(8.0, 13.8);
            ctx.lineTo(2.4, 8.0);
            ctx.closePath();
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 1.5, 0, Math.PI * 2);
            ctx.stroke();
            break;
        }

        ctx.restore();
    }
}
