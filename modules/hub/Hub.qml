import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"
import "../bar"
import "../controlcenter"
import "../media"

PanelWindow {
    id: root

    property var targetScreen: null
    property bool open: false
    // "calendar" | "performance" | "music" | "quicksettings"
    property string activeTab: "calendar"
    // "notifications" | "events"
    property string calendarSection: "notifications"

    property real openProgress: root.open ? 1.0 : 0.0
    property string hoveredRailLabel: ""
    property real hoveredRailY: 0

    readonly property bool isActiveSurface: root.open || root.openProgress > 0.001

    readonly property int cardWidth: Math.min(
        Math.round(Theme.hubCardWidth * Config.uiScale),
        Math.max(Math.round(Theme.hubCardMinWidth * Config.uiScale), root.width - Math.round(Theme.spacingLg * 2 * Config.uiScale))
    )
    readonly property int cardHeight: Math.min(
        Math.round(Theme.hubCardTotalHeight * Config.uiScale),
        Math.max(Math.round(Theme.hubCardMinHeight * Config.uiScale), root.height - Math.round(Theme.spacingLg * 2 * Config.uiScale))
    )
    readonly property int profileBarHeight: Math.round(Theme.hubProfileBarHeight * Config.uiScale)
    readonly property int railWidth: Math.round(Theme.hubRailWidth * Config.uiScale)
    readonly property int railBtnSize: Math.round(Theme.hubRailButtonSize * Config.uiScale)
    readonly property int railIconSize: Math.round(Theme.hubRailIconSize * Config.uiScale)
    readonly property int cardRadius: Math.round(Theme.hubCardRadius * Config.uiScale)

    readonly property var _railTabs: [
        { id: "calendar", label: "Calendario", glyphKind: "bar", icon: "calendar" },
        { id: "performance", label: "Rendimiento", glyphKind: "bar", icon: "cpu" },
        { id: "music", label: "Música", glyphKind: "media", icon: "music" },
        { id: "quicksettings", label: "Ajustes rápidos", glyphKind: "bar", icon: "sliders" }
    ]

    readonly property string activeTabLabel: {
        for (let i = 0; i < root._railTabs.length; i++) {
            if (root._railTabs[i].id === root.activeTab)
                return root._railTabs[i].label;
        }
        return "Calendario";
    }

    signal closeRequested()
    signal settingsRequested()
    signal settingsCategoryRequested(string category)
    signal wallpaperPickerRequested()
    signal tabSelected(string tabName)
    signal calendarSectionSelected(string section)

    Behavior on openProgress {
        NumberAnimation {
            duration: root.open ? Theme.launcherOpenAnimMs : Theme.launcherCloseAnimMs
            easing.type: Easing.OutCubic
        }
    }

    function _resolveTab(tabName) {
        const name = String(tabName || "").trim().toLowerCase();
        if (name === "performance" || name === "hardware" || name === "stats")
            return "performance";
        if (name === "music" || name === "media")
            return "music";
        if (name === "quicksettings" || name === "controlcenter" || name === "controls" || name === "settings")
            return "quicksettings";
        return "calendar";
    }

    function switchTab(tabName) {
        const target = root._resolveTab(tabName);
        if (root.activeTab === target)
            return;
        root.hoveredRailLabel = "";
        root.tabSelected(target);
        Qt.callLater(function() {
            stage.forceActiveFocus();
        });
    }

    function openTab(tabName, section) {
        const target = root._resolveTab(tabName);
        if (target === "calendar" && section && (section === "notifications" || section === "events"))
            root.calendarSectionSelected(section);
        root.tabSelected(target);
        root.hoveredRailLabel = "";
        if (!root.open)
            root.open = true;
        Qt.callLater(function() {
            stage.forceActiveFocus();
        });
    }

    function toggleTab(tabName, section) {
        const target = root._resolveTab(tabName);
        if (root.open && root.activeTab === target) {
            if (target === "calendar" && section && section !== root.calendarSection) {
                root.calendarSectionSelected(section);
                return;
            }
            root.closeRequested();
            return;
        }
        root.openTab(target, section);
    }

    function _activeLoaderItem() {
        if (root.activeTab === "calendar")
            return calendarLoader.item;
        if (root.activeTab === "performance")
            return performanceLoader.item;
        if (root.activeTab === "music")
            return musicLoader.item;
        if (root.activeTab === "quicksettings")
            return quickSettingsLoader.item;
        return null;
    }

    function _handleEscape() {
        const activeView = root._activeLoaderItem();
        if (activeView && typeof activeView.handleEscape === "function") {
            if (activeView.handleEscape())
                return;
        }
        root.closeRequested();
    }

    onTargetScreenChanged: {
        if (!root.targetScreen && root.open)
            root.closeRequested();
    }

    onOpenChanged: {
        if (root.open) {
            root.hoveredRailLabel = "";
            SystemService.refreshUptime();
            Qt.callLater(function() {
                stage.forceActiveFocus();
            });
        } else {
            root.hoveredRailLabel = "";
            if (NotificationService.historyOpen)
                NotificationService.closeHistory();
        }
    }

    Timer {
        interval: 60000
        running: root.open && Config.showHubProfile && root.activeTab !== "calendar"
        repeat: true
        onTriggered: SystemService.refreshUptime()
    }

    onActiveTabChanged: {
        if (root.open && root.activeTab === "calendar" && Config.enableNotifications) {
            NotificationService.openHistory();
        } else if (NotificationService.historyOpen && (!root.open || root.activeTab !== "calendar")) {
            NotificationService.closeHistory();
        }
    }

    Connections {
        target: NotificationService

        function onNotificationActivated() {
            if (root.open)
                root.closeRequested();
        }
    }

    screen: root.targetScreen
    visible: root.targetScreen !== null && root.isActiveSurface
    color: Theme.transparent
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mi-shell-hub"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Scrim suave para cerrar al hacer clic afuera
    Rectangle {
        anchors.fill: parent
        color: Theme.hubScrimBg
        opacity: root.openProgress

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: root.closeRequested()
        }
    }

    // Doble halo / sombra discreta exterior (mismo lenguaje visual que Launcher v1.3.1)
    Rectangle {
        x: Math.round(stage.x - Math.round(Theme.hubShadowPadOuterX * Config.uiScale))
        y: Math.round(stage.y - Math.round(Theme.hubShadowPadOuterY * Config.uiScale))
        width: Math.round(stage.width + Math.round(Theme.hubShadowPadOuterW * Config.uiScale))
        height: Math.round(stage.height + Math.round(Theme.hubShadowPadOuterH * Config.uiScale))
        radius: Math.round(root.cardRadius + Math.round(12 * Config.uiScale))
        color: Theme.hubShadowOuter
        opacity: root.openProgress
        scale: stage.scale
        transform: Translate {
            y: Theme.animationsEnabled
                ? Math.round((1.0 - root.openProgress) * Theme.animSlideOffset * Config.uiScale)
                : 0
        }
    }

    Rectangle {
        x: Math.round(stage.x - Math.round(Theme.hubShadowPadInnerX * Config.uiScale))
        y: Math.round(stage.y - Math.round(Theme.hubShadowPadInnerY * Config.uiScale))
        width: Math.round(stage.width + Math.round(Theme.hubShadowPadInnerW * Config.uiScale))
        height: Math.round(stage.height + Math.round(Theme.hubShadowPadInnerH * Config.uiScale))
        radius: Math.round(root.cardRadius + Math.round(4 * Config.uiScale))
        color: Theme.hubShadowInner
        opacity: root.openProgress
        scale: stage.scale
        transform: Translate {
            y: Theme.animationsEnabled
                ? Math.round((1.0 - root.openProgress) * Theme.animSlideOffset * Config.uiScale)
                : 0
        }
    }

    // Tarjeta flotante central mate y opaca (840 × 540 px)
    Rectangle {
        id: stage
        width: root.cardWidth
        height: root.cardHeight
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        radius: root.cardRadius
        color: Theme.hubCardBg
        border.width: Theme.borderWidth
        border.color: Theme.hubCardBorder
        clip: true
        focus: true
        opacity: root.openProgress
        scale: Theme.animationsEnabled ? (0.975 + 0.025 * root.openProgress) : 1.0
        transform: Translate {
            y: Theme.animationsEnabled
                ? Math.round((1.0 - root.openProgress) * Theme.animSlideOffset * Config.uiScale)
                : 0
        }

        // Absorbe clics dentro de la tarjeta para evitar click-away accidental
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        Keys.onEscapePressed: function(event) {
            root._handleEscape();
            event.accepted = true;
        }
        Keys.onSpacePressed: function(event) {
            if (root.activeTab === "music" && MediaService.hasActiveMedia) {
                MediaService.playPause();
                event.accepted = true;
            }
        }
        Keys.onPressed: function(event) {
            if (event.modifiers & Qt.ControlModifier) {
                if (event.key === Qt.Key_1) {
                    root.switchTab("calendar");
                    event.accepted = true;
                } else if (event.key === Qt.Key_2) {
                    root.switchTab("performance");
                    event.accepted = true;
                } else if (event.key === Qt.Key_3) {
                    root.switchTab("music");
                    event.accepted = true;
                } else if (event.key === Qt.Key_4) {
                    root.switchTab("quicksettings");
                    event.accepted = true;
                }
            }
        }

        // Brillo hairline interior superior
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: Theme.borderWidth
            anchors.left: parent.left
            anchors.leftMargin: parent.radius
            anchors.right: parent.right
            anchors.rightMargin: parent.radius
            height: Theme.borderWidth
            color: Theme.hubCardInnerTop
            z: 5
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // =================================================================
            // CABECERA DE PERFIL COMPACTA (56 px, visible en las 4 subvistas)
            // =================================================================
            Rectangle {
                id: profileBar
                visible: Config.showHubProfile
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: root.profileBarHeight
                Layout.minimumHeight: root.profileBarHeight
                Layout.maximumHeight: root.profileBarHeight
                implicitHeight: root.profileBarHeight
                color: Theme.hubProfileBarBg

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.hubCardPadding * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.hubCardPadding * Config.uiScale)
                    spacing: Math.round(Theme.spacingMd * Config.uiScale)

                    // Bloque clicable de perfil (salta directo a editar perfil en Configuración)
                    Rectangle {
                        id: profileTrigger
                        readonly property int innerH: Math.round(Theme.hubAvatarSize * Config.uiScale) + Math.round(Theme.spacingXs * 2 * Config.uiScale)
                        Layout.fillHeight: false
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredHeight: profileTrigger.innerH
                        Layout.maximumHeight: profileTrigger.innerH
                        Layout.preferredWidth: Math.min(
                            Math.round(profileBar.width * 0.62),
                            Math.round(profileInfoRow.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                        )
                        Layout.minimumWidth: 0
                        implicitHeight: profileTrigger.innerH
                        implicitWidth: Layout.preferredWidth
                        radius: Theme.radiusMd
                        color: profileMouse.containsMouse ? Theme.hubProfileBarHoverBg : Theme.transparent

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            id: profileInfoRow
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingXs * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            spacing: Math.round(Theme.spacingMd * Config.uiScale)

                            HubAvatar {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.fillWidth: false
                                Layout.fillHeight: false
                                size: Math.round(Theme.hubAvatarSize * Config.uiScale)
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignVCenter
                                spacing: Math.round(1 * Config.uiScale)

                                Text {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: SystemService.effectiveProfileName
                                    renderType: Text.NativeRendering
                                    color: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeLg * Config.uiScale)
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: SystemService.profileSubtitle
                                    renderType: Text.NativeRendering
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: profileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.closeRequested();
                                root.settingsCategoryRequested("hub");
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                    }

                    // Chip discreto con la pestaña activa
                    Rectangle {
                        readonly property int chipH: Math.round(Theme.hubProfileChipHeight * Config.uiScale)
                        Layout.fillWidth: false
                        Layout.fillHeight: false
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredHeight: chipH
                        Layout.maximumHeight: chipH
                        Layout.preferredWidth: Math.round(activeTabChipText.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                        implicitHeight: chipH
                        implicitWidth: Layout.preferredWidth
                        radius: Math.round(height / 2)
                        color: Theme.hubProfileChipBg
                        border.width: Theme.borderWidth
                        border.color: Theme.hubProfileChipBorder

                        Text {
                            id: activeTabChipText
                            anchors.centerIn: parent
                            text: root.activeTabLabel
                            renderType: Text.NativeRendering
                            color: Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Medium
                        }
                    }

                    // Botón × de cierre
                    Rectangle {
                        readonly property int closeS: Math.round(Theme.hubProfileCloseSize * Config.uiScale)
                        Layout.fillWidth: false
                        Layout.fillHeight: false
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: closeS
                        Layout.preferredHeight: closeS
                        Layout.maximumHeight: closeS
                        implicitWidth: closeS
                        implicitHeight: closeS
                        radius: Math.round(height / 2)
                        color: hubCloseMouse.containsMouse ? Theme.hubRowHoverBg : Theme.transparent
                        border.width: hubCloseMouse.containsMouse ? Theme.borderWidth : 0
                        border.color: Theme.hubDivider

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        ControlGlyph {
                            anchors.centerIn: parent
                            name: "close"
                            size: Math.round(12 * Config.uiScale)
                            strokeColor: hubCloseMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                        }

                        MouseArea {
                            id: hubCloseMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.closeRequested()
                        }
                    }
                }
            }

            // Separador hairline horizontal debajo de la barra de perfil
            Rectangle {
                visible: Config.showHubProfile
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: Theme.borderWidth
                Layout.minimumHeight: Theme.borderWidth
                Layout.maximumHeight: Theme.borderWidth
                color: Theme.hubProfileBarBorder
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                Layout.minimumHeight: 0
                spacing: 0

            // =================================================================
            // RAIL VERTICAL IZQUIERDO (~54 px)
            // =================================================================
            Rectangle {
                id: leftRail
                Layout.fillWidth: false
                Layout.fillHeight: true
                Layout.preferredWidth: root.railWidth
                Layout.minimumWidth: root.railWidth
                Layout.maximumWidth: root.railWidth
                color: Theme.hubRailBg

                ColumnLayout {
                    anchors.fill: parent
                    anchors.topMargin: Math.round(Theme.hubCardPadding * Config.uiScale)
                    anchors.bottomMargin: Math.round(Theme.hubCardPadding * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    // 4 secciones principales
                    Repeater {
                        model: root._railTabs

                        Item {
                            id: railSlot
                            required property var modelData
                            readonly property bool isActive: root.activeTab === railSlot.modelData.id

                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: root.railBtnSize
                            Layout.maximumHeight: root.railBtnSize
                            implicitHeight: root.railBtnSize

                            // Indicador lateral sutil de pestaña activa
                            Rectangle {
                                visible: railSlot.isActive
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.round(Theme.hubRailIndicatorWidth * Config.uiScale)
                                height: Math.round(Theme.hubRailIndicatorHeight * Config.uiScale)
                                radius: Math.round(width / 2)
                                color: Theme.surfaceAccent
                            }

                            Rectangle {
                                id: railBtn
                                width: root.railBtnSize
                                height: root.railBtnSize
                                anchors.centerIn: parent
                                radius: Math.round(height / 2)
                                color: railSlot.isActive
                                    ? Theme.surfaceAccent
                                    : (railMouse.containsMouse ? Theme.hubRowHoverBg : Theme.transparent)
                                border.width: (!railSlot.isActive && railMouse.containsMouse) ? Theme.borderWidth : 0
                                border.color: Theme.hubDivider

                                Behavior on color {
                                    ColorAnimation { duration: Theme.animFast }
                                }

                                IconGlyph {
                                    visible: railSlot.modelData.glyphKind === "bar"
                                    anchors.centerIn: parent
                                    name: railSlot.modelData.icon
                                    size: root.railIconSize
                                    strokeColor: railSlot.isActive
                                        ? Theme.textInverse
                                        : (railMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                }

                                MediaGlyph {
                                    visible: railSlot.modelData.glyphKind === "media"
                                    anchors.centerIn: parent
                                    name: railSlot.modelData.icon
                                    size: root.railIconSize
                                    strokeColor: railSlot.isActive
                                        ? Theme.textInverse
                                        : (railMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                }

                                // Puntito discreto de notificaciones no leídas en Calendario
                                Rectangle {
                                    visible: railSlot.modelData.id === "calendar"
                                        && !railSlot.isActive
                                        && Config.enableNotifications
                                        && NotificationService.unreadCount > 0
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.rightMargin: Math.round(5 * Config.uiScale)
                                    anchors.topMargin: Math.round(5 * Config.uiScale)
                                    width: Math.round(Theme.notifBadgeSize * Config.uiScale)
                                    height: Math.round(Theme.notifBadgeSize * Config.uiScale)
                                    radius: Math.round(height / 2)
                                    color: Theme.surfaceAccent
                                }

                                // Puntito discreto de grabación OBS en Ajustes rápidos
                                Rectangle {
                                    visible: railSlot.modelData.id === "quicksettings"
                                        && !railSlot.isActive
                                        && Config.enableObsControl
                                        && ObsService.isActive
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.rightMargin: Math.round(5 * Config.uiScale)
                                    anchors.topMargin: Math.round(5 * Config.uiScale)
                                    width: Math.round(Theme.notifBadgeSize * Config.uiScale)
                                    height: Math.round(Theme.notifBadgeSize * Config.uiScale)
                                    radius: Math.round(height / 2)
                                    color: ObsService.paused ? Theme.obsPausedColor : Theme.obsRecordingColor
                                }

                                MouseArea {
                                    id: railMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        const pt = railBtn.mapToItem(stage, 0, railBtn.height / 2);
                                        root.hoveredRailY = Math.round(pt.y);
                                        root.hoveredRailLabel = railSlot.modelData.label;
                                    }
                                    onExited: {
                                        if (root.hoveredRailLabel === railSlot.modelData.label)
                                            root.hoveredRailLabel = "";
                                    }
                                    onClicked: root.switchTab(railSlot.modelData.id)
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 0
                    }

                    // Separador fino antes de Configuración
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillHeight: false
                        Layout.preferredWidth: Math.round(24 * Config.uiScale)
                        Layout.preferredHeight: Theme.borderWidth
                        Layout.maximumHeight: Theme.borderWidth
                        color: Theme.hubDivider
                    }

                    // Botón inferior: abrir Configuración (cierra el Hub limpiamente)
                    Item {
                        visible: Config.enableSettings
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: root.railBtnSize
                        Layout.maximumHeight: root.railBtnSize
                        implicitHeight: root.railBtnSize

                        Rectangle {
                            id: settingsBtn
                            width: root.railBtnSize
                            height: root.railBtnSize
                            anchors.centerIn: parent
                            radius: Math.round(height / 2)
                            color: settingsBtnMouse.containsMouse ? Theme.hubRowHoverBg : Theme.transparent
                            border.width: settingsBtnMouse.containsMouse ? Theme.borderWidth : 0
                            border.color: Theme.hubDivider

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            ControlGlyph {
                                anchors.centerIn: parent
                                name: "settings"
                                size: root.railIconSize
                                strokeColor: settingsBtnMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                            }

                            MouseArea {
                                id: settingsBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    const pt = settingsBtn.mapToItem(stage, 0, settingsBtn.height / 2);
                                    root.hoveredRailY = Math.round(pt.y);
                                    root.hoveredRailLabel = "Configuración";
                                }
                                onExited: {
                                    if (root.hoveredRailLabel === "Configuración")
                                        root.hoveredRailLabel = "";
                                }
                                onClicked: {
                                    root.closeRequested();
                                    root.settingsRequested();
                                }
                            }
                        }
                    }
                }
            }

            // Separador vertical entre rail y vista activa
            Rectangle {
                Layout.fillWidth: false
                Layout.fillHeight: true
                Layout.preferredWidth: Theme.borderWidth
                Layout.minimumWidth: Theme.borderWidth
                Layout.maximumWidth: Theme.borderWidth
                color: Theme.hubDivider
            }

            // =================================================================
            // ÁREA PRINCIPAL CON CARGA BAJO DEMANDA (solo 1 vista instanciada)
            // =================================================================
            Item {
                id: viewHost
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                Layout.minimumHeight: 0
                clip: true

                Loader {
                    id: calendarLoader
                    anchors.fill: parent
                    anchors.margins: Math.round(Theme.hubCardPadding * Config.uiScale)
                    active: root.isActiveSurface && root.activeTab === "calendar"
                    asynchronous: false
                    sourceComponent: HubCalendarView {
                        initialSection: root.calendarSection
                        onSectionChangedByUser: function(sec) {
                            root.calendarSectionSelected(sec);
                        }
                        onCloseRequested: root.closeRequested()
                        onSettingsRequested: {
                            root.closeRequested();
                            root.settingsRequested();
                        }
                    }
                }

                Loader {
                    id: performanceLoader
                    anchors.fill: parent
                    anchors.margins: Math.round(Theme.hubCardPadding * Config.uiScale)
                    active: root.isActiveSurface && root.activeTab === "performance"
                    asynchronous: false
                    sourceComponent: HubPerformanceView {
                        chartsActive: root.isActiveSurface && root.activeTab === "performance"
                    }
                }

                Loader {
                    id: musicLoader
                    anchors.fill: parent
                    anchors.margins: Math.round(Theme.hubCardPadding * Config.uiScale)
                    active: root.isActiveSurface && root.activeTab === "music"
                    asynchronous: false
                    sourceComponent: HubMusicView {
                        liveActive: root.isActiveSurface && root.activeTab === "music"
                        onCloseRequested: root.closeRequested()
                    }
                }

                Loader {
                    id: quickSettingsLoader
                    anchors.fill: parent
                    anchors.margins: Math.round(Theme.hubCardPadding * Config.uiScale)
                    active: root.isActiveSurface && root.activeTab === "quicksettings"
                    asynchronous: false
                    sourceComponent: HubQuickSettingsView {
                        hubOpen: root.open && root.activeTab === "quicksettings"
                        onCloseRequested: root.closeRequested()
                        onWallpaperPickerRequested: {
                            root.closeRequested();
                            root.wallpaperPickerRequested();
                        }
                    }
                }
            }
            }
        }

        // Tooltip discreto del rail izquierdo (flotando dentro de la tarjeta sin salirse)
        Rectangle {
            visible: root.hoveredRailLabel.length > 0
            x: Math.round(root.railWidth + Math.round(Theme.spacingSm * Config.uiScale))
            y: Math.round(Math.max(
                Math.round(Theme.spacingSm * Config.uiScale),
                Math.min(stage.height - height - Math.round(Theme.spacingSm * Config.uiScale), root.hoveredRailY - height / 2)
            ))
            height: Math.round(Theme.hubTooltipHeight * Config.uiScale)
            width: Math.round(railTooltipText.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
            radius: Math.round(height / 2)
            color: Theme.hubTooltipBg
            border.width: Theme.borderWidth
            border.color: Theme.hubCardBorder
            z: 20

            Text {
                id: railTooltipText
                anchors.centerIn: parent
                text: root.hoveredRailLabel
                renderType: Text.NativeRendering
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                font.weight: Font.Medium
            }
        }
    }
}
