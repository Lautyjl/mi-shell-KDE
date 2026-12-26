import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../../config"
import "../../services"
import "../../theme"
import "../media"

PanelWindow {
    id: dockWindow

    property bool musicOpen: false
    property bool autoHideRevealed: false

    readonly property bool isLeft: Config.dockPosition === "left"
    readonly property bool isRight: Config.dockPosition === "right"
    readonly property bool isBottom: !dockWindow.isLeft && !dockWindow.isRight
    readonly property bool isVertical: dockWindow.isLeft || dockWindow.isRight

    readonly property int btnSize: Math.round(Theme.dockButtonSize * Config.uiScale)
    readonly property int iconSize: Math.round(Theme.dockIconSize * Config.uiScale)
    readonly property int pad: Math.round(Theme.dockPadding * Config.uiScale)
    readonly property int gap: Math.round(Theme.spacingSm * Config.uiScale)
    readonly property int itemGap: Math.round(Theme.spacingXs * Config.uiScale)
    readonly property int headroom: Math.round(8 * Config.uiScale)
    readonly property int bottomOffset: Math.round(Config.dockBottomOffset * Config.uiScale)
    readonly property int sideMargin: Math.round(Theme.dockMarginSide * Config.uiScale)
    readonly property int edgeSize: Math.round(Theme.dockAutoHideEdgeSize * Config.uiScale)

    readonly property bool isHidden: Config.dockAutoHide && !dockWindow.autoHideRevealed && !dockWindow.musicOpen

    readonly property var pinnedApps: {
        // Reactivo tanto a Config.dockPinnedApps como a AppsService.apps
        const _all = AppsService.apps;
        const ids = Config.dockPinnedApps || [];
        const out = [];
        for (let i = 0; i < ids.length; i++) {
            const app = AppsService.findById(ids[i]);
            if (app)
                out.push(app);
        }
        return out;
    }

    readonly property int dockContentWidth: Math.round(
        dockWindow.isVertical
            ? (dockWindow.btnSize + dockWindow.pad * 2)
            : (Math.max(1, dockWindow.pinnedApps.length) * dockWindow.btnSize
                + Math.max(0, dockWindow.pinnedApps.length - 1) * dockWindow.itemGap
                + dockWindow.pad * 2)
    )

    readonly property int dockContentHeight: Math.round(
        dockWindow.isVertical
            ? (Math.max(1, dockWindow.pinnedApps.length) * dockWindow.btnSize
                + Math.max(0, dockWindow.pinnedApps.length - 1) * dockWindow.itemGap
                + dockWindow.pad * 2)
            : (dockWindow.btnSize + dockWindow.pad * 2)
    )

    readonly property int contentW: Math.round(visualGroup.implicitWidth)
    readonly property int contentH: Math.round(visualGroup.implicitHeight)

    function requestReveal() {
        hideTimer.stop();
        dockWindow.autoHideRevealed = true;
    }

    function scheduleHide() {
        if (!Config.dockAutoHide || dockWindow.musicOpen)
            return;
        hideTimer.restart();
    }

    function toggleMusicPopup() {
        if (!MediaService.hasActiveMedia)
            return;
        dockWindow.musicOpen = !dockWindow.musicOpen;
    }

    onScreenChanged: {
        if (!dockWindow.screen)
            dockWindow.musicOpen = false;
    }

    anchors {
        left: dockWindow.isLeft
        right: dockWindow.isRight
        bottom: dockWindow.isBottom
    }

    margins {
        left: dockWindow.isLeft ? dockWindow.sideMargin : 0
        right: dockWindow.isRight ? dockWindow.sideMargin : 0
        bottom: dockWindow.isBottom ? dockWindow.bottomOffset : 0
    }

    implicitWidth: Math.round(dockWindow.contentW + (dockWindow.isVertical ? dockWindow.headroom : 0))
    implicitHeight: Math.round(dockWindow.contentH + (dockWindow.isBottom ? dockWindow.headroom : 0))

    exclusionMode: ExclusionMode.Ignore
    color: Theme.transparent

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "mi-shell-dock"

    mask: dockWindow.isHidden ? hiddenRegion : null

    Region {
        id: hiddenRegion
        item: autoHideTrigger
    }

    Timer {
        id: hideTimer
        interval: 450
        repeat: false
        onTriggered: {
            if (Config.dockAutoHide && !dockWindow.musicOpen && !groupHover.hovered && !triggerHover.hovered)
                dockWindow.autoHideRevealed = false;
        }
    }

    Connections {
        target: Config
        function onDockAutoHideChanged() {
            if (!Config.dockAutoHide) {
                hideTimer.stop();
                dockWindow.autoHideRevealed = false;
            }
        }
        function onDockPositionChanged() {
            dockWindow.musicOpen = false;
        }
    }

    // Franja fina en el borde de pantalla para revelar el dock cuando autoHide está activo
    Item {
        id: autoHideTrigger
        anchors.left: dockWindow.isRight ? undefined : parent.left
        anchors.right: dockWindow.isLeft ? undefined : parent.right
        anchors.bottom: parent.bottom
        anchors.top: dockWindow.isVertical ? parent.top : undefined
        width: dockWindow.isVertical ? dockWindow.edgeSize : parent.width
        height: dockWindow.isBottom ? dockWindow.edgeSize : parent.height
        visible: Config.dockAutoHide

        HoverHandler {
            id: triggerHover
            onHoveredChanged: {
                if (hovered)
                    dockWindow.requestReveal();
                else
                    dockWindow.scheduleHide();
            }
        }
    }

    // Grupo principal: dock de apps + cápsula de música integrada (sin hueco si no hay música)
    GridLayout {
        id: visualGroup
        columns: dockWindow.isVertical ? 1 : 2
        rowSpacing: dockWindow.gap
        columnSpacing: dockWindow.gap

        x: {
            if (dockWindow.isLeft)
                return dockWindow.isHidden ? -Math.round(Theme.dockAutoHideOffset * Config.uiScale) : 0;
            if (dockWindow.isRight)
                return dockWindow.isHidden
                    ? Math.round(dockWindow.width + Theme.dockAutoHideOffset * Config.uiScale)
                    : Math.round(dockWindow.headroom);
            return 0;
        }
        y: {
            if (dockWindow.isBottom)
                return dockWindow.isHidden
                    ? Math.round(dockWindow.height + Theme.dockAutoHideOffset * Config.uiScale)
                    : Math.round(dockWindow.headroom);
            return 0;
        }

        opacity: dockWindow.isHidden ? 0.0 : 1.0

        Behavior on x {
            NumberAnimation {
                duration: Theme.animSlow
                easing.type: Easing.OutCubic
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: Theme.animSlow
                easing.type: Easing.OutCubic
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.animNormal
                easing.type: Easing.OutCubic
            }
        }

        HoverHandler {
            id: groupHover
            onHoveredChanged: {
                if (hovered)
                    dockWindow.requestReveal();
                else
                    dockWindow.scheduleHide();
            }
        }

        // Cápsula del dock con aplicaciones fijadas
        Rectangle {
            id: appsSurface
            implicitWidth: dockWindow.dockContentWidth
            implicitHeight: dockWindow.dockContentHeight
            Layout.alignment: dockWindow.isVertical ? Qt.AlignHCenter : Qt.AlignVCenter
            radius: Theme.radiusLg
            color: Theme.barBackground
            border.width: Theme.borderWidth
            border.color: Theme.borderSubtle
            clip: false

            GridLayout {
                anchors.centerIn: parent
                columns: dockWindow.isVertical ? 1 : Math.max(1, dockWindow.pinnedApps.length)
                rowSpacing: dockWindow.itemGap
                columnSpacing: dockWindow.itemGap

                Repeater {
                    model: dockWindow.pinnedApps

                    Item {
                        id: appSlot
                        required property var modelData

                        implicitWidth: dockWindow.btnSize
                        implicitHeight: dockWindow.btnSize
                        width: dockWindow.btnSize
                        height: dockWindow.btnSize

                        Rectangle {
                            id: appButton
                            anchors.fill: parent
                            radius: Theme.radiusMd
                            color: appMouse.containsMouse ? Theme.surfaceHover : Theme.transparent
                            border.width: appMouse.containsMouse ? Theme.borderWidth : 0
                            border.color: Theme.borderSubtle

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            Item {
                                id: iconWrap
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: dockWindow.iconSize
                                height: dockWindow.iconSize
                                transformOrigin: Item.Center
                                scale: appMouse.pressed ? 0.94 : (appMouse.containsMouse ? 1.18 : 1.0)
                                y: {
                                    const base = Math.round((appButton.height - height) / 2);
                                    if (!appMouse.containsMouse || dockWindow.isVertical)
                                        return base;
                                    return base - Math.round(4 * Config.uiScale);
                                }

                                Behavior on scale {
                                    NumberAnimation {
                                        duration: Theme.animFast
                                        easing.type: Easing.OutCubic
                                    }
                                }
                                Behavior on y {
                                    NumberAnimation {
                                        duration: Theme.animFast
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                IconImage {
                                    anchors.fill: parent
                                    visible: appSlot.modelData.iconSource.length > 0
                                    source: appSlot.modelData.iconSource
                                    asynchronous: true
                                    mipmap: true
                                    backer.cache: true
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    visible: appSlot.modelData.iconSource.length === 0
                                    radius: Theme.radiusSm
                                    color: Theme.badgeBackground
                                    border.width: Theme.borderWidth
                                    border.color: Theme.borderSubtle

                                    Text {
                                        anchors.centerIn: parent
                                        text: appSlot.modelData.initial
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeLg * Config.uiScale)
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }

                            MouseArea {
                                id: appMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: function(mouse) {
                                    if (mouse.button === Qt.MiddleButton) {
                                        if (Config.taskbarMiddleClickAction === "close")
                                            WindowService.closeAppWindow(appSlot.modelData);
                                        else
                                            AppsService.launch(appSlot.modelData);
                                    } else {
                                        AppsService.launch(appSlot.modelData);
                                    }
                                }
                            }
                        }

                        // Tooltip limpio con el nombre de la app
                        PopupWindow {
                            visible: dockWindow.screen !== null && appMouse.containsMouse && !dockWindow.isHidden
                            color: Theme.transparent
                            implicitWidth: Math.round(appTipText.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                            implicitHeight: Math.round(appTipText.implicitHeight + Math.round(Theme.spacingXs * 2 * Config.uiScale))

                            anchor.window: dockWindow
                            anchor.item: appSlot
                            anchor.edges: dockWindow.isLeft
                                ? Edges.Right
                                : (dockWindow.isRight ? Edges.Left : Edges.Top)
                            anchor.gravity: dockWindow.isLeft
                                ? Edges.Right
                                : (dockWindow.isRight ? Edges.Left : Edges.Top)
                            anchor.adjustment: PopupAdjustment.Slide
                            anchor.margins.top: 0
                            anchor.margins.bottom: dockWindow.isBottom ? Math.round(Theme.spacingSm * Config.uiScale) : 0
                            anchor.margins.left: dockWindow.isLeft ? Math.round(Theme.spacingSm * Config.uiScale) : 0
                            anchor.margins.right: dockWindow.isRight ? Math.round(Theme.spacingSm * Config.uiScale) : 0

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusSm
                                color: Theme.popupBackground
                                border.width: Theme.borderWidth
                                border.color: Theme.borderStrong

                                Text {
                                    id: appTipText
                                    anchors.centerIn: parent
                                    text: appSlot.modelData.name
                                    renderType: Text.NativeRendering
                                    color: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: Font.Medium
                                }
                            }
                        }
                    }
                }
            }
        }

        // Cápsula compacta de música MPRIS (oculta limpiamente si no hay reproductor activo)
        Rectangle {
            id: musicCapsule
            visible: MediaService.hasActiveMedia
            Layout.alignment: dockWindow.isVertical ? Qt.AlignHCenter : Qt.AlignVCenter
            implicitWidth: {
                if (!visible)
                    return 0;
                if (dockWindow.isVertical)
                    return Math.round(dockWindow.btnSize + dockWindow.pad * 2);
                const maxW = Math.round(Theme.dockMusicPillMaxWidth * Config.uiScale);
                const desired = Math.round(musicRow.implicitWidth + dockWindow.pad * 2 + Math.round(Theme.spacingXs * 2 * Config.uiScale));
                return Math.min(maxW, Math.max(Math.round(136 * Config.uiScale), desired));
            }
            implicitHeight: {
                if (!visible)
                    return 0;
                if (dockWindow.isVertical)
                    return Math.round(musicCol.implicitHeight + dockWindow.pad * 2);
                return dockWindow.dockContentHeight;
            }
            radius: Theme.radiusLg
            color: dockWindow.musicOpen
                ? Theme.pillActiveBackground
                : (musicHover.hovered ? Theme.pillHoverBackground : Theme.barBackground)
            border.width: Theme.borderWidth
            border.color: (dockWindow.musicOpen || musicHover.hovered) ? Theme.borderStrong : Theme.borderSubtle

            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }
            Behavior on border.color {
                ColorAnimation { duration: Theme.animFast }
            }

            HoverHandler {
                id: musicHover
            }

            // Área clicable para abrir/cerrar el popup completo de música
            MouseArea {
                id: musicCapsuleMouse
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: dockWindow.toggleMusicPopup()
            }

            // Diseño horizontal (dockPosition === "bottom")
            RowLayout {
                id: musicRow
                visible: !dockWindow.isVertical
                anchors.fill: parent
                anchors.leftMargin: Math.round(dockWindow.pad + Math.round(Theme.spacingXs * Config.uiScale))
                anchors.rightMargin: Math.round(dockWindow.pad + Math.round(Theme.spacingXs * Config.uiScale))
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                RoundedImage {
                    id: miniArtH
                    implicitWidth: Math.round(Theme.dockMusicArtSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.dockMusicArtSize * Config.uiScale)
                    radius: Theme.radiusSm
                    source: MediaService.artUrl
                    fallbackIconSize: Math.round(Theme.iconSize * Config.uiScale)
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
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: MediaService.artist.length > 0
                        text: MediaService.artist
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        elide: Text.ElideRight
                    }
                }

                // Botón rápido play/pause (sin abrir el popup)
                Rectangle {
                    implicitWidth: Math.round(Theme.dockMusicButtonSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.dockMusicButtonSize * Config.uiScale)
                    radius: Theme.radiusPill
                    opacity: MediaService.canTogglePlaying ? 1.0 : Theme.mutedOpacity
                    color: quickPlayMouseH.containsMouse ? Theme.surfaceActive : Theme.surfaceElevated
                    border.width: Theme.borderWidth
                    border.color: Theme.borderSubtle

                    DockGlyph {
                        anchors.centerIn: parent
                        name: MediaService.isPlaying ? "pause" : "play"
                        size: Math.round(11 * Config.uiScale)
                        strokeColor: Theme.textPrimary
                    }

                    MouseArea {
                        id: quickPlayMouseH
                        anchors.fill: parent
                        enabled: MediaService.canTogglePlaying
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: MediaService.playPause()
                    }
                }
            }

            // Diseño vertical compacto (dockPosition === "left" | "right")
            ColumnLayout {
                id: musicCol
                visible: dockWindow.isVertical
                anchors.centerIn: parent
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                RoundedImage {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: Math.round(Theme.dockMusicArtSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.dockMusicArtSize * Config.uiScale)
                    radius: Theme.radiusSm
                    source: MediaService.artUrl
                    fallbackIconSize: Math.round(Theme.iconSize * Config.uiScale)
                    fallbackIconColor: Theme.textSecondary
                }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: Math.round(Theme.dockMusicButtonSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.dockMusicButtonSize * Config.uiScale)
                    radius: Theme.radiusPill
                    opacity: MediaService.canTogglePlaying ? 1.0 : Theme.mutedOpacity
                    color: quickPlayMouseV.containsMouse ? Theme.surfaceActive : Theme.surfaceElevated
                    border.width: Theme.borderWidth
                    border.color: Theme.borderSubtle

                    DockGlyph {
                        anchors.centerIn: parent
                        name: MediaService.isPlaying ? "pause" : "play"
                        size: Math.round(11 * Config.uiScale)
                        strokeColor: Theme.textPrimary
                    }

                    MouseArea {
                        id: quickPlayMouseV
                        anchors.fill: parent
                        enabled: MediaService.canTogglePlaying
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: MediaService.playPause()
                    }
                }
            }

            // Tooltip en modo vertical cuando el cursor está sobre la cápsula
            PopupWindow {
                visible: dockWindow.screen !== null && dockWindow.isVertical && musicHover.hovered && !dockWindow.musicOpen && !dockWindow.isHidden
                color: Theme.transparent
                implicitWidth: Math.round(
                    Math.min(musicTipText.implicitWidth, Math.round(240 * Config.uiScale))
                    + Math.round(Theme.spacingMd * 2 * Config.uiScale)
                )
                implicitHeight: Math.round(musicTipText.implicitHeight + Math.round(Theme.spacingXs * 2 * Config.uiScale))

                anchor.window: dockWindow
                anchor.item: musicCapsule
                anchor.edges: dockWindow.isLeft ? Edges.Right : Edges.Left
                anchor.gravity: dockWindow.isLeft ? Edges.Right : Edges.Left
                anchor.adjustment: PopupAdjustment.Slide
                anchor.margins.left: dockWindow.isLeft ? Math.round(Theme.spacingSm * Config.uiScale) : 0
                anchor.margins.right: dockWindow.isRight ? Math.round(Theme.spacingSm * Config.uiScale) : 0

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusSm
                    color: Theme.popupBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.borderStrong

                    Text {
                        id: musicTipText
                        anchors.centerIn: parent
                        text: MediaService.artist.length > 0
                            ? (MediaService.displayTitle + " — " + MediaService.artist)
                            : MediaService.displayTitle
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        width: Math.min(implicitWidth, Math.round(240 * Config.uiScale))
                    }
                }
            }
        }
    }

    // Popup completo de música MPRIS compartido (Overlay, Esc + clic afuera)
    MusicPopup {
        hostWindow: dockWindow
        anchorMode: "dock"
        anchorItem: musicCapsule
        open: dockWindow.musicOpen
        onCloseRequested: dockWindow.musicOpen = false
    }
}
