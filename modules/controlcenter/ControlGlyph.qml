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
        case "wifi":
        case "wifi_off":
            ctx.beginPath();
            ctx.arc(8.0, 12.6, 5.2, -Math.PI * 0.78, -Math.PI * 0.22);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(8.0, 12.6, 8.2, -Math.PI * 0.80, -Math.PI * 0.20);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(8.0, 12.4, 1.15, 0, Math.PI * 2);
            ctx.fill();
            if (root.name === "wifi_off") {
                ctx.beginPath();
                ctx.moveTo(2.4, 2.4);
                ctx.lineTo(13.6, 13.6);
                ctx.stroke();
            }
            break;

        case "ethernet":
            ctx.beginPath();
            ctx.roundedRect(2.6, 3.0, 10.8, 7.6, 1.5, 1.5);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(6.0, 10.6);
            ctx.lineTo(6.0, 13.0);
            ctx.moveTo(10.0, 10.6);
            ctx.lineTo(10.0, 13.0);
            ctx.moveTo(4.0, 13.0);
            ctx.lineTo(12.0, 13.0);
            ctx.stroke();
            break;

        case "bluetooth":
            ctx.beginPath();
            ctx.moveTo(8.0, 2.2);
            ctx.lineTo(8.0, 13.8);
            ctx.lineTo(11.8, 10.6);
            ctx.lineTo(4.4, 5.2);
            ctx.moveTo(8.0, 2.2);
            ctx.lineTo(11.8, 5.4);
            ctx.lineTo(4.4, 10.8);
            ctx.stroke();
            break;

        case "power_profile":
            // Rayo minimalista
            ctx.beginPath();
            ctx.moveTo(9.4, 2.0);
            ctx.lineTo(3.8, 8.8);
            ctx.lineTo(8.0, 8.8);
            ctx.lineTo(6.6, 14.0);
            ctx.lineTo(12.2, 7.2);
            ctx.lineTo(8.0, 7.2);
            ctx.closePath();
            ctx.stroke();
            break;

        case "nightlight":
            // Media luna
            ctx.beginPath();
            ctx.arc(8.4, 8.0, 5.2, Math.PI * 0.22, Math.PI * 1.45, false);
            ctx.quadraticCurveTo(8.0, 8.2, 12.2, 11.4);
            ctx.closePath();
            ctx.stroke();
            break;

        case "awake":
            // Ojo / mantener despierto (o sol discreto)
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 2.8, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(8.0, 1.8); ctx.lineTo(8.0, 3.4);
            ctx.moveTo(8.0, 12.6); ctx.lineTo(8.0, 14.2);
            ctx.moveTo(1.8, 8.0); ctx.lineTo(3.4, 8.0);
            ctx.moveTo(12.6, 8.0); ctx.lineTo(14.2, 8.0);
            ctx.moveTo(3.6, 3.6); ctx.lineTo(4.7, 4.7);
            ctx.moveTo(11.3, 11.3); ctx.lineTo(12.4, 12.4);
            ctx.moveTo(12.4, 3.6); ctx.lineTo(11.3, 4.7);
            ctx.moveTo(4.7, 11.3); ctx.lineTo(3.6, 12.4);
            ctx.stroke();
            break;

        case "volume_high":
        case "volume_low":
        case "volume_muted":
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
                ctx.arc(8.2, 8.0, 5.2, -0.72, 0.72);
                ctx.stroke();
            } else if (root.name === "volume_low") {
                ctx.beginPath();
                ctx.arc(8.2, 8.0, 3.2, -0.75, 0.75);
                ctx.stroke();
            } else {
                ctx.beginPath();
                ctx.moveTo(10.6, 5.8);
                ctx.lineTo(14.0, 10.2);
                ctx.moveTo(14.0, 5.8);
                ctx.lineTo(10.6, 10.2);
                ctx.stroke();
            }
            break;

        case "mic":
        case "mic_muted":
            ctx.beginPath();
            ctx.roundedRect(5.8, 2.2, 4.4, 7.2, 2.2, 2.2);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(8.0, 7.6, 4.4, 0, Math.PI, false);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(8.0, 12.0);
            ctx.lineTo(8.0, 14.0);
            ctx.moveTo(5.4, 14.0);
            ctx.lineTo(10.6, 14.0);
            ctx.stroke();
            if (root.name === "mic_muted") {
                ctx.beginPath();
                ctx.moveTo(2.6, 2.6);
                ctx.lineTo(13.4, 13.4);
                ctx.stroke();
            }
            break;

        case "chevron_right":
            ctx.beginPath();
            ctx.moveTo(6.0, 3.6);
            ctx.lineTo(10.4, 8.0);
            ctx.lineTo(6.0, 12.4);
            ctx.stroke();
            break;

        case "chevron_left":
            ctx.beginPath();
            ctx.moveTo(10.0, 3.6);
            ctx.lineTo(5.6, 8.0);
            ctx.lineTo(10.0, 12.4);
            ctx.stroke();
            break;

        case "chevron_down":
            ctx.beginPath();
            ctx.moveTo(3.8, 6.0);
            ctx.lineTo(8.0, 10.2);
            ctx.lineTo(12.2, 6.0);
            ctx.stroke();
            break;

        case "check":
            ctx.beginPath();
            ctx.moveTo(3.4, 8.2);
            ctx.lineTo(6.6, 11.4);
            ctx.lineTo(12.8, 4.6);
            ctx.stroke();
            break;

        case "lock":
            ctx.beginPath();
            ctx.roundedRect(3.6, 7.4, 8.8, 6.0, 1.4, 1.4);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(8.0, 6.2, 2.6, Math.PI, 0, false);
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

        case "close":
            ctx.beginPath();
            ctx.moveTo(4.0, 4.0);
            ctx.lineTo(12.0, 12.0);
            ctx.moveTo(12.0, 4.0);
            ctx.lineTo(4.0, 12.0);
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

        case "settings":
            // Engranaje minimalista
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 2.3, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 4.9, 0, Math.PI * 2);
            ctx.stroke();
            for (let i = 0; i < 8; i++) {
                const a = (Math.PI * 2 * i) / 8;
                ctx.beginPath();
                ctx.moveTo(8.0 + Math.cos(a) * 4.9, 8.0 + Math.sin(a) * 4.9);
                ctx.lineTo(8.0 + Math.cos(a) * 6.5, 8.0 + Math.sin(a) * 6.5);
                ctx.stroke();
            }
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

        case "folder":
            ctx.beginPath();
            ctx.moveTo(2.0, 4.4);
            ctx.quadraticCurveTo(2.0, 3.0, 3.4, 3.0);
            ctx.lineTo(6.4, 3.0);
            ctx.lineTo(8.0, 4.8);
            ctx.lineTo(12.6, 4.8);
            ctx.quadraticCurveTo(14.0, 4.8, 14.0, 6.2);
            ctx.lineTo(14.0, 11.6);
            ctx.quadraticCurveTo(14.0, 13.0, 12.6, 13.0);
            ctx.lineTo(3.4, 13.0);
            ctx.quadraticCurveTo(2.0, 13.0, 2.0, 11.6);
            ctx.closePath();
            ctx.stroke();
            break;

        case "palette":
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 5.8, Math.PI * 0.36, Math.PI * 1.94, false);
            ctx.quadraticCurveTo(10.0, 8.8, 9.6, 13.2);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(5.6, 5.8, 0.9, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.arc(9.4, 5.2, 0.9, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.arc(5.2, 9.6, 0.9, 0, Math.PI * 2);
            ctx.fill();
            break;

        case "layout":
            ctx.beginPath();
            ctx.roundedRect(2.2, 2.6, 11.6, 10.8, 1.8, 1.8);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(2.2, 6.0);
            ctx.lineTo(13.8, 6.0);
            ctx.moveTo(6.0, 6.0);
            ctx.lineTo(6.0, 13.4);
            ctx.stroke();
            break;

        case "calendar":
            ctx.beginPath();
            ctx.roundedRect(2.2, 3.6, 11.6, 10.2, 1.8, 1.8);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(2.2, 6.8);
            ctx.lineTo(13.8, 6.8);
            ctx.moveTo(5.2, 2.0);
            ctx.lineTo(5.2, 4.4);
            ctx.moveTo(10.8, 2.0);
            ctx.lineTo(10.8, 4.4);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(5.6, 9.8, 0.85, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.arc(8.0, 9.8, 0.85, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.arc(10.4, 9.8, 0.85, 0, Math.PI * 2);
            ctx.fill();
            break;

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
            ctx.arc(3.2, 4.0, 0.9, 0, Math.PI * 2);
            ctx.arc(3.2, 8.0, 0.9, 0, Math.PI * 2);
            ctx.arc(3.2, 12.0, 0.9, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.moveTo(6.2, 4.0);
            ctx.lineTo(13.6, 4.0);
            ctx.moveTo(6.2, 8.0);
            ctx.lineTo(13.6, 8.0);
            ctx.moveTo(6.2, 12.0);
            ctx.lineTo(11.6, 12.0);
            ctx.stroke();
            break;

        case "plug":
            ctx.beginPath();
            ctx.moveTo(6.0, 2.2);
            ctx.lineTo(6.0, 5.6);
            ctx.moveTo(10.0, 2.2);
            ctx.lineTo(10.0, 5.6);
            ctx.stroke();
            ctx.beginPath();
            ctx.roundedRect(4.0, 5.6, 8.0, 4.2, 2.0, 2.0);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(8.0, 9.8);
            ctx.lineTo(8.0, 13.8);
            ctx.stroke();
            break;

        case "export":
            ctx.beginPath();
            ctx.moveTo(8.0, 10.2);
            ctx.lineTo(8.0, 2.6);
            ctx.moveTo(5.0, 5.4);
            ctx.lineTo(8.0, 2.4);
            ctx.lineTo(11.0, 5.4);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(2.8, 9.8);
            ctx.lineTo(2.8, 12.2);
            ctx.lineTo(4.0, 13.4);
            ctx.lineTo(12.0, 13.4);
            ctx.lineTo(13.2, 12.2);
            ctx.lineTo(13.2, 9.8);
            ctx.stroke();
            break;

        case "import":
            ctx.beginPath();
            ctx.moveTo(8.0, 2.4);
            ctx.lineTo(8.0, 10.0);
            ctx.moveTo(5.0, 7.2);
            ctx.lineTo(8.0, 10.2);
            ctx.lineTo(11.0, 7.2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(2.8, 9.8);
            ctx.lineTo(2.8, 12.2);
            ctx.lineTo(4.0, 13.4);
            ctx.lineTo(12.0, 13.4);
            ctx.lineTo(13.2, 12.2);
            ctx.lineTo(13.2, 9.8);
            ctx.stroke();
            break;
        }

        ctx.restore();
    }
}
