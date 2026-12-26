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

        case "logout":
            ctx.beginPath();
            ctx.moveTo(7.4, 2.8);
            ctx.lineTo(3.8, 2.8);
            ctx.quadraticCurveTo(2.6, 2.8, 2.6, 4.0);
            ctx.lineTo(2.6, 12.0);
            ctx.quadraticCurveTo(2.6, 13.2, 3.8, 13.2);
            ctx.lineTo(7.4, 13.2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(6.4, 8.0);
            ctx.lineTo(13.2, 8.0);
            ctx.moveTo(10.4, 5.2);
            ctx.lineTo(13.2, 8.0);
            ctx.lineTo(10.4, 10.8);
            ctx.stroke();
            break;

        case "record":
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 4.6, 0, Math.PI * 2);
            ctx.fill();
            break;

        case "obs_play":
            ctx.beginPath();
            ctx.moveTo(4.6, 2.8);
            ctx.lineTo(13.0, 8.0);
            ctx.lineTo(4.6, 13.2);
            ctx.closePath();
            ctx.fill();
            break;

        case "obs_pause":
            ctx.beginPath();
            ctx.roundedRect(3.8, 3.0, 3.0, 10.0, 0.9, 0.9);
            ctx.roundedRect(9.2, 3.0, 3.0, 10.0, 0.9, 0.9);
            ctx.fill();
            break;

        case "obs_stop":
            ctx.beginPath();
            ctx.roundedRect(3.4, 3.4, 9.2, 9.2, 1.4, 1.4);
            ctx.fill();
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

        case "refresh":
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 4.8, -Math.PI * 0.72, Math.PI * 0.92);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(5.1, 2.6);
            ctx.lineTo(4.7, 5.4);
            ctx.lineTo(7.5, 5.2);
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

        case "calendar":
            ctx.beginPath();
            ctx.roundedRect(2.4, 3.6, 11.2, 10.2, 1.8, 1.8);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(2.4, 6.8);
            ctx.lineTo(13.6, 6.8);
            ctx.moveTo(5.4, 2.0);
            ctx.lineTo(5.4, 4.6);
            ctx.moveTo(10.6, 2.0);
            ctx.lineTo(10.6, 4.6);
            ctx.stroke();
            break;

        case "cpu":
            ctx.beginPath();
            ctx.roundedRect(4.4, 4.4, 7.2, 7.2, 1.2, 1.2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(6.2, 2.2);
            ctx.lineTo(6.2, 4.2);
            ctx.moveTo(9.8, 2.2);
            ctx.lineTo(9.8, 4.2);
            ctx.moveTo(6.2, 11.8);
            ctx.lineTo(6.2, 13.8);
            ctx.moveTo(9.8, 11.8);
            ctx.lineTo(9.8, 13.8);
            ctx.moveTo(2.2, 6.2);
            ctx.lineTo(4.2, 6.2);
            ctx.moveTo(2.2, 9.8);
            ctx.lineTo(4.2, 9.8);
            ctx.moveTo(11.8, 6.2);
            ctx.lineTo(13.8, 6.2);
            ctx.moveTo(11.8, 9.8);
            ctx.lineTo(13.8, 9.8);
            ctx.stroke();
            break;

        case "weather_sun":
            ctx.beginPath();
            ctx.arc(8.0, 8.0, 3.0, 0, Math.PI * 2);
            ctx.stroke();
            for (let i = 0; i < 8; i++) {
                const a = (Math.PI * 2 * i) / 8;
                ctx.beginPath();
                ctx.moveTo(8.0 + Math.cos(a) * 4.8, 8.0 + Math.sin(a) * 4.8);
                ctx.lineTo(8.0 + Math.cos(a) * 6.4, 8.0 + Math.sin(a) * 6.4);
                ctx.stroke();
            }
            break;

        case "weather_moon":
            ctx.beginPath();
            ctx.arc(8.5, 8.0, 4.9, 0.75, Math.PI * 1.82);
            ctx.quadraticCurveTo(7.2, 7.6, 8.5 + Math.cos(0.75) * 4.9, 8.0 + Math.sin(0.75) * 4.9);
            ctx.stroke();
            break;

        case "weather_cloud":
            ctx.beginPath();
            ctx.moveTo(4.2, 12.2);
            ctx.lineTo(12.2, 12.2);
            ctx.arc(12.0, 9.8, 2.4, Math.PI * 0.5, -Math.PI * 0.45, true);
            ctx.arc(7.8, 7.2, 3.2, -0.25, Math.PI, true);
            ctx.arc(4.2, 9.9, 2.3, -Math.PI * 0.5, Math.PI * 0.5, true);
            ctx.closePath();
            ctx.stroke();
            break;

        case "weather_partly":
            // Sol sutil detrás
            ctx.beginPath();
            ctx.arc(10.8, 5.4, 2.1, -Math.PI * 0.9, Math.PI * 0.35);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(10.8, 1.8);
            ctx.lineTo(10.8, 2.6);
            ctx.moveTo(14.3, 5.4);
            ctx.lineTo(13.6, 5.4);
            ctx.moveTo(13.3, 2.9);
            ctx.lineTo(12.8, 3.4);
            ctx.stroke();
            // Nube delante
            ctx.beginPath();
            ctx.moveTo(3.6, 12.8);
            ctx.lineTo(10.6, 12.8);
            ctx.arc(10.4, 10.6, 2.2, Math.PI * 0.5, -Math.PI * 0.45, true);
            ctx.arc(6.8, 8.6, 2.6, -0.2, Math.PI, true);
            ctx.arc(3.6, 10.7, 2.1, -Math.PI * 0.5, Math.PI * 0.5, true);
            ctx.closePath();
            ctx.stroke();
            break;

        case "weather_fog":
            ctx.beginPath();
            ctx.moveTo(3.6, 9.2);
            ctx.lineTo(12.4, 9.2);
            ctx.arc(11.6, 7.2, 2.1, Math.PI * 0.5, -Math.PI * 0.45, true);
            ctx.arc(7.6, 5.4, 2.6, -0.2, Math.PI, true);
            ctx.arc(4.2, 7.4, 1.9, -Math.PI * 0.5, Math.PI * 0.5, true);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(2.8, 11.6);
            ctx.lineTo(13.2, 11.6);
            ctx.moveTo(4.2, 13.8);
            ctx.lineTo(11.8, 13.8);
            ctx.stroke();
            break;

        case "weather_rain":
            ctx.beginPath();
            ctx.moveTo(4.2, 9.4);
            ctx.lineTo(12.0, 9.4);
            ctx.arc(11.8, 7.3, 2.1, Math.PI * 0.5, -Math.PI * 0.45, true);
            ctx.arc(7.8, 5.2, 2.7, -0.2, Math.PI, true);
            ctx.arc(4.2, 7.4, 2.0, -Math.PI * 0.5, Math.PI * 0.5, true);
            ctx.closePath();
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(5.6, 11.6);
            ctx.lineTo(4.8, 14.0);
            ctx.moveTo(8.8, 11.6);
            ctx.lineTo(8.0, 14.0);
            ctx.moveTo(11.8, 11.6);
            ctx.lineTo(11.0, 14.0);
            ctx.stroke();
            break;

        case "weather_snow":
            ctx.beginPath();
            ctx.moveTo(4.2, 9.4);
            ctx.lineTo(12.0, 9.4);
            ctx.arc(11.8, 7.3, 2.1, Math.PI * 0.5, -Math.PI * 0.45, true);
            ctx.arc(7.8, 5.2, 2.7, -0.2, Math.PI, true);
            ctx.arc(4.2, 7.4, 2.0, -Math.PI * 0.5, Math.PI * 0.5, true);
            ctx.closePath();
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(5.4, 12.6, 0.8, 0, Math.PI * 2);
            ctx.arc(8.4, 13.6, 0.8, 0, Math.PI * 2);
            ctx.arc(11.2, 12.4, 0.8, 0, Math.PI * 2);
            ctx.fill();
            break;

        case "weather_storm":
            ctx.beginPath();
            ctx.moveTo(4.2, 9.2);
            ctx.lineTo(12.0, 9.2);
            ctx.arc(11.8, 7.1, 2.1, Math.PI * 0.5, -Math.PI * 0.45, true);
            ctx.arc(7.8, 5.0, 2.7, -0.2, Math.PI, true);
            ctx.arc(4.2, 7.2, 2.0, -Math.PI * 0.5, Math.PI * 0.5, true);
            ctx.closePath();
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(8.8, 9.8);
            ctx.lineTo(6.8, 12.5);
            ctx.lineTo(8.6, 12.5);
            ctx.lineTo(7.4, 14.8);
            ctx.stroke();
            break;
        }

        ctx.restore();
    }
}
