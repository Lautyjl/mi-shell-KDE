import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../../config"
import "../../services"
import "../../theme"
import "../media"

PanelWindow {
    id: barWindow

    property bool hubOpen: false
    property string hubActiveTab: "calendar"
    property bool controlCenterOpen: false
    property bool sessionOpen: false
    property bool taskMenuOpen: false
    property var taskMenuItem: null
    property Item taskMenuAnchor: null
    property bool trayMenuOpen: false
    property var trayMenuItem: null
    property Item trayMenuAnchor: null

    readonly property Item controlCenterAnchor: controlCenterPill
    readonly property Item sessionAnchor: sessionPill

    signal launcherRequested()
    signal hubTabRequested(string tabName)
    signal controlCenterRequested()
    signal settingsRequested()
    signal notificationsHistoryRequested()
    signal sessionRequested()

    readonly property bool isBottom: Config.barPosition === "bottom"
    readonly property int scaledBarHeight: Math.round(Theme.barHeight * Config.uiScale)
    readonly property int scaledMarginH: Config.barFloating ? Math.round(Config.barFloatingMargin * Config.uiScale) : 0
    readonly property int scaledMarginV: Config.barFloating ? Math.round(Config.barFloatingMargin * Config.uiScale) : 0
    readonly property int popupEdgeOffset: barWindow.implicitHeight - barWindow.scaledMarginV

    readonly property var taskbarItems: WindowService.buildTaskbarItems(
        Config.pinnedApps,
        AppsService.apps,
        WindowService.windows
    )

    function closeLocalPopups() {
        barWindow.taskMenuOpen = false;
        barWindow.taskMenuItem = null;
        barWindow.taskMenuAnchor = null;
        barWindow.trayMenuOpen = false;
        barWindow.trayMenuItem = null;
        barWindow.trayMenuAnchor = null;
    }

    function toggleHubNotifications() {
        barWindow.closeLocalPopups();
        barWindow.notificationsHistoryRequested();
    }

    function openTrayMenu(trayItem, anchor) {
        const sameTarget = barWindow.trayMenuOpen
            && barWindow.trayMenuItem === trayItem;
        barWindow.closeLocalPopups();
        if (sameTarget || !trayItem || !trayItem.hasMenu || !trayItem.menu)
            return;
        barWindow.trayMenuItem = trayItem;
        barWindow.trayMenuAnchor = anchor;
        barWindow.trayMenuOpen = true;
    }

    function openTaskMenu(item, anchor) {
        const sameTarget = barWindow.taskMenuOpen
            && barWindow.taskMenuItem
            && item
            && barWindow.taskMenuItem.key === item.key;
        barWindow.closeLocalPopups();
        if (sameTarget || !item)
            return;
        barWindow.taskMenuItem = item;
        barWindow.taskMenuAnchor = anchor;
        barWindow.taskMenuOpen = true;
    }

    onScreenChanged: {
        if (!barWindow.screen)
            barWindow.closeLocalPopups();
    }

    anchors {
        left: true
        right: true
        top: !barWindow.isBottom
        bottom: barWindow.isBottom
    }

    implicitHeight: barWindow.scaledBarHeight + barWindow.scaledMarginV * 2
    exclusiveZone: Config.barReserveSpace ? barWindow.implicitHeight : 0
    exclusionMode: Config.barReserveSpace ? ExclusionMode.Normal : ExclusionMode.Ignore
    color: Theme.transparent

    Rectangle {
        id: barSurface
        anchors.fill: parent
        anchors.leftMargin: barWindow.scaledMarginH
        anchors.rightMargin: barWindow.scaledMarginH
        anchors.topMargin: barWindow.scaledMarginV
        anchors.bottomMargin: barWindow.scaledMarginV

        radius: Config.barFloating ? Theme.radiusLg : 0
        color: Theme.barBackground
        border.width: Config.barFloating ? Theme.borderWidth : 0
        border.color: Theme.glassBorderStrong

        // En modo acoplado, borde sutil de 1px únicamente hacia el lado de las ventanas
        Rectangle {
            visible: !Config.barFloating
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: barWindow.isBottom ? parent.top : undefined
            anchors.bottom: barWindow.isBottom ? undefined : parent.bottom
            height: Theme.borderWidth
            color: Theme.borderSubtle
        }

        // --- Sección izquierda: launcher + escritorios + Vista General + apps ancladas ---
        RowLayout {
            id: leftSection
            anchors.left: parent.left
            anchors.leftMargin: Math.round(Theme.barPaddingHorizontal * Config.uiScale)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            BarPill {
                id: startPill
                hostWindow: barWindow
                horizontalPadding: Math.round(9 * Config.uiScale)
                tooltipText: "Aplicaciones"
                onClicked: {
                    barWindow.closeLocalPopups();
                    barWindow.launcherRequested();
                }

                IconGlyph {
                    name: "logo"
                    size: Math.round(Theme.iconSize * Config.uiScale)
                    strokeColor: Theme.textPrimary
                }
            }

            // Indicador interactivo de escritorios virtuales reales de KDE Plasma 6
            Rectangle {
                id: desktopsGroup
                visible: Config.showVirtualDesktops && KWinService.desktopCount > 0
                implicitHeight: Math.round(Theme.pillHeight * Config.uiScale)
                implicitWidth: Math.round(desktopsRow.implicitWidth + Math.round(Theme.spacingXs * 2 * Config.uiScale))
                radius: Theme.radiusPill
                color: Theme.pillBackground
                border.width: Theme.borderWidth
                border.color: Theme.borderSubtle

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: function(wheel) {
                        if (wheel.angleDelta.y !== 0) {
                            KWinService.cycleDesktop(wheel.angleDelta.y > 0 ? -1 : 1);
                            wheel.accepted = true;
                        }
                    }
                }

                RowLayout {
                    id: desktopsRow
                    anchors.centerIn: parent
                    spacing: Math.round(2 * Config.uiScale)

                    Repeater {
                        model: KWinService.desktops

                        Rectangle {
                            id: wsBtn
                            required property var modelData
                            required property int index

                            readonly property bool isCurrent: modelData.id === KWinService.currentDesktopId
                            readonly property string labelText: KWinService.desktopCount === 1
                                ? modelData.name
                                : String(index + 1)

                            implicitHeight: Math.round((Theme.pillHeight - 6) * Config.uiScale)
                            implicitWidth: Math.round(Math.max(
                                Math.round(24 * Config.uiScale),
                                wsLabel.implicitWidth + Math.round(12 * Config.uiScale)
                            ))
                            radius: Theme.radiusPill
                            color: wsBtn.isCurrent
                                ? Theme.surfaceAccent
                                : (wsMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            Text {
                                id: wsLabel
                                anchors.centerIn: parent
                                text: wsBtn.labelText
                                renderType: Text.NativeRendering
                                color: wsBtn.isCurrent
                                    ? Theme.textInverse
                                    : (wsMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                font.family: KWinService.desktopCount === 1 ? Theme.fontFamily : Theme.monoFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: wsBtn.isCurrent ? Font.DemiBold : Font.Normal
                            }

                            MouseArea {
                                id: wsMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    barWindow.closeLocalPopups();
                                    KWinService.switchDesktop(wsBtn.modelData.id);
                                }
                            }
                        }
                    }
                }
            }

            // Botón discreto para abrir la Vista General de ventanas de KDE (Overview)
            BarPill {
                id: overviewPill
                hostWindow: barWindow
                visible: Config.showOverviewButton
                subtle: true
                horizontalPadding: Math.round(8 * Config.uiScale)
                tooltipText: "Vista general"
                onClicked: {
                    barWindow.closeLocalPopups();
                    KWinService.toggleOverview();
                }

                IconGlyph {
                    name: "overview"
                    size: Math.round(Theme.iconSize * Config.uiScale)
                    strokeColor: overviewPill.hovered ? Theme.textPrimary : Theme.textSecondary
                }
            }

            // Separador sutil antes de la barra de tareas
            Rectangle {
                visible: Config.barShowPinnedApps && barWindow.taskbarItems.length > 0
                implicitWidth: Theme.borderWidth
                implicitHeight: Math.round(Theme.barDividerHeight * Config.uiScale)
                color: Theme.divider
                Layout.leftMargin: Math.round(2 * Config.uiScale)
                Layout.rightMargin: Math.round(2 * Config.uiScale)
            }

            // Barra de tareas real: apps ancladas + apps abiertas agrupadas sin duplicar
            RowLayout {
                id: taskbarRow
                visible: Config.barShowPinnedApps && barWindow.taskbarItems.length > 0
                spacing: Math.round(2 * Config.uiScale)

                Repeater {
                    model: barWindow.taskbarItems

                    Item {
                        id: appSlot
                        required property var modelData

                        readonly property int btnSize: Math.round(Theme.barAppButtonSize * Config.uiScale)
                        readonly property int iconSize: Math.round(Theme.barAppIconSize * Config.uiScale)
                        readonly property bool isRunning: Boolean(appSlot.modelData.isRunning)
                        readonly property bool isActive: Boolean(appSlot.modelData.isActive)
                        readonly property bool allMinimized: Boolean(appSlot.modelData.allMinimized)
                        readonly property int windowCount: Number(appSlot.modelData.windowCount || 0)

                        implicitWidth: appSlot.btnSize
                        implicitHeight: appSlot.btnSize
                        width: appSlot.btnSize
                        height: appSlot.btnSize
                        z: appMouse.dragActive ? 10 : 0

                        Rectangle {
                            id: appButton
                            anchors.fill: parent
                            radius: Theme.radiusSm
                            opacity: appMouse.dragActive ? 0.85 : 1.0
                            color: appSlot.isActive
                                ? Theme.surfaceActive
                                : (appMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)
                            border.width: (appSlot.isActive || appMouse.containsMouse || appMouse.dragActive) ? Theme.borderWidth : 0
                            border.color: (appSlot.isActive || appMouse.dragActive) ? Theme.glassBorderStrong : Theme.borderSubtle
                            transform: Translate {
                                x: appMouse.dragActive ? Math.round(appMouse.dragOffsetX) : 0
                            }

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: Math.round((parent.height - height) / 2 - (appSlot.isRunning ? Math.round(1 * Config.uiScale) : 0))
                                width: appSlot.iconSize
                                height: appSlot.iconSize
                                opacity: (appSlot.isRunning && appSlot.allMinimized && !appMouse.containsMouse)
                                    ? Theme.mutedOpacity
                                    : 1.0
                                scale: appMouse.pressed ? 0.92 : (appMouse.containsMouse ? 1.08 : 1.0)

                                Behavior on scale {
                                    NumberAnimation {
                                        duration: Theme.animFast
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                Behavior on opacity {
                                    NumberAnimation { duration: Theme.animFast }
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
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }

                            // Indicador sutil de app abierta / activa debajo del icono
                            Rectangle {
                                id: runningIndicator
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: Math.round(1 * Config.uiScale)
                                height: Math.round(Theme.barTaskIndicatorHeight * Config.uiScale)
                                width: {
                                    if (!appSlot.isRunning)
                                        return 0;
                                    if (appSlot.isActive)
                                        return Math.round(Theme.barTaskIndicatorActiveWidth * Config.uiScale);
                                    if (appSlot.windowCount > 1)
                                        return Math.round(Theme.barTaskIndicatorMultiWidth * Config.uiScale);
                                    return Math.round(Theme.barTaskIndicatorWidth * Config.uiScale);
                                }
                                radius: Theme.radiusPill
                                opacity: appSlot.isRunning ? 1.0 : 0.0
                                color: appSlot.isActive
                                    ? Theme.textPrimary
                                    : (appSlot.allMinimized ? Theme.textMuted : Theme.textSecondary)

                                Behavior on width {
                                    NumberAnimation {
                                        duration: Theme.animFast
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                Behavior on opacity {
                                    NumberAnimation { duration: Theme.animFast }
                                }

                                Behavior on color {
                                    ColorAnimation { duration: Theme.animFast }
                                }
                            }
                        }

                        MouseArea {
                            id: appMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            cursorShape: appMouse.dragActive ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                            property bool dragActive: false
                            property bool suppressNextClick: false
                            property real pressRowX: 0
                            property real dragOffsetX: 0
                            readonly property int dragThreshold: Math.round(8 * Config.uiScale)

                            onPressed: function(mouse) {
                                if (mouse.button === Qt.LeftButton && appSlot.modelData.isPinned) {
                                    appMouse.pressRowX = appMouse.mapToItem(taskbarRow, mouse.x, mouse.y).x;
                                    appMouse.dragActive = false;
                                    appMouse.dragOffsetX = 0;
                                    appMouse.suppressNextClick = false;
                                }
                            }

                            onPositionChanged: function(mouse) {
                                if (!(appMouse.pressedButtons & Qt.LeftButton) || !appSlot.modelData.isPinned)
                                    return;
                                const curX = appMouse.mapToItem(taskbarRow, mouse.x, mouse.y).x;
                                const dx = curX - appMouse.pressRowX;
                                if (!appMouse.dragActive && Math.abs(dx) >= appMouse.dragThreshold)
                                    appMouse.dragActive = true;
                                if (appMouse.dragActive)
                                    appMouse.dragOffsetX = dx;
                            }

                            onReleased: function(mouse) {
                                if (mouse.button !== Qt.LeftButton || !appMouse.dragActive)
                                    return;
                                const fromIdx = Config.pinnedIndex(appSlot.modelData.appId);
                                const items = barWindow.taskbarItems || [];
                                const pinnedShown = [];
                                for (let i = 0; i < items.length; i++) {
                                    if (items[i].isPinned)
                                        pinnedShown.push(items[i]);
                                }
                                let toIdx = fromIdx;
                                if (pinnedShown.length > 1) {
                                    const step = appSlot.btnSize + Math.round(2 * Config.uiScale);
                                    const droppedCenterX = appSlot.x + appSlot.width / 2 + appMouse.dragOffsetX;
                                    const slotIdx = Math.max(0, Math.min(pinnedShown.length - 1, Math.floor(droppedCenterX / step)));
                                    toIdx = Config.pinnedIndex(pinnedShown[slotIdx].appId);
                                }
                                appMouse.dragActive = false;
                                appMouse.dragOffsetX = 0;
                                appMouse.suppressNextClick = true;
                                if (fromIdx >= 0 && toIdx >= 0 && fromIdx !== toIdx)
                                    Config.movePinnedApp(fromIdx, toIdx);
                            }

                            onCanceled: {
                                appMouse.dragActive = false;
                                appMouse.dragOffsetX = 0;
                                appMouse.suppressNextClick = false;
                            }

                            onClicked: function(mouse) {
                                if (mouse.button === Qt.LeftButton && appMouse.suppressNextClick) {
                                    appMouse.suppressNextClick = false;
                                    return;
                                }
                                if (mouse.button === Qt.RightButton) {
                                    barWindow.openTaskMenu(appSlot.modelData, appSlot);
                                } else if (mouse.button === Qt.MiddleButton) {
                                    barWindow.closeLocalPopups();
                                    if (Config.taskbarMiddleClickAction === "close") {
                                        if (appSlot.isRunning)
                                            WindowService.closeTaskWindow(appSlot.modelData);
                                    } else if (appSlot.modelData.app) {
                                        AppsService.launch(appSlot.modelData.app);
                                    }
                                } else {
                                    barWindow.closeLocalPopups();
                                    WindowService.handleTaskClick(appSlot.modelData);
                                }
                            }
                        }

                        PopupWindow {
                            visible: barWindow.screen !== null && appMouse.containsMouse && !barWindow.taskMenuOpen && !appMouse.dragActive
                            color: Theme.transparent
                            implicitWidth: Math.round(appTipText.implicitWidth + Math.round(16 * Config.uiScale))
                            implicitHeight: Math.round(appTipText.implicitHeight + Math.round(10 * Config.uiScale))

                            anchor.window: barWindow
                            anchor.item: appSlot
                            anchor.edges: barWindow.isBottom ? Edges.Top : Edges.Bottom
                            anchor.gravity: barWindow.isBottom ? Edges.Top : Edges.Bottom
                            anchor.adjustment: PopupAdjustment.Slide
                            anchor.margins.top: barWindow.isBottom ? 0 : Math.round(Theme.spacingSm * Config.uiScale)
                            anchor.margins.bottom: barWindow.isBottom ? Math.round(Theme.spacingSm * Config.uiScale) : 0

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusSm
                                color: Theme.popupBackground
                                border.width: Theme.borderWidth
                                border.color: Theme.borderStrong

                                Text {
                                    id: appTipText
                                    anchors.centerIn: parent
                                    text: appSlot.windowCount > 1
                                        ? `${appSlot.modelData.name} (${appSlot.windowCount})`
                                        : appSlot.modelData.name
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

            // Título de ventana activa (desactivado por defecto en KWin Wayland)
            BarPill {
                id: windowPill
                visible: Config.showActiveWindow
                interactive: false
                subtle: true
                horizontalPadding: Math.round(8 * Config.uiScale)

                RowLayout {
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    IconGlyph {
                        name: "window"
                        size: Math.round((Theme.iconSize - 1) * Config.uiScale)
                        strokeColor: SystemService.hasLiveWindowTitle ? Theme.textSecondary : Theme.textMuted
                    }

                    Text {
                        text: SystemService.activeWindowTitle
                        renderType: Text.NativeRendering
                        color: SystemService.hasLiveWindowTitle ? Theme.textPrimary : Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        Layout.maximumWidth: Math.round(300 * Config.uiScale)
                    }
                }
            }
        }

        // --- Sección central: fecha/hora + cápsula compacta de música MPRIS ---
        RowLayout {
            id: centerSection
            anchors.centerIn: parent
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            BarPill {
                id: clockPill
                active: barWindow.hubOpen && barWindow.hubActiveTab === "calendar"
                horizontalPadding: Math.round(12 * Config.uiScale)

                onClicked: {
                    barWindow.closeLocalPopups();
                    barWindow.hubTabRequested("calendar");
                }

                RowLayout {
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Text {
                        visible: Config.showDate
                        text: TimeService.dateShortText
                        renderType: Text.NativeRendering
                        color: Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                    }

                    Rectangle {
                        visible: Config.showDate
                        implicitWidth: Math.round(3 * Config.uiScale)
                        implicitHeight: Math.round(3 * Config.uiScale)
                        radius: Theme.radiusPill
                        color: Theme.textMuted
                    }

                    Text {
                        text: TimeService.timeText
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                        font.weight: Font.DemiBold
                    }
                }
            }

            // Cápsula compacta de música MPRIS (solo visible si hay media activa)
            Rectangle {
                id: mediaPill
                visible: Config.barShowMedia && MediaService.hasActiveMedia
                implicitHeight: Math.round(Theme.pillHeight * Config.uiScale)
                implicitWidth: Math.min(
                    Math.round(Theme.barMediaMaxWidth * Config.uiScale),
                    Math.round(mediaRow.implicitWidth + Math.round(Theme.spacingXs * 2 * Config.uiScale) + Math.round(4 * Config.uiScale))
                )
                radius: Theme.radiusPill
                color: (barWindow.hubOpen && barWindow.hubActiveTab === "music")
                    ? Theme.pillActiveBackground
                    : (mediaHover.hovered ? Theme.pillHoverBackground : Theme.pillBackground)
                border.width: Theme.borderWidth
                border.color: ((barWindow.hubOpen && barWindow.hubActiveTab === "music") || mediaHover.hovered) ? Theme.borderStrong : Theme.borderSubtle

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }
                Behavior on border.color {
                    ColorAnimation { duration: Theme.animFast }
                }

                HoverHandler {
                    id: mediaHover
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        barWindow.closeLocalPopups();
                        barWindow.hubTabRequested("music");
                    }
                }

                RowLayout {
                    id: mediaRow
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(4 * Config.uiScale)
                    anchors.rightMargin: Math.round(4 * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    RoundedImage {
                        implicitWidth: Math.round(Theme.barMediaArtSize * Config.uiScale)
                        implicitHeight: Math.round(Theme.barMediaArtSize * Config.uiScale)
                        radius: Theme.radiusPill
                        source: MediaService.artUrl
                        fallbackIconSize: Math.round(11 * Config.uiScale)
                        fallbackIconColor: Theme.textSecondary
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.maximumWidth: Math.round(Theme.barMediaTitleMaxWidth * Config.uiScale)
                        text: MediaService.displayTitle
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    AudioVisualizer {
                        compact: true
                        visible: Config.enableMusicVisualizer && AudioVisualizerService.available && MediaService.isPlaying
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Rectangle {
                        implicitWidth: Math.round(Theme.barMediaButtonSize * Config.uiScale)
                        implicitHeight: Math.round(Theme.barMediaButtonSize * Config.uiScale)
                        radius: Theme.radiusPill
                        opacity: MediaService.canTogglePlaying ? 1.0 : Theme.mutedOpacity
                        color: barPlayMouse.containsMouse ? Theme.surfaceActive : Theme.surfaceHover
                        border.width: Theme.borderWidth
                        border.color: Theme.borderSubtle

                        MediaGlyph {
                            anchors.centerIn: parent
                            name: MediaService.isPlaying ? "pause" : "play"
                            size: Math.round(9 * Config.uiScale)
                            strokeColor: Theme.textPrimary
                        }

                        MouseArea {
                            id: barPlayMouse
                            anchors.fill: parent
                            enabled: MediaService.canTogglePlaying
                            hoverEnabled: enabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: MediaService.playPause()
                        }
                    }
                }
            }
        }

        // --- Sección derecha: bandeja del sistema, CPU/RAM, volumen, Ajustes Rápidos y sesión ---
        RowLayout {
            id: rightSection
            anchors.right: showDesktopBtn.left
            anchors.rightMargin: Math.round(Theme.barPaddingHorizontal * Config.uiScale)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            // Píldora de OBS Studio (solo visible cuando está grabando o en pausa)
            // Separada en área de estado/cronómetro (abre el Hub) + botones explícitos Pausar/Reanudar y Detener
            Rectangle {
                id: obsPill
                visible: Config.enableObsControl && ObsService.isActive
                implicitHeight: Math.round(Theme.pillHeight * Config.uiScale)
                implicitWidth: Math.round(obsPillRow.implicitWidth + Math.round(Theme.spacingXs * 2 * Config.uiScale))
                radius: Theme.radiusPill
                color: ObsService.paused
                    ? Theme.obsPausedSurface
                    : Theme.obsRecordingSurface
                border.width: Theme.borderWidth
                border.color: ObsService.paused
                    ? Theme.obsPausedBorder
                    : Theme.obsRecordingBorder

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }
                Behavior on border.color {
                    ColorAnimation { duration: Theme.animFast }
                }

                RowLayout {
                    id: obsPillRow
                    anchors.centerIn: parent
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                    // Área izquierda: punto indicador + cronómetro (clic izquierdo abre el Hub Central)
                    Rectangle {
                        id: obsStatusBtn
                        implicitHeight: Math.round(Theme.barMediaButtonSize * Config.uiScale)
                        implicitWidth: Math.round(obsStatusRow.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                        radius: Theme.radiusPill
                        color: obsStatusMouse.pressed
                            ? Theme.surfaceActive
                            : (obsStatusMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            id: obsStatusRow
                            anchors.centerIn: parent
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            Rectangle {
                                id: obsDot
                                implicitWidth: Math.round(Theme.obsDotSize * Config.uiScale)
                                implicitHeight: Math.round(Theme.obsDotSize * Config.uiScale)
                                radius: Theme.radiusPill
                                color: ObsService.paused
                                    ? Theme.obsPausedColor
                                    : Theme.obsRecordingColor

                                SequentialAnimation on opacity {
                                    running: obsPill.visible && !ObsService.paused && Theme.animationsEnabled
                                    loops: Animation.Infinite
                                    NumberAnimation { to: 0.35; duration: 750; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1.0; duration: 750; easing.type: Easing.InOutSine }
                                }
                            }

                            Text {
                                text: ObsService.elapsedText
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.monoFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: Font.DemiBold
                            }
                        }

                        MouseArea {
                            id: obsStatusMouse
                            anchors.fill: parent
                            z: 1
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                barWindow.closeLocalPopups();
                                barWindow.hubTabRequested("quicksettings");
                            }
                        }

                        PopupWindow {
                            visible: barWindow.screen !== null && obsStatusMouse.containsMouse
                            color: Theme.transparent
                            implicitWidth: Math.round(obsStatusTipText.implicitWidth + Math.round(16 * Config.uiScale))
                            implicitHeight: Math.round(obsStatusTipText.implicitHeight + Math.round(10 * Config.uiScale))

                            anchor.window: barWindow
                            anchor.item: obsStatusBtn
                            anchor.edges: barWindow.isBottom ? Edges.Top : Edges.Bottom
                            anchor.gravity: barWindow.isBottom ? Edges.Top : Edges.Bottom
                            anchor.adjustment: PopupAdjustment.Slide
                            anchor.margins.top: barWindow.isBottom ? 0 : Math.round(Theme.spacingSm * Config.uiScale)
                            anchor.margins.bottom: barWindow.isBottom ? Math.round(Theme.spacingSm * Config.uiScale) : 0

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusSm
                                color: Theme.popupBackground
                                border.width: Theme.borderWidth
                                border.color: Theme.borderStrong

                                Text {
                                    id: obsStatusTipText
                                    anchors.centerIn: parent
                                    text: ObsService.paused
                                        ? "OBS en pausa · Abrir Hub"
                                        : "OBS grabando · Abrir Hub"
                                    renderType: Text.NativeRendering
                                    color: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: Font.Medium
                                }
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: Theme.borderWidth
                        implicitHeight: Math.round(12 * Config.uiScale)
                        color: Theme.divider
                    }

                    // Botón explícito Pausar / Reanudar
                    Rectangle {
                        id: obsPauseBtn
                        implicitWidth: Math.round(Theme.barMediaButtonSize * Config.uiScale)
                        implicitHeight: Math.round(Theme.barMediaButtonSize * Config.uiScale)
                        radius: Theme.radiusPill
                        opacity: ObsService.busy ? Theme.mutedOpacity : 1.0
                        color: obsPauseMouse.pressed
                            ? Theme.surfaceActive
                            : (obsPauseMouse.containsMouse ? Theme.surfaceHover : Theme.glassOverlayBackground)
                        border.width: Theme.borderWidth
                        border.color: obsPauseMouse.containsMouse ? Theme.borderStrong : Theme.borderSubtle

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        IconGlyph {
                            anchors.centerIn: parent
                            name: ObsService.paused ? "obs_play" : "obs_pause"
                            size: Math.round(10 * Config.uiScale)
                            strokeColor: ObsService.paused ? Theme.obsConnectedColor : Theme.obsPausedColor
                        }

                        MouseArea {
                            id: obsPauseMouse
                            anchors.fill: parent
                            z: 1
                            enabled: !ObsService.busy
                            hoverEnabled: true
                            preventStealing: true
                            acceptedButtons: Qt.LeftButton
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.BusyCursor
                            onClicked: ObsService.togglePause()
                        }

                        PopupWindow {
                            visible: barWindow.screen !== null && obsPauseMouse.containsMouse && !obsPauseMouse.pressed
                            color: Theme.transparent
                            implicitWidth: Math.round(obsPauseTipText.implicitWidth + Math.round(16 * Config.uiScale))
                            implicitHeight: Math.round(obsPauseTipText.implicitHeight + Math.round(10 * Config.uiScale))

                            anchor.window: barWindow
                            anchor.item: obsPauseBtn
                            anchor.edges: barWindow.isBottom ? Edges.Top : Edges.Bottom
                            anchor.gravity: barWindow.isBottom ? Edges.Top : Edges.Bottom
                            anchor.adjustment: PopupAdjustment.Slide
                            anchor.margins.top: barWindow.isBottom ? 0 : Math.round(Theme.spacingSm * Config.uiScale)
                            anchor.margins.bottom: barWindow.isBottom ? Math.round(Theme.spacingSm * Config.uiScale) : 0

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusSm
                                color: Theme.popupBackground
                                border.width: Theme.borderWidth
                                border.color: Theme.borderStrong

                                Text {
                                    id: obsPauseTipText
                                    anchors.centerIn: parent
                                    text: ObsService.paused ? "Reanudar grabación" : "Pausar grabación"
                                    renderType: Text.NativeRendering
                                    color: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: Font.Medium
                                }
                            }
                        }
                    }

                    // Botón explícito Detener (nunca bloqueado por busy; dispara al primer clic)
                    Rectangle {
                        id: obsStopBtn
                        implicitWidth: Math.round(Theme.barMediaButtonSize * Config.uiScale)
                        implicitHeight: Math.round(Theme.barMediaButtonSize * Config.uiScale)
                        radius: Theme.radiusPill
                        color: (obsStopMouse.pressed || obsStopMouse.containsMouse)
                            ? Theme.dangerSurface
                            : Theme.glassOverlayBackground
                        border.width: Theme.borderWidth
                        border.color: (obsStopMouse.pressed || obsStopMouse.containsMouse)
                            ? Theme.dangerBorder
                            : Theme.borderSubtle

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        IconGlyph {
                            anchors.centerIn: parent
                            name: "obs_stop"
                            size: Math.round(9 * Config.uiScale)
                            strokeColor: (obsStopMouse.pressed || obsStopMouse.containsMouse) ? Theme.danger : Theme.textPrimary
                        }

                        MouseArea {
                            id: obsStopMouse
                            anchors.fill: parent
                            z: 2
                            enabled: ObsService.connected
                            hoverEnabled: true
                            preventStealing: true
                            acceptedButtons: Qt.LeftButton
                            cursorShape: Qt.PointingHandCursor
                            onPressed: function(mouse) {
                                mouse.accepted = true;
                                ObsService.stopRecord();
                            }
                        }

                        PopupWindow {
                            visible: barWindow.screen !== null && obsStopMouse.containsMouse && !obsStopMouse.pressed
                            color: Theme.transparent
                            implicitWidth: Math.round(obsStopTipText.implicitWidth + Math.round(16 * Config.uiScale))
                            implicitHeight: Math.round(obsStopTipText.implicitHeight + Math.round(10 * Config.uiScale))

                            anchor.window: barWindow
                            anchor.item: obsStopBtn
                            anchor.edges: barWindow.isBottom ? Edges.Top : Edges.Bottom
                            anchor.gravity: barWindow.isBottom ? Edges.Top : Edges.Bottom
                            anchor.adjustment: PopupAdjustment.Slide
                            anchor.margins.top: barWindow.isBottom ? 0 : Math.round(Theme.spacingSm * Config.uiScale)
                            anchor.margins.bottom: barWindow.isBottom ? Math.round(Theme.spacingSm * Config.uiScale) : 0

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusSm
                                color: Theme.popupBackground
                                border.width: Theme.borderWidth
                                border.color: Theme.borderStrong

                                Text {
                                    id: obsStopTipText
                                    anchors.centerIn: parent
                                    text: "Detener grabación"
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

            // Bandeja del sistema real (Quickshell.Services.SystemTray)
            TrayStrip {
                id: trayStrip
                hostWindow: barWindow
                menuOpen: barWindow.trayMenuOpen
                activeTrayItem: barWindow.trayMenuItem
                onMenuRequested: function(trayItem, anchor) {
                    barWindow.openTrayMenu(trayItem, anchor);
                }
                onItemActivated: barWindow.closeLocalPopups()
            }

            // CPU, RAM y GPU (clic abre el Hub Central en la pestaña Rendimiento)
            BarPill {
                id: statsPill
                hostWindow: barWindow
                visible: Config.showCpuRam
                active: barWindow.hubOpen && barWindow.hubActiveTab === "performance"
                horizontalPadding: Math.round(10 * Config.uiScale)
                tooltipText: {
                    const parts = [];
                    if (SystemService.hasCpuTemp)
                        parts.push(`CPU ${Math.round(SystemService.cpuTempC)}°C`);
                    if (SystemService.ramTotalGb > 0)
                        parts.push(`RAM ${SystemService.ramUsedGb.toFixed(1)}/${SystemService.ramTotalGb.toFixed(1)} GiB`);
                    if (SystemService.gpuAvailable && SystemService.hasGpuTempEdge)
                        parts.push(`GPU ${Math.round(SystemService.gpuTempEdgeC)}°C`);
                    return parts.join(" · ");
                }

                onClicked: {
                    barWindow.closeLocalPopups();
                    barWindow.hubTabRequested("performance");
                }

                RowLayout {
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    RowLayout {
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        Text {
                            text: "CPU"
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Medium
                        }

                        Text {
                            text: `${String(SystemService.cpuUsage).padStart(2, "0")}%`
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.monoFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        }
                    }

                    Rectangle {
                        implicitWidth: Theme.borderWidth
                        implicitHeight: Math.round(12 * Config.uiScale)
                        color: Theme.divider
                    }

                    RowLayout {
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        Text {
                            text: "RAM"
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Medium
                        }

                        Text {
                            text: `${String(SystemService.ramUsage).padStart(2, "0")}%`
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.monoFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        }
                    }

                    Rectangle {
                        visible: SystemService.gpuAvailable && SystemService.hasGpuUsage
                        implicitWidth: Theme.borderWidth
                        implicitHeight: Math.round(12 * Config.uiScale)
                        color: Theme.divider
                    }

                    RowLayout {
                        visible: SystemService.gpuAvailable && SystemService.hasGpuUsage
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        Text {
                            text: "GPU"
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Medium
                        }

                        Text {
                            text: `${String(SystemService.gpuUsage).padStart(2, "0")}%`
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.monoFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        }
                    }
                }
            }

            // Volumen (PipeWire): clic/clic medio silencia, rueda sube/baja en pasos de 5% con OSD
            BarPill {
                id: volumePill
                horizontalPadding: Math.round(10 * Config.uiScale)

                onClicked: {
                    SystemService.toggleMute();
                    OsdService.showVolumeFeedback();
                }
                onMiddleClicked: {
                    SystemService.toggleMute();
                    OsdService.showVolumeFeedback();
                }
                onWheelScrolled: function(angleDeltaY) {
                    const step = angleDeltaY > 0 ? Config.volumeStep : -Config.volumeStep;
                    SystemService.adjustVolume(step);
                    OsdService.showVolumeFeedback();
                }

                RowLayout {
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                    IconGlyph {
                        name: {
                            if (SystemService.isMuted || SystemService.volumePercent === 0)
                                return "volume_muted";
                            if (SystemService.volumePercent < 45)
                                return "volume_low";
                            return "volume_high";
                        }
                        size: Math.round(Theme.iconSize * Config.uiScale)
                        strokeColor: SystemService.isMuted ? Theme.textMuted : Theme.textPrimary
                    }

                    Text {
                        text: SystemService.isMuted
                            ? "Mute"
                            : `${String(SystemService.volumePercent).padStart(2, "0")}%`
                        renderType: Text.NativeRendering
                        color: SystemService.isMuted ? Theme.textMuted : Theme.textPrimary
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    }
                }
            }

            // Botón discreto de notificaciones (abre el Hub Central enfocado en Notificaciones)
            BarPill {
                id: bellPill
                hostWindow: barWindow
                visible: Config.enableNotifications
                active: barWindow.hubOpen && barWindow.hubActiveTab === "calendar"
                horizontalPadding: Math.round(9 * Config.uiScale)
                tooltipText: Config.doNotDisturb
                    ? "Notificaciones (No molestar)"
                    : (NotificationService.unreadCount > 0
                        ? `Notificaciones (${NotificationService.unreadCount} sin leer)`
                        : "Notificaciones")

                onClicked: {
                    barWindow.notificationsHistoryRequested();
                }

                Item {
                    implicitWidth: Math.round(Theme.iconSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.iconSize * Config.uiScale)

                    IconGlyph {
                        anchors.centerIn: parent
                        name: Config.doNotDisturb ? "bell_off" : "bell"
                        size: Math.round(Theme.iconSize * Config.uiScale)
                        strokeColor: Config.doNotDisturb ? Theme.textMuted : Theme.textPrimary
                    }

                    Rectangle {
                        visible: NotificationService.unreadCount > 0
                        width: Math.round(Theme.notifBadgeSize * Config.uiScale)
                        height: Math.round(Theme.notifBadgeSize * Config.uiScale)
                        radius: Theme.radiusPill
                        color: Theme.surfaceAccent
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.rightMargin: Math.round(-2 * Config.uiScale)
                        anchors.topMargin: Math.round(-1 * Config.uiScale)
                    }
                }
            }

            // Botón de Centro de Ajustes Rápidos (abre el Hub Central en Ajustes rápidos)
            BarPill {
                id: controlCenterPill
                hostWindow: barWindow
                visible: Config.enableControlCenter || Config.enableHub
                active: (barWindow.hubOpen && barWindow.hubActiveTab === "quicksettings") || barWindow.controlCenterOpen
                horizontalPadding: Math.round(9 * Config.uiScale)
                tooltipText: "Ajustes rápidos"

                onClicked: {
                    barWindow.closeLocalPopups();
                    barWindow.controlCenterRequested();
                }

                IconGlyph {
                    name: "sliders"
                    size: Math.round(Theme.iconSize * Config.uiScale)
                    strokeColor: Theme.textPrimary
                }
            }

            // Botón de sesión
            BarPill {
                id: sessionPill
                active: barWindow.sessionOpen
                horizontalPadding: Math.round(9 * Config.uiScale)

                onClicked: {
                    barWindow.closeLocalPopups();
                    barWindow.sessionRequested();
                }

                IconGlyph {
                    name: "power"
                    size: Math.round(Theme.iconSize * Config.uiScale)
                    strokeColor: Theme.textPrimary
                }
            }
        }

        // Franja minimalista en el borde derecho absoluto para "Mostrar escritorio" (Meta+D)
        Rectangle {
            id: showDesktopBtn
            z: 10
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.round(Theme.barShowDesktopWidth * Config.uiScale)
            topRightRadius: Config.barFloating ? Theme.radiusLg : 0
            bottomRightRadius: Config.barFloating ? Theme.radiusLg : 0
            color: showDesktopMouse.pressed
                ? Theme.surfaceActive
                : (showDesktopMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)

            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }

            // Separador vertical sutil a la izquierda de la franja
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.topMargin: Math.round(Theme.spacingXs * Config.uiScale)
                anchors.bottomMargin: Math.round(Theme.spacingXs * Config.uiScale)
                width: Theme.borderWidth
                color: showDesktopMouse.containsMouse ? Theme.borderStrong : Theme.divider

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }
            }

            MouseArea {
                id: showDesktopMouse
                anchors.fill: parent
                z: 1
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    barWindow.closeLocalPopups();
                    KWinService.toggleShowDesktop();
                }
            }

            PopupWindow {
                visible: barWindow.screen !== null && showDesktopMouse.containsMouse && !showDesktopMouse.pressed
                color: Theme.transparent
                implicitWidth: Math.round(showDesktopTipText.implicitWidth + Math.round(16 * Config.uiScale))
                implicitHeight: Math.round(showDesktopTipText.implicitHeight + Math.round(10 * Config.uiScale))

                anchor.window: barWindow
                anchor.item: showDesktopBtn
                anchor.edges: barWindow.isBottom ? Edges.Top : Edges.Bottom
                anchor.gravity: barWindow.isBottom ? Edges.Top : Edges.Bottom
                anchor.adjustment: PopupAdjustment.Slide
                anchor.margins.top: barWindow.isBottom ? 0 : Math.round(Theme.spacingSm * Config.uiScale)
                anchor.margins.bottom: barWindow.isBottom ? Math.round(Theme.spacingSm * Config.uiScale) : 0

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusSm
                    color: Theme.popupBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.borderStrong

                    Text {
                        id: showDesktopTipText
                        anchors.centerIn: parent
                        text: "Mostrar escritorio (Meta+D)"
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }
                }
            }
        }
    }

    // Popups locales desacoplados (Calendario, Rendimiento, Música y Ajustes viven unificados en Hub)
    TaskContextMenu {
        barWindow: barWindow
        anchorItem: barWindow.taskMenuAnchor
        taskItem: barWindow.taskMenuItem
        open: barWindow.taskMenuOpen
        onCloseRequested: {
            barWindow.taskMenuOpen = false;
            barWindow.taskMenuItem = null;
            barWindow.taskMenuAnchor = null;
        }
    }

    TrayMenu {
        barWindow: barWindow
        anchorItem: barWindow.trayMenuAnchor
        trayItem: barWindow.trayMenuItem
        open: barWindow.trayMenuOpen
        onCloseRequested: {
            barWindow.trayMenuOpen = false;
            barWindow.trayMenuItem = null;
            barWindow.trayMenuAnchor = null;
        }
    }
}
