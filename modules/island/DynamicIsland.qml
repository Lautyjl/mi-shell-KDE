import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"
import "../controlcenter"
import "../media"

Item {
    id: root

    property var targetScreen: null
    property var barWindow: null
    property bool manuallyExpanded: false

    readonly property bool showingOsd: OsdService.active && !root.manuallyExpanded
    readonly property bool isExpanded: root.manuallyExpanded
    // "compact" | "osd" | "expanded"
    readonly property string mode: {
        if (root.manuallyExpanded)
            return "expanded";
        if (OsdService.active)
            return "osd";
        return "compact";
    }

    // Solo es click-through cuando muestra únicamente un aviso OSD pasivo (sin abrir ni música activa)
    readonly property bool passiveOsdOnly: root.mode === "osd" && !MediaService.hasActiveMedia

    readonly property int topMargin: {
        const base = Math.round(Theme.islandTopMargin * Config.uiScale);
        if (Config.barPosition !== "bottom" && root.barWindow)
            return root.barWindow.popupEdgeOffset + base;
        return base;
    }

    readonly property int expandedPad: Math.round(Theme.spacingMd * Config.uiScale)
    readonly property int osdPadH: Math.round(Theme.spacingLg * Config.uiScale)
    readonly property int expandedCardWidth: Math.round(Theme.islandExpandedWidth * Config.uiScale)
    readonly property int osdCardWidth: Math.round(Theme.islandOsdWidth * Config.uiScale)

    readonly property int targetWidth: {
        if (root.mode === "expanded")
            return root.expandedCardWidth;
        if (root.mode === "osd")
            return root.osdCardWidth;
        if (MediaService.isPlaying) {
            return Math.max(
                Math.round(Theme.islandCompactMinWidth * Config.uiScale),
                Math.min(
                    Math.round(Theme.islandCompactMaxWidth * Config.uiScale),
                    Math.round(compactMediaRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                )
            );
        }
        return Math.max(
            Math.round(Theme.islandCompactMinWidth * Config.uiScale),
            Math.round(compactClockRow.implicitWidth + Math.round(Theme.spacingLg * 2 * Config.uiScale))
        );
    }

    readonly property int targetHeight: {
        if (root.mode === "expanded")
            return Math.round(expandedCol.implicitHeight + root.expandedPad * 2);
        if (root.mode === "osd")
            return Math.round(Theme.islandOsdHeight * Config.uiScale);
        return Math.round(Theme.islandCompactHeight * Config.uiScale);
    }

    readonly property int targetRadius: root.mode === "expanded"
        ? Theme.islandRadiusExpanded
        : (root.mode === "osd" ? Theme.radiusLg : Theme.radiusPill)

    function toggle() {
        if (root.manuallyExpanded)
            root.collapse();
        else
            root.expand();
    }

    readonly property var effectiveScreen: root.targetScreen ? root.targetScreen : (root.barWindow ? root.barWindow.screen : null)

    function expand() {
        if (!root.effectiveScreen)
            return;
        root.manuallyExpanded = true;
        autoCollapseTimer.restart();
        Qt.callLater(function() {
            backdropCatcher.forceActiveFocus();
        });
    }

    function collapse() {
        root.manuallyExpanded = false;
        autoCollapseTimer.stop();
    }

    // Colapsa automáticamente tras inactividad si no se pasa el cursor por encima
    Timer {
        id: autoCollapseTimer
        interval: 8000
        repeat: false
        onTriggered: {
            if (!islandHover.hovered)
                root.manuallyExpanded = false;
        }
    }

    onEffectiveScreenChanged: {
        if (!root.effectiveScreen && root.manuallyExpanded)
            root.collapse();
    }

    // Máscaras estáticas (evitan recalcular la región de entrada en cada frame de la animación)
    Region {
        id: emptyMask
    }

    Region {
        id: fullMask
        item: backdropCatcher
    }

    Region {
        id: pillMask
        item: islandHitBox
    }

    // Única superficie layer-shell de tamaño fijo (nunca redimensiona en Wayland durante animaciones)
    PanelWindow {
        id: islandWindow
        screen: root.effectiveScreen
        visible: Config.enableDynamicIsland && root.effectiveScreen !== null
        color: Theme.transparent
        exclusionMode: ExclusionMode.Ignore

        anchors {
            left: true
            right: true
            top: true
            bottom: true
        }

        mask: root.passiveOsdOnly
            ? emptyMask
            : (root.manuallyExpanded ? fullMask : pillMask)

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "mi-shell-island"
        WlrLayershell.keyboardFocus: root.manuallyExpanded ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // 1) Capa click-away detrás de la tarjeta (nunca encima) + cierre con Esc
        Item {
            id: backdropCatcher
            anchors.fill: parent
            focus: root.manuallyExpanded

            Keys.onEscapePressed: root.collapse()

            MouseArea {
                id: backdropMouse
                anchors.fill: parent
                enabled: root.manuallyExpanded
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: root.collapse()
            }
        }

        // 2) Caja objetivo sin animar para la máscara de entrada en modo compacto / OSD con música
        Item {
            id: islandHitBox
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.topMargin
            width: root.targetWidth
            height: root.targetHeight
        }

        // 3) Tarjeta animada puramente en scene graph (60 FPS reales en KWin Wayland)
        Rectangle {
            id: islandCard
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.topMargin
            width: root.targetWidth
            height: root.targetHeight
            radius: root.targetRadius
            color: Theme.glassSurface
            border.width: Theme.borderWidth
            border.color: (islandHover.hovered || root.mode !== "compact") ? Theme.glassBorderStrong : Theme.glassBorderSubtle
            clip: true

            Behavior on width {
                NumberAnimation {
                    duration: Theme.animNormal
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on height {
                NumberAnimation {
                    duration: Theme.animNormal
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on radius {
                NumberAnimation {
                    duration: Theme.animNormal
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on border.color {
                ColorAnimation { duration: Theme.animFast }
            }

            HoverHandler {
                id: islandHover
                onHoveredChanged: {
                    if (root.manuallyExpanded) {
                        if (islandHover.hovered)
                            autoCollapseTimer.stop();
                        else
                            autoCollapseTimer.restart();
                    }
                }
            }

            // Escudo de clics debajo de los controles:
            // - en modo compacto (o OSD con música): expande la isla
            // - en modo expandido: absorbe clics en zonas vacías de la tarjeta para no cerrarla
            MouseArea {
                id: cardShieldMouse
                anchors.fill: parent
                enabled: !root.passiveOsdOnly
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: root.mode === "expanded" ? Qt.ArrowCursor : Qt.PointingHandCursor
                onClicked: {
                    if (root.mode === "compact" || (root.mode === "osd" && MediaService.hasActiveMedia))
                        root.expand();
                }
            }

            // --- MODO 1: COMPACTO (reposo) ---
            Item {
                id: compactView
                anchors.fill: parent
                enabled: root.mode === "compact"
                opacity: root.mode === "compact" ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: Theme.animFast }
                }

                // Reloj corto cuando no hay música reproduciéndose
                RowLayout {
                    id: compactClockRow
                    anchors.centerIn: parent
                    visible: !MediaService.isPlaying
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Text {
                        text: TimeService.timeText
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        font.weight: Font.DemiBold
                    }

                    Rectangle {
                        visible: Config.enableNotifications && NotificationService.unreadCount > 0
                        implicitWidth: Math.round(Theme.notifBadgeSize * Config.uiScale)
                        implicitHeight: Math.round(Theme.notifBadgeSize * Config.uiScale)
                        radius: Theme.radiusPill
                        color: Theme.surfaceAccent
                    }
                }

                // Mini estado de música + ecualizador cuando MediaService.isPlaying
                RowLayout {
                    id: compactMediaRow
                    anchors.centerIn: parent
                    visible: MediaService.isPlaying
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    RoundedImage {
                        implicitWidth: Math.round(Theme.islandMiniArtSize * Config.uiScale)
                        implicitHeight: Math.round(Theme.islandMiniArtSize * Config.uiScale)
                        radius: Theme.radiusPill
                        source: MediaService.artUrl
                        fallbackIconSize: Math.round(10 * Config.uiScale)
                        fallbackIconColor: Theme.textSecondary
                    }

                    Text {
                        Layout.maximumWidth: Math.round(112 * Config.uiScale)
                        text: MediaService.displayTitle
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    AudioVisualizer {
                        compact: true
                        visible: Config.enableMusicVisualizer && AudioVisualizerService.available
                    }
                }
            }

            // --- MODO 2: OSD INTEGRADO (ancho fijo para evitar reflow en cada frame) ---
            RowLayout {
                id: osdView
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(root.osdCardWidth - root.osdPadH * 2)
                spacing: Math.round(Theme.spacingMd * Config.uiScale)
                enabled: false
                opacity: root.mode === "osd" ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: Theme.animFast }
                }

                ControlGlyph {
                    name: OsdService.iconName
                    size: Math.round(Theme.osdIconSize * Config.uiScale)
                    strokeColor: OsdService.muted ? Theme.textMuted : Theme.surfaceAccent
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            Layout.fillWidth: true
                            text: OsdService.label
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }

                        Text {
                            text: OsdService.valueText
                            renderType: Text.NativeRendering
                            color: OsdService.muted ? Theme.textMuted : Theme.textSecondary
                            font.family: Theme.monoFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.DemiBold
                        }
                    }

                    Rectangle {
                        id: osdTrack
                        Layout.fillWidth: true
                        implicitHeight: Math.round((Theme.osdBarHeight - 1) * Config.uiScale)
                        radius: Theme.radiusPill
                        color: Theme.glassTrackBackground
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.round(osdTrack.width * Math.max(0.0, Math.min(1.0, OsdService.value)))
                            radius: Theme.radiusPill
                            color: OsdService.muted ? Theme.textMuted : Theme.surfaceAccent

                            Behavior on width {
                                NumberAnimation {
                                    duration: Theme.animFast
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }
                }
            }

            // --- MODO 3: EXPANDIDO (ancho fijo para cero reflow y clics 100% activos) ---
            ColumnLayout {
                id: expandedCol
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: root.expandedPad
                width: Math.round(root.expandedCardWidth - root.expandedPad * 2)
                spacing: Math.round(Theme.spacingSm * Config.uiScale)
                enabled: root.mode === "expanded"
                opacity: root.mode === "expanded" ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: Theme.animFast }
                }

                // Subvista cuando hay multimedia activa
                ColumnLayout {
                    visible: MediaService.hasActiveMedia
                    Layout.fillWidth: true
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(Theme.spacingMd * Config.uiScale)

                        RoundedImage {
                            implicitWidth: Math.round(Theme.islandMediaArtSize * Config.uiScale)
                            implicitHeight: Math.round(Theme.islandMediaArtSize * Config.uiScale)
                            radius: Theme.radiusSm
                            source: MediaService.artUrl
                            fallbackIconSize: Math.round(16 * Config.uiScale)
                            fallbackIconColor: Theme.textSecondary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                Layout.fillWidth: true
                                text: MediaService.displayTitle
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: MediaService.artist.length > 0 ? MediaService.artist : MediaService.playerIdentity
                                renderType: Text.NativeRendering
                                color: Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            implicitWidth: Math.round(24 * Config.uiScale)
                            implicitHeight: Math.round(24 * Config.uiScale)
                            radius: Theme.radiusPill
                            color: collapseMediaMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                            ControlGlyph {
                                anchors.centerIn: parent
                                name: "close"
                                size: Math.round(10 * Config.uiScale)
                                strokeColor: collapseMediaMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                            }

                            MouseArea {
                                id: collapseMediaMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.collapse()
                            }
                        }
                    }

                    AudioVisualizer {
                        visible: Config.enableMusicVisualizer && AudioVisualizerService.available
                        Layout.alignment: Qt.AlignHCenter
                    }

                    // Progreso sutil
                    Rectangle {
                        visible: MediaService.duration > 0
                        Layout.fillWidth: true
                        implicitHeight: Math.round(Theme.musicProgressHeight * 0.66 * Config.uiScale)
                        radius: Theme.radiusPill
                        color: Theme.glassTrackBackground
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.round(parent.width * MediaService.progress)
                            radius: Theme.radiusPill
                            color: Theme.surfaceAccent
                        }
                    }

                    // Controles rápidos
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: Math.round(Theme.spacingMd * Config.uiScale)

                        Rectangle {
                            implicitWidth: Math.round(Theme.islandControlSize * Config.uiScale)
                            implicitHeight: Math.round(Theme.islandControlSize * Config.uiScale)
                            radius: Theme.radiusPill
                            opacity: MediaService.canGoPrevious ? 1.0 : Theme.mutedOpacity
                            color: prevMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            MediaGlyph {
                                anchors.centerIn: parent
                                name: "previous"
                                size: Math.round(12 * Config.uiScale)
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
                            implicitWidth: Math.round(Theme.islandPlaySize * Config.uiScale)
                            implicitHeight: Math.round(Theme.islandPlaySize * Config.uiScale)
                            radius: Theme.radiusPill
                            opacity: MediaService.canTogglePlaying ? 1.0 : Theme.mutedOpacity
                            color: playMouse.containsMouse ? Theme.surfaceActive : Theme.surfaceAccent

                            MediaGlyph {
                                anchors.centerIn: parent
                                name: MediaService.isPlaying ? "pause" : "play"
                                size: Math.round(13 * Config.uiScale)
                                strokeColor: playMouse.containsMouse ? Theme.textPrimary : Theme.textInverse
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
                            implicitWidth: Math.round(Theme.islandControlSize * Config.uiScale)
                            implicitHeight: Math.round(Theme.islandControlSize * Config.uiScale)
                            radius: Theme.radiusPill
                            opacity: MediaService.canGoNext ? 1.0 : Theme.mutedOpacity
                            color: nextMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            MediaGlyph {
                                anchors.centerIn: parent
                                name: "next"
                                size: Math.round(12 * Config.uiScale)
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

                // Subvista compacta cuando no hay música activa
                RowLayout {
                    visible: !MediaService.hasActiveMedia
                    Layout.fillWidth: true
                    spacing: Math.round(Theme.spacingMd * Config.uiScale)

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            text: TimeService.timeText
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.monoFamily
                            font.pixelSize: Math.round(Theme.fontSizeTitle * Config.uiScale)
                            font.weight: Font.DemiBold
                        }

                        Text {
                            text: TimeService.dateShortText
                            renderType: Text.NativeRendering
                            color: Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        }
                    }

                    Rectangle {
                        implicitHeight: Math.round(28 * Config.uiScale)
                        implicitWidth: Math.round(volChipRow.implicitWidth + Math.round(14 * Config.uiScale))
                        radius: Theme.radiusPill
                        color: volChipMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: Theme.glassBorderSubtle

                        RowLayout {
                            id: volChipRow
                            anchors.centerIn: parent
                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                            ControlGlyph {
                                name: SystemService.isMuted ? "volume_muted" : "volume_high"
                                size: Math.round(12 * Config.uiScale)
                                strokeColor: SystemService.isMuted ? Theme.textMuted : Theme.textPrimary
                            }

                            Text {
                                text: SystemService.isMuted ? "Mute" : (SystemService.volumePercent + "%")
                                renderType: Text.NativeRendering
                                color: Theme.textSecondary
                                font.family: Theme.monoFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            }
                        }

                        MouseArea {
                            id: volChipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemService.toggleMute()
                        }
                    }

                    Rectangle {
                        visible: Config.enableNotifications
                        implicitWidth: Math.round(28 * Config.uiScale)
                        implicitHeight: Math.round(28 * Config.uiScale)
                        radius: Theme.radiusPill
                        color: Config.doNotDisturb
                            ? Theme.surfaceAccent
                            : (dndChipMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                        border.width: Theme.borderWidth
                        border.color: Config.doNotDisturb ? Theme.surfaceAccent : Theme.glassBorderSubtle

                        ControlGlyph {
                            anchors.centerIn: parent
                            name: Config.doNotDisturb ? "bell_off" : "bell"
                            size: Math.round(12 * Config.uiScale)
                            strokeColor: Config.doNotDisturb ? Theme.textInverse : Theme.textPrimary
                        }

                        MouseArea {
                            id: dndChipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Config.toggleDoNotDisturb()
                        }
                    }

                    Rectangle {
                        implicitWidth: Math.round(24 * Config.uiScale)
                        implicitHeight: Math.round(24 * Config.uiScale)
                        radius: Theme.radiusPill
                        color: collapseIdleMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                        ControlGlyph {
                            anchors.centerIn: parent
                            name: "close"
                            size: Math.round(10 * Config.uiScale)
                            strokeColor: collapseIdleMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                        }

                        MouseArea {
                            id: collapseIdleMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.collapse()
                        }
                    }
                }
            }
        }
    }
}
