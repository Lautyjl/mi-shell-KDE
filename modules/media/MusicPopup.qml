import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"

PanelWindow {
    id: root

    // Ventana anfitriona: puede ser Bar (modo "bar") o Dock (modo "dock")
    property var hostWindow: null
    // Compatibilidad con llamadas existentes desde Dock.qml
    property var dockWindow: null
    property Item anchorItem: null
    // "auto" | "bar" | "dock"
    property string anchorMode: "auto"
    property bool open: false

    property real cardX: 0
    property real cardY: 0
    property bool seeking: false
    property real seekFraction: 0
    readonly property bool isActiveVisible: root.open && MediaService.hasActiveMedia
    property real openProgress: root.isActiveVisible ? 1.0 : 0.0

    Behavior on openProgress {
        NumberAnimation {
            duration: root.isActiveVisible ? Theme.animNormal : Theme.animFast
            easing.type: Easing.OutCubic
        }
    }

    readonly property var effectiveWindow: root.hostWindow || root.dockWindow
    readonly property bool isDockMode: root.anchorMode === "dock" || (root.anchorMode === "auto" && root.dockWindow !== null && root.hostWindow === null)
    readonly property bool isBarBottom: Config.barPosition === "bottom"
    readonly property bool isWavesMode: Config.musicPopupMode === "waves"
    readonly property int cardWidth: Math.round((root.isWavesMode ? Theme.musicWavesPopupWidth : Theme.musicPopupWidth) * Config.uiScale)
    readonly property int edgePad: Math.round(Theme.barMarginHorizontal * Config.uiScale)
    readonly property int cardGap: Math.round(Theme.popupGap * Config.uiScale)
    readonly property real displayedProgress: root.seeking ? root.seekFraction : MediaService.progress
    readonly property real displayedPosition: root.seeking
        ? (MediaService.duration * root.seekFraction)
        : MediaService.position

    signal closeRequested()

    readonly property var effectiveScreen: root.effectiveWindow ? root.effectiveWindow.screen : null

    screen: root.effectiveScreen
    visible: root.effectiveScreen !== null && (root.isActiveVisible || root.openProgress > 0.001)
    color: Theme.transparent
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    // En modo barra, respetar exactamente el borde visible de la barra (docked o floating)
    margins {
        top: (!root.isDockMode && !root.isBarBottom && root.effectiveWindow)
            ? (root.effectiveWindow.popupEdgeOffset !== undefined ? root.effectiveWindow.popupEdgeOffset : root.effectiveWindow.implicitHeight)
            : 0
        bottom: (!root.isDockMode && root.isBarBottom && root.effectiveWindow)
            ? (root.effectiveWindow.popupEdgeOffset !== undefined ? root.effectiveWindow.popupEdgeOffset : root.effectiveWindow.implicitHeight)
            : 0
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mi-shell-music"
    WlrLayershell.keyboardFocus: root.isActiveVisible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onEffectiveScreenChanged: {
        if (!root.effectiveScreen && root.open)
            root.closeRequested();
    }

    onIsActiveVisibleChanged: {
        root.seeking = false;
        if (root.isActiveVisible) {
            MediaService.syncPosition();
            Qt.callLater(function() {
                root.updateCardPosition();
                card.forceActiveFocus();
            });
        }
    }

    onIsWavesModeChanged: {
        if (root.visible) {
            Qt.callLater(root.updateCardPosition);
        }
    }

    onWidthChanged: {
        if (root.visible)
            root.updateCardPosition();
    }

    onHeightChanged: {
        if (root.visible)
            root.updateCardPosition();
    }

    Connections {
        target: card
        function onHeightChanged() {
            if (root.visible)
                root.updateCardPosition();
        }
    }

    Connections {
        target: MediaService
        function onHasActiveMediaChanged() {
            if (!MediaService.hasActiveMedia && root.open)
                root.closeRequested();
        }
    }

    function updateCardPosition() {
        const win = root.effectiveWindow;
        if (!win || !win.contentItem || !root.anchorItem || root.width <= 0 || root.height <= 0)
            return;

        const pos = root.anchorItem.mapToItem(win.contentItem, 0, 0);
        const anchorW = root.anchorItem.width;
        const anchorH = root.anchorItem.height;
        const cardH = Math.max(Math.round(120 * Config.uiScale), card.height);

        let rawX = 0;
        let rawY = 0;

        if (root.isDockMode) {
            const dockWinX = win.isLeft
                ? win.sideMargin
                : (win.isRight ? (root.width - win.width - win.sideMargin) : Math.round((root.width - win.width) / 2));
            const dockWinY = win.isBottom
                ? (root.height - win.height - win.bottomOffset)
                : Math.round((root.height - win.height) / 2);

            const anchorX = dockWinX + pos.x;
            const anchorY = dockWinY + pos.y;

            if (win.isLeft) {
                rawX = anchorX + anchorW + root.cardGap;
                rawY = anchorY + anchorH - cardH;
            } else if (win.isRight) {
                rawX = anchorX - root.cardWidth - root.cardGap;
                rawY = anchorY + anchorH - cardH;
            } else {
                rawX = anchorX + (anchorW - root.cardWidth) / 2;
                rawY = anchorY - cardH - root.cardGap;
            }

            const maxX = Math.max(root.edgePad, root.width - root.cardWidth - root.edgePad);
            const maxY = Math.max(root.edgePad, root.height - cardH - root.edgePad);
            root.cardX = Math.max(root.edgePad, Math.min(maxX, Math.round(rawX)));
            root.cardY = Math.max(root.edgePad, Math.min(maxY, Math.round(rawY)));
        } else {
            rawX = pos.x + (anchorW - root.cardWidth) / 2;
            const maxX = Math.max(root.edgePad, root.width - root.cardWidth - root.edgePad);
            root.cardX = Math.max(root.edgePad, Math.min(maxX, Math.round(rawX)));
            root.cardY = root.isBarBottom
                ? Math.max(root.edgePad, Math.round(root.height - cardH - root.cardGap))
                : Math.round(root.cardGap);
        }
    }

    function commitSeek(mouseX, trackWidth) {
        if (!MediaService.canSeek || MediaService.duration <= 0 || trackWidth <= 0)
            return;
        const frac = Math.max(0, Math.min(1, mouseX / trackWidth));
        root.seekFraction = frac;
        MediaService.seekTo(frac * MediaService.duration);
    }

    // Capa invisible para cerrar al hacer clic afuera del popup
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.closeRequested()
    }

    Rectangle {
        id: card
        x: Math.round(root.cardX)
        y: Math.round(root.cardY)
        width: root.cardWidth
        height: Math.round(layout.implicitHeight + Math.round(Theme.popupPadding * Config.uiScale) * 2)
        radius: Theme.radiusLg
        color: Theme.glassSurface
        border.width: Theme.borderWidth
        border.color: Theme.glassBorderStrong
        focus: true
        clip: true
        opacity: root.openProgress
        scale: Theme.animationsEnabled ? (0.97 + 0.03 * root.openProgress) : 1.0
        transform: Translate {
            y: Theme.animationsEnabled
                ? Math.round((1.0 - root.openProgress) * ((root.isDockMode || root.isBarBottom) ? 1 : -1) * Theme.animSlideOffset * Config.uiScale)
                : 0
        }

        Keys.onEscapePressed: root.closeRequested()
        Keys.onSpacePressed: function(event) {
            MediaService.playPause();
            event.accepted = true;
        }

        // Evita que los clics dentro de la tarjeta disparen el click-away
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        // Brillo interior superior sutil para acabado cristalino
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: Theme.borderWidth
            anchors.left: parent.left
            anchors.leftMargin: parent.radius
            anchors.right: parent.right
            anchors.rightMargin: parent.radius
            height: Theme.borderWidth
            color: Theme.glassInnerHighlight
        }

        ColumnLayout {
            id: layout
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(Theme.popupPadding * Config.uiScale)
            spacing: Math.round(Theme.spacingMd * Config.uiScale)

            // Cabecera: nombre del reproductor + estado + cerrar
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                Rectangle {
                    implicitHeight: Math.round(22 * Config.uiScale)
                    implicitWidth: Math.round(playerHeaderRow.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                    radius: Theme.radiusPill
                    color: Theme.badgeBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.glassBorderSubtle

                    RowLayout {
                        id: playerHeaderRow
                        anchors.centerIn: parent
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        MediaGlyph {
                            name: "music"
                            size: Math.round(11 * Config.uiScale)
                            strokeColor: MediaService.isPlaying ? Theme.textPrimary : Theme.textMuted
                        }

                        Text {
                            text: MediaService.playerIdentity
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                            Layout.maximumWidth: Math.round(130 * Config.uiScale)
                        }
                    }
                }

                Text {
                    text: MediaService.isPlaying ? "Reproduciendo" : (MediaService.isPaused ? "Pausado" : "Detenido")
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Item { Layout.fillWidth: true }

                // Botón discreto para alternar entre modo Clásico y Ondas sin abrir Configuración
                Rectangle {
                    implicitHeight: Math.round(24 * Config.uiScale)
                    implicitWidth: Math.round(modeToggleRow.implicitWidth + Math.round(12 * Config.uiScale))
                    radius: Theme.radiusPill
                    color: modeToggleMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: modeToggleMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                    RowLayout {
                        id: modeToggleRow
                        anchors.centerIn: parent
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        MediaGlyph {
                            name: root.isWavesMode ? "classic" : "waves"
                            size: Math.round(11 * Config.uiScale)
                            strokeColor: Theme.textSecondary
                        }

                        Text {
                            text: root.isWavesMode ? "Clásico" : "Ondas"
                            renderType: Text.NativeRendering
                            color: Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: modeToggleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Config.toggleMusicPopupMode()
                    }
                }

                Rectangle {
                    visible: MediaService.canRaise
                    implicitWidth: Math.round(24 * Config.uiScale)
                    implicitHeight: Math.round(24 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: raiseMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                    MediaGlyph {
                        anchors.centerIn: parent
                        name: "external"
                        size: Math.round(12 * Config.uiScale)
                        strokeColor: raiseMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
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

                Rectangle {
                    implicitWidth: Math.round(24 * Config.uiScale)
                    implicitHeight: Math.round(24 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: closeMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                    MediaGlyph {
                        anchors.centerIn: parent
                        name: "close"
                        size: Math.round(12 * Config.uiScale)
                        strokeColor: closeMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.closeRequested()
                    }
                }
            }

            // Selector de reproductor (solo si hay más de uno activo)
            Flow {
                visible: MediaService.playerCount > 1
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                Repeater {
                    model: MediaService.players

                    Rectangle {
                        id: playerChip
                        required property var modelData
                        readonly property bool isSelected: modelData.key === MediaService.activePlayerKey

                        implicitWidth: Math.round(
                            Math.min(chipLabel.implicitWidth, Math.round(120 * Config.uiScale))
                            + Math.round(Theme.spacingMd * 2 * Config.uiScale)
                        )
                        implicitHeight: Math.round(24 * Config.uiScale)
                        radius: Theme.radiusPill
                        color: playerChip.isSelected
                            ? Theme.surfaceAccent
                            : (chipMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                        border.width: Theme.borderWidth
                        border.color: playerChip.isSelected ? Theme.surfaceAccent : Theme.glassBorderSubtle

                        Text {
                            id: chipLabel
                            anchors.centerIn: parent
                            text: playerChip.modelData.identity
                            renderType: Text.NativeRendering
                            color: playerChip.isSelected ? Theme.textInverse : Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: playerChip.isSelected ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                            width: Math.min(implicitWidth, Math.round(120 * Config.uiScale))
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

            // --- Modo Clásico: Carátula + metadatos + ecualizador compacto ---
            RowLayout {
                visible: !root.isWavesMode
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                RoundedImage {
                    id: artFrame
                    implicitWidth: Math.round(Theme.musicPopupArtSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.musicPopupArtSize * Config.uiScale)
                    radius: Theme.radiusMd
                    source: MediaService.artUrl
                    fallbackIconSize: Math.round(28 * Config.uiScale)
                    fallbackIconColor: Theme.textMuted
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                    Text {
                        Layout.fillWidth: true
                        text: MediaService.displayTitle
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeLg * Config.uiScale)
                        font.weight: Font.DemiBold
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: MediaService.artist.length > 0
                        text: MediaService.artist
                        renderType: Text.NativeRendering
                        color: Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: MediaService.album.length > 0
                        text: MediaService.album
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        elide: Text.ElideRight
                    }
                }
            }

            // Ecualizador sutil (solo en modo Clásico cuando está habilitado y cava disponible)
            AudioVisualizer {
                visible: !root.isWavesMode && Config.enableMusicVisualizer && AudioVisualizerService.available
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: Math.round(2 * Config.uiScale)
            }

            // --- Modo Ondas: Carátula protagonista + metadatos centrados + visualizador grande reactivo ---
            ColumnLayout {
                visible: root.isWavesMode
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                RoundedImage {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: Math.round(Theme.musicWavesArtSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.musicWavesArtSize * Config.uiScale)
                    radius: Theme.radiusLg
                    source: MediaService.artUrl
                    fallbackIconSize: Math.round(36 * Config.uiScale)
                    fallbackIconColor: Theme.textMuted
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(2 * Config.uiScale)

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: MediaService.displayTitle
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round((Theme.fontSizeLg + 1) * Config.uiScale)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: MediaService.artist.length > 0
                        horizontalAlignment: Text.AlignHCenter
                        text: MediaService.artist
                        renderType: Text.NativeRendering
                        color: Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: MediaService.album.length > 0
                        horizontalAlignment: Text.AlignHCenter
                        text: MediaService.album
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        elide: Text.ElideRight
                    }
                }

                // Contenedor Glass del visualizador grande (0 CPU cuando el popup está cerrado o en pausa)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(Theme.musicWavesHeight * Config.uiScale)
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

                        readonly property bool liveActive: (
                            root.isActiveVisible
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
                        onLiveActiveChanged: {
                            if (visible)
                                requestPaint();
                        }

                        Connections {
                            target: AudioVisualizerService
                            enabled: waveCanvas.liveActive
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
                            const arr = (waveCanvas.liveActive && AudioVisualizerService.levels)
                                ? AudioVisualizerService.levels
                                : [];
                            const n = arr.length > 1 ? arr.length : 16;

                            // Línea base sutil en reposo
                            ctx.strokeStyle = Theme.musicWaveBaseline;
                            ctx.lineWidth = 1;
                            ctx.beginPath();
                            ctx.moveTo(0, midY);
                            ctx.lineTo(w, midY);
                            ctx.stroke();

                            if (!waveCanvas.liveActive || arr.length === 0)
                                return;

                            // 1) Barras verticales suaves reactivas de fondo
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

                            // 2) Onda simétrica fluida (curvas cuadráticas) con relleno acento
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

                            // Contornos nítidos superior e inferior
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
                                const mx = (ptsBot[i].x + ptsBot[i + 1].x) / 2.0;
                                const my = (ptsBot[i].y + ptsBot[i + 1].y) / 2.0;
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

            // Barra de progreso interactiva (cuando el reproductor reporta posición/duración)
            ColumnLayout {
                visible: MediaService.duration > 0 || MediaService.positionSupported
                Layout.fillWidth: true
                spacing: Math.round(2 * Config.uiScale)

                Item {
                    id: progressHitArea
                    Layout.fillWidth: true
                    implicitHeight: Math.round(Theme.musicProgressHitHeight * Config.uiScale)

                    Rectangle {
                        id: progressTrack
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: Math.round(Theme.musicProgressHeight * Config.uiScale)
                        radius: Theme.radiusPill
                        color: Theme.glassTrackBackground

                        Rectangle {
                            id: progressFill
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.round(parent.width * Math.max(0, Math.min(1, root.displayedProgress)))
                            radius: Theme.radiusPill
                            color: Theme.surfaceAccent
                        }
                    }

                    Rectangle {
                        visible: MediaService.canSeek && MediaService.duration > 0 && (seekMouse.containsMouse || root.seeking)
                        width: Math.round(12 * Config.uiScale)
                        height: Math.round(12 * Config.uiScale)
                        radius: Theme.radiusPill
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

                    Text {
                        text: MediaService.formatTime(root.displayedPosition)
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: MediaService.duration > 0 ? MediaService.durationText : "--:--"
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }
                }
            }

            // Controles de reproducción
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Math.round(Theme.spacingLg * Config.uiScale)

                // Anterior
                Rectangle {
                    implicitWidth: Math.round(Theme.musicPopupControlSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.musicPopupControlSize * Config.uiScale)
                    radius: Theme.radiusPill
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
                        size: Math.round(14 * Config.uiScale)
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

                // Reproducir / Pausar
                Rectangle {
                    implicitWidth: Math.round(Theme.musicPopupPlaySize * Config.uiScale)
                    implicitHeight: Math.round(Theme.musicPopupPlaySize * Config.uiScale)
                    radius: Theme.radiusPill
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
                        size: Math.round(16 * Config.uiScale)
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

                // Siguiente
                Rectangle {
                    implicitWidth: Math.round(Theme.musicPopupControlSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.musicPopupControlSize * Config.uiScale)
                    radius: Theme.radiusPill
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
                        size: Math.round(14 * Config.uiScale)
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
