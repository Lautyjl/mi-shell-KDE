import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"
import "../../theme"
import "../media"

Item {
    id: root

    property bool liveActive: true
    property bool seeking: false
    property real seekFraction: 0

    readonly property bool isWavesMode: Config.musicPopupMode === "waves"
    readonly property real displayedProgress: root.seeking ? root.seekFraction : MediaService.progress
    readonly property real displayedPosition: root.seeking
        ? (MediaService.duration * root.seekFraction)
        : MediaService.position

    signal closeRequested()

    Component.onCompleted: {
        if (MediaService.hasActiveMedia)
            MediaService.syncPosition();
    }

    function commitSeek(mouseX, trackWidth) {
        if (!MediaService.canSeek || MediaService.duration <= 0 || trackWidth <= 0)
            return;
        const frac = Math.max(0, Math.min(1, mouseX / trackWidth));
        root.seekFraction = frac;
        MediaService.seekTo(frac * MediaService.duration);
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Math.round(Theme.spacingMd * Config.uiScale)

        // Cabecera fija: reproductor + estado + switch Clásico / Ondas
        RowLayout {
            readonly property int hdrH: Math.round(Theme.hubHeaderHeight * Config.uiScale)
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.minimumWidth: 0
            Layout.preferredHeight: hdrH
            Layout.maximumHeight: hdrH
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            Rectangle {
                readonly property int iconBox: Math.round(32 * Config.uiScale)
                Layout.fillHeight: false
                Layout.preferredWidth: iconBox
                Layout.preferredHeight: iconBox
                Layout.maximumHeight: iconBox
                implicitWidth: iconBox
                implicitHeight: iconBox
                radius: Theme.radiusSm
                color: Theme.hubAccentPillBg
                border.width: Theme.borderWidth
                border.color: Theme.hubAccentPillBorder

                MediaGlyph {
                    anchors.centerIn: parent
                    name: "music"
                    size: Math.round(Theme.iconSize * Config.uiScale + 2 * Config.uiScale)
                    strokeColor: Theme.surfaceAccent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: MediaService.hasActiveMedia ? MediaService.playerIdentity : "Música"
                    renderType: Text.NativeRendering
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round((Theme.fontSizeTitle + 2) * Config.uiScale)
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: {
                        if (!MediaService.hasActiveMedia)
                            return "Sin reproductor activo";
                        if (MediaService.isPlaying)
                            return "Reproduciendo";
                        if (MediaService.isPaused)
                            return "En pausa";
                        return "Detenido";
                    }
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    elide: Text.ElideRight
                }
            }

            // Switch segmentado Clásico | Ondas (sincronizado con Config.musicPopupMode)
            Rectangle {
                readonly property int segH: Math.round(Theme.hubSegmentHeight * Config.uiScale)
                readonly property int segPad: Math.round(Theme.hubSegmentPadding * Config.uiScale)
                Layout.fillHeight: false
                Layout.preferredHeight: segH
                Layout.maximumHeight: segH
                Layout.preferredWidth: Math.round(168 * Config.uiScale)
                implicitHeight: segH
                implicitWidth: Math.round(168 * Config.uiScale)
                radius: Math.round(height / 2)
                color: Theme.hubTabTrackBg
                border.width: Theme.borderWidth
                border.color: Theme.hubDivider

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: parent.segPad
                    spacing: Math.round(2 * Config.uiScale)

                    Rectangle {
                        readonly property bool active: !root.isWavesMode
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Math.round(height / 2)
                        color: active ? Theme.surfaceAccent : (classicMouse.containsMouse ? Theme.hubRowHoverBg : Theme.transparent)

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "Clásico"
                            renderType: Text.NativeRendering
                            color: parent.active ? Theme.textInverse : Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: parent.active ? Font.DemiBold : Font.Medium
                        }

                        MouseArea {
                            id: classicMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Config.setMusicPopupMode("classic")
                        }
                    }

                    Rectangle {
                        readonly property bool active: root.isWavesMode
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Math.round(height / 2)
                        color: active ? Theme.surfaceAccent : (wavesMouse.containsMouse ? Theme.hubRowHoverBg : Theme.transparent)

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "Ondas"
                            renderType: Text.NativeRendering
                            color: parent.active ? Theme.textInverse : Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: parent.active ? Font.DemiBold : Font.Medium
                        }

                        MouseArea {
                            id: wavesMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Config.setMusicPopupMode("waves")
                        }
                    }
                }
            }

            // Botón discreto para enfocar el reproductor
            Rectangle {
                visible: MediaService.hasActiveMedia && MediaService.canRaise
                readonly property int btnS: Math.round(30 * Config.uiScale)
                Layout.fillHeight: false
                Layout.preferredWidth: btnS
                Layout.preferredHeight: btnS
                Layout.maximumHeight: btnS
                implicitWidth: btnS
                implicitHeight: btnS
                radius: Math.round(height / 2)
                color: raiseMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                border.width: Theme.borderWidth
                border.color: Theme.glassBorderSubtle

                MediaGlyph {
                    anchors.centerIn: parent
                    name: "external"
                    size: Math.round(13 * Config.uiScale)
                    strokeColor: raiseMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                }

                MouseArea {
                    id: raiseMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        MediaService.raisePlayer();
                        root.closeRequested();
                    }
                }
            }
        }

        // Selector de reproductor si hay más de 1 activo
        Flow {
            visible: MediaService.playerCount > 1
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.maximumHeight: Math.round(34 * Config.uiScale)
            spacing: Math.round(Theme.spacingXs * Config.uiScale)
            clip: true

            Repeater {
                model: MediaService.players

                Rectangle {
                    id: playerChip
                    required property var modelData
                    readonly property bool isSelected: modelData.key === MediaService.activePlayerKey
                    readonly property int chipH: Math.round(Theme.hubMusicPlayerChipHeight * Config.uiScale)

                    height: chipH
                    width: Math.round(Math.min(chipLabel.implicitWidth, Math.round(140 * Config.uiScale)) + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                    radius: Math.round(height / 2)
                    color: playerChip.isSelected
                        ? Theme.surfaceAccent
                        : (chipMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                    border.width: Theme.borderWidth
                    border.color: playerChip.isSelected ? Theme.surfaceAccent : Theme.glassBorderSubtle

                    Text {
                        id: chipLabel
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, Math.round(140 * Config.uiScale))
                        text: playerChip.modelData.identity
                        renderType: Text.NativeRendering
                        color: playerChip.isSelected ? Theme.textInverse : Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        font.weight: playerChip.isSelected ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: chipMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.selectPlayer(playerChip.modelData.key)
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: Theme.borderWidth
            Layout.maximumHeight: Theme.borderWidth
            color: Theme.hubDivider
        }

        // Estado vacío si no hay reproducción MPRIS
        Rectangle {
            visible: !MediaService.hasActiveMedia
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 0
            radius: Theme.radiusMd
            color: Theme.glassCardBackground
            border.width: Theme.borderWidth
            border.color: Theme.glassBorderSubtle

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Math.round(68 * Config.uiScale)
                    Layout.preferredHeight: Math.round(68 * Config.uiScale)
                    implicitWidth: Math.round(68 * Config.uiScale)
                    implicitHeight: Math.round(68 * Config.uiScale)
                    radius: Math.round(height / 2)
                    color: Theme.hubEmptyPlateBg
                    border.width: Theme.borderWidth
                    border.color: Theme.hubDivider

                    MediaGlyph {
                        anchors.centerIn: parent
                        name: "music"
                        size: Math.round(28 * Config.uiScale)
                        strokeColor: Theme.textMuted
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Sin reproducción activa"
                    renderType: Text.NativeRendering
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeTitle * Config.uiScale)
                    font.weight: Font.DemiBold
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Abrí tu reproductor multimedia favorito para controlarlo desde aquí."
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                }
            }
        }

        // Contenido principal cuando hay media activa
        ColumnLayout {
            visible: MediaService.hasActiveMedia
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 0
            spacing: Math.round(Theme.spacingLg * Config.uiScale)

            // --- Modo Clásico ---
            Rectangle {
                visible: !root.isWavesMode
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                Layout.minimumHeight: 0
                radius: Theme.radiusMd
                color: Theme.glassCardBackground
                border.width: Theme.borderWidth
                border.color: Theme.glassBorderSubtle
                clip: true

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(Theme.spacingLg * Config.uiScale * 1.4)
                    spacing: Math.round(Theme.spacingLg * Config.uiScale * 1.6)

                    RoundedImage {
                        readonly property int artS: Math.round(Theme.hubMusicArtClassicSize * Config.uiScale)
                        Layout.fillHeight: false
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: artS
                        Layout.preferredHeight: artS
                        Layout.maximumHeight: artS
                        implicitWidth: artS
                        implicitHeight: artS
                        radius: Theme.radiusLg
                        source: MediaService.artUrl
                        fallbackIconSize: Math.round(48 * Config.uiScale)
                        fallbackIconColor: Theme.textMuted
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignVCenter
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        Text {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: MediaService.displayTitle
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round((Theme.fontSizeTitle + 6) * Config.uiScale)
                            font.weight: Font.Bold
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: MediaService.artist.length > 0
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: MediaService.artist
                            renderType: Text.NativeRendering
                            color: Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round((Theme.fontSizeLg + 1) * Config.uiScale)
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: MediaService.album.length > 0
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: MediaService.album
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                            elide: Text.ElideRight
                        }

                        AudioVisualizer {
                            visible: Config.enableMusicVisualizer && AudioVisualizerService.available
                            Layout.topMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        }
                    }
                }
            }

            // --- Modo Ondas (cava reactivo) ---
            ColumnLayout {
                visible: root.isWavesMode
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                Layout.minimumHeight: 0
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    spacing: Math.round(Theme.spacingLg * Config.uiScale)

                    RoundedImage {
                        readonly property int artS: Math.round(Theme.hubMusicArtWavesSize * Config.uiScale)
                        Layout.fillHeight: false
                        Layout.preferredWidth: artS
                        Layout.preferredHeight: artS
                        Layout.maximumHeight: artS
                        implicitWidth: artS
                        implicitHeight: artS
                        radius: Theme.radiusLg
                        source: MediaService.artUrl
                        fallbackIconSize: Math.round(42 * Config.uiScale)
                        fallbackIconColor: Theme.textMuted
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignVCenter
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        Text {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: MediaService.displayTitle
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round((Theme.fontSizeTitle + 6) * Config.uiScale)
                            font.weight: Font.Bold
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: MediaService.artist.length > 0
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: MediaService.artist
                            renderType: Text.NativeRendering
                            color: Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round((Theme.fontSizeLg + 1) * Config.uiScale)
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: MediaService.album.length > 0
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: MediaService.album
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                            elide: Text.ElideRight
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    Layout.minimumHeight: Math.round(Theme.hubMusicWavesHeight * Config.uiScale)
                    radius: Theme.radiusMd
                    color: Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.glassBorderSubtle
                    clip: true

                    Canvas {
                        id: waveCanvas
                        anchors.fill: parent
                        anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                        antialiasing: true
                        renderTarget: Canvas.FramebufferObject

                        readonly property bool live: (
                            root.liveActive
                            && root.isWavesMode
                            && Config.enableMusicVisualizer
                            && MediaService.isPlaying
                            && AudioVisualizerService.active
                        )

                        onVisibleChanged: {
                            if (visible)
                                requestPaint();
                        }
                        onWidthChanged: {
                            if (visible)
                                requestPaint();
                        }
                        onHeightChanged: {
                            if (visible)
                                requestPaint();
                        }
                        onLiveChanged: {
                            if (visible)
                                requestPaint();
                        }

                        Connections {
                            target: AudioVisualizerService
                            enabled: waveCanvas.live
                            function onLevelsChanged() {
                                waveCanvas.requestPaint();
                            }
                        }

                        Connections {
                            target: Theme
                            function onSurfaceAccentChanged() {
                                if (waveCanvas.visible)
                                    waveCanvas.requestPaint();
                            }
                        }

                        onPaint: {
                            const ctx = getContext("2d");
                            const w = width;
                            const h = height;
                            ctx.reset();
                            if (w <= 2 || h <= 2)
                                return;

                            const midY = h / 2.0;
                            const maxAmp = Math.max(4, h * 0.44);
                            const arr = (waveCanvas.live && AudioVisualizerService.levels)
                                ? AudioVisualizerService.levels
                                : [];
                            const n = arr.length > 1 ? arr.length : 16;

                            ctx.strokeStyle = Theme.musicWaveBaseline;
                            ctx.lineWidth = 1;
                            ctx.beginPath();
                            ctx.moveTo(0, midY);
                            ctx.lineTo(w, midY);
                            ctx.stroke();

                            if (!waveCanvas.live || arr.length === 0)
                                return;

                            const gap = Math.round(Theme.musicWavesBarGap * Config.uiScale);
                            const barW = Math.max(2, (w - gap * (n - 1)) / n);
                            ctx.fillStyle = Theme.musicWaveLineSecondary;
                            for (let i = 0; i < n; i++) {
                                const lv = Math.max(0.0, Math.min(1.0, Number(arr[i]) || 0));
                                const bh = Math.max(3, lv * maxAmp * 1.9);
                                const bx = i * (barW + gap);
                                const by = midY - bh / 2.0;
                                ctx.beginPath();
                                ctx.roundedRect(bx, by, barW, bh, barW / 2.0, barW / 2.0);
                                ctx.fill();
                            }

                            const ptsTop = [];
                            const ptsBot = [];
                            for (let i = 0; i < n; i++) {
                                const lv = Math.max(0.0, Math.min(1.0, Number(arr[i]) || 0));
                                const x = (n > 1) ? (i * w) / (n - 1) : w / 2.0;
                                const amp = Math.max(1.5, lv * maxAmp);
                                ptsTop.push({ x: x, y: midY - amp });
                                ptsBot.push({ x: x, y: midY + amp });
                            }

                            const grad = ctx.createLinearGradient(0, 0, 0, h);
                            grad.addColorStop(0.0, Theme.musicWaveFillTop);
                            grad.addColorStop(0.5, Theme.musicWaveFillBottom);
                            grad.addColorStop(1.0, Theme.musicWaveFillTop);

                            ctx.beginPath();
                            ctx.moveTo(ptsTop[0].x, ptsTop[0].y);
                            for (let i = 0; i < n - 1; i++) {
                                const mx = (ptsTop[i].x + ptsTop[i + 1].x) / 2.0;
                                const my = (ptsTop[i].y + ptsTop[i + 1].y) / 2.0;
                                ctx.quadraticCurveTo(ptsTop[i].x, ptsTop[i].y, mx, my);
                            }
                            ctx.lineTo(ptsTop[n - 1].x, ptsTop[n - 1].y);
                            ctx.lineTo(ptsBot[n - 1].x, ptsBot[n - 1].y);
                            for (let i = n - 1; i > 0; i--) {
                                const mx = (ptsBot[i].x + ptsBot[i - 1].x) / 2.0;
                                const my = (ptsBot[i].y + ptsBot[i - 1].y) / 2.0;
                                ctx.quadraticCurveTo(ptsBot[i].x, ptsBot[i].y, mx, my);
                            }
                            ctx.lineTo(ptsBot[0].x, ptsBot[0].y);
                            ctx.closePath();
                            ctx.fillStyle = grad;
                            ctx.fill();

                            ctx.strokeStyle = Theme.surfaceAccent;
                            ctx.lineWidth = Math.max(1.5, Math.round(2 * Config.uiScale));
                            ctx.lineCap = "round";
                            ctx.lineJoin = "round";

                            ctx.beginPath();
                            ctx.moveTo(ptsTop[0].x, ptsTop[0].y);
                            for (let i = 0; i < n - 1; i++) {
                                const mx = (ptsTop[i].x + ptsTop[i + 1].x) / 2.0;
                                const my = (ptsTop[i].y + ptsTop[i + 1].y) / 2.0;
                                ctx.quadraticCurveTo(ptsTop[i].x, ptsTop[i].y, mx, my);
                            }
                            ctx.lineTo(ptsTop[n - 1].x, ptsTop[n - 1].y);
                            ctx.stroke();

                            ctx.beginPath();
                            ctx.moveTo(ptsBot[0].x, ptsBot[0].y);
                            for (let i = 0; i < n - 1; i++) {
                                const mx = (ptsBot[i].x + ptsBot[i - 1].x) / 2.0;
                                const my = (ptsBot[i].y + ptsBot[i - 1].y) / 2.0;
                                ctx.quadraticCurveTo(ptsBot[i].x, ptsBot[i].y, mx, my);
                            }
                            ctx.lineTo(ptsBot[n - 1].x, ptsBot[n - 1].y);
                            ctx.stroke();
                        }
                    }

                    Text {
                        visible: !Config.enableMusicVisualizer || !AudioVisualizerService.available
                        anchors.centerIn: parent
                        text: !AudioVisualizerService.available
                            ? "cava no detectado"
                            : "Visualizador desactivado"
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }
                }
            }

            // Barra de progreso interactiva
            ColumnLayout {
                visible: MediaService.duration > 0 || MediaService.positionSupported
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.maximumHeight: Math.round(42 * Config.uiScale)
                spacing: Math.round(2 * Config.uiScale)

                Item {
                    readonly property int hitH: Math.round(Theme.musicProgressHitHeight * Config.uiScale)
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: hitH
                    Layout.maximumHeight: hitH
                    implicitHeight: hitH

                    Rectangle {
                        id: progressTrack
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: Math.round(Theme.musicProgressHeight * Config.uiScale)
                        radius: Math.round(height / 2)
                        color: Theme.glassTrackBackground

                        Rectangle {
                            id: progressFill
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.round(parent.width * Math.max(0, Math.min(1, root.displayedProgress)))
                            radius: Math.round(height / 2)
                            color: Theme.surfaceAccent
                        }
                    }

                    Rectangle {
                        visible: MediaService.canSeek && MediaService.duration > 0 && (seekMouse.containsMouse || root.seeking)
                        width: Math.round(14 * Config.uiScale)
                        height: Math.round(14 * Config.uiScale)
                        radius: Math.round(height / 2)
                        color: Theme.surfaceAccent
                        border.width: Theme.borderWidth
                        border.color: Theme.borderStrong
                        x: Math.round(Math.max(0, Math.min(progressTrack.width - width, progressFill.width - width / 2)))
                        anchors.verticalCenter: progressTrack.verticalCenter
                    }

                    MouseArea {
                        id: seekMouse
                        anchors.fill: parent
                        enabled: MediaService.canSeek && MediaService.duration > 0
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

                        onPressed: function(mouse) {
                            root.seeking = true;
                            root.seekFraction = Math.max(0, Math.min(1, mouse.x / Math.max(1, width)));
                        }
                        onPositionChanged: function(mouse) {
                            if (root.seeking)
                                root.seekFraction = Math.max(0, Math.min(1, mouse.x / Math.max(1, width)));
                        }
                        onReleased: function(mouse) {
                            root.commitSeek(mouse.x, width);
                            root.seeking = false;
                        }
                        onCanceled: root.seeking = false
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: Math.round(18 * Config.uiScale)
                    Layout.maximumHeight: Math.round(18 * Config.uiScale)

                    Text {
                        text: MediaService.formatTime(root.displayedPosition)
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: MediaService.duration > 0 ? MediaService.durationText : "--:--"
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }
                }
            }

            // Controles centrados
            RowLayout {
                readonly property int playS: Math.round(Theme.hubMusicPlaySize * Config.uiScale)
                readonly property int ctrlS: Math.round(Theme.hubMusicControlSize * Config.uiScale)
                Layout.alignment: Qt.AlignHCenter
                Layout.fillHeight: false
                Layout.preferredHeight: playS
                Layout.maximumHeight: playS
                spacing: Math.round(Theme.spacingLg * Config.uiScale * 1.4)

                Rectangle {
                    Layout.fillHeight: false
                    Layout.preferredWidth: parent.ctrlS
                    Layout.preferredHeight: parent.ctrlS
                    Layout.maximumHeight: parent.ctrlS
                    implicitWidth: parent.ctrlS
                    implicitHeight: parent.ctrlS
                    radius: Math.round(height / 2)
                    opacity: MediaService.canGoPrevious ? 1.0 : Theme.mutedOpacity
                    color: (MediaService.canGoPrevious && prevMouse.containsMouse)
                        ? Theme.glassCardHoverBackground
                        : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: (MediaService.canGoPrevious && prevMouse.containsMouse)
                        ? Theme.glassBorderStrong
                        : Theme.glassBorderSubtle

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    MediaGlyph {
                        anchors.centerIn: parent
                        name: "prev"
                        size: Math.round(16 * Config.uiScale)
                        strokeColor: Theme.textPrimary
                    }

                    MouseArea {
                        id: prevMouse
                        anchors.fill: parent
                        enabled: MediaService.canGoPrevious
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: MediaService.previous()
                    }
                }

                Rectangle {
                    Layout.fillHeight: false
                    Layout.preferredWidth: parent.playS
                    Layout.preferredHeight: parent.playS
                    Layout.maximumHeight: parent.playS
                    implicitWidth: parent.playS
                    implicitHeight: parent.playS
                    radius: Math.round(height / 2)
                    opacity: MediaService.canTogglePlaying ? 1.0 : Theme.mutedOpacity
                    color: Theme.surfaceAccent
                    scale: playMouse.pressed ? 0.94 : (playMouse.containsMouse ? 1.06 : 1.0)

                    Behavior on scale {
                        NumberAnimation {
                            duration: Theme.animFast
                            easing.type: Easing.OutCubic
                        }
                    }

                    MediaGlyph {
                        anchors.centerIn: parent
                        name: MediaService.isPlaying ? "pause" : "play"
                        size: Math.round(18 * Config.uiScale)
                        strokeColor: Theme.textInverse
                    }

                    MouseArea {
                        id: playMouse
                        anchors.fill: parent
                        enabled: MediaService.canTogglePlaying
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: MediaService.playPause()
                    }
                }

                Rectangle {
                    Layout.fillHeight: false
                    Layout.preferredWidth: parent.ctrlS
                    Layout.preferredHeight: parent.ctrlS
                    Layout.maximumHeight: parent.ctrlS
                    implicitWidth: parent.ctrlS
                    implicitHeight: parent.ctrlS
                    radius: Math.round(height / 2)
                    opacity: MediaService.canGoNext ? 1.0 : Theme.mutedOpacity
                    color: (MediaService.canGoNext && nextMouse.containsMouse)
                        ? Theme.glassCardHoverBackground
                        : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: (MediaService.canGoNext && nextMouse.containsMouse)
                        ? Theme.glassBorderStrong
                        : Theme.glassBorderSubtle

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    MediaGlyph {
                        anchors.centerIn: parent
                        name: "next"
                        size: Math.round(16 * Config.uiScale)
                        strokeColor: Theme.textPrimary
                    }

                    MouseArea {
                        id: nextMouse
                        anchors.fill: parent
                        enabled: MediaService.canGoNext
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: MediaService.next()
                    }
                }
            }
        }
    }
}
