import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"
import "../controlcenter"

PanelWindow {
    id: root

    property var targetScreen: null
    property var barWindow: null
    property bool open: false
    property bool confirmingReset: false
    property real openProgress: root.open ? 1.0 : 0.0

    Behavior on openProgress {
        NumberAnimation {
            duration: root.open ? Theme.animNormal : Theme.animFast
            easing.type: Easing.OutCubic
        }
    }

    readonly property var scalePresets: [0.9, 1.0, 1.1, 1.15, 1.25]
    readonly property int minFloatingMargin: 2
    readonly property int floatingMarginSpan: 22
    readonly property real normalizedFloatingMargin: Math.max(
        0.0,
        Math.min(1.0, (Config.barFloatingMargin - root.minFloatingMargin) / root.floatingMarginSpan)
    )
    readonly property int cardWidth: Math.round(Theme.settingsWidth * Config.uiScale)
    readonly property int edgePad: Math.round(Theme.spacingLg * Config.uiScale)
    readonly property int maxCardHeight: Math.min(
        Math.round(Theme.settingsMaxHeight * Config.uiScale),
        Math.max(Math.round(280 * Config.uiScale), root.height - root.edgePad * 2)
    )
    readonly property real minOpacity: 0.4
    readonly property real opacitySpan: 0.6
    readonly property real normalizedOpacity: Math.max(
        0.0,
        Math.min(1.0, (Config.barOpacity - root.minOpacity) / root.opacitySpan)
    )
    readonly property real minPanelOpacity: 0.45
    readonly property real panelOpacitySpan: 0.55
    readonly property real normalizedPanelOpacity: Math.max(
        0.0,
        Math.min(1.0, (Config.panelOpacity - root.minPanelOpacity) / root.panelOpacitySpan)
    )
    property bool weatherSearchSubmitted: false
    property string icalDraftUrl: ""
    property string obsDraftPort: String(Config.obsPort)
    property string obsDraftPassword: Config.obsPassword

    signal closeRequested()

    function close() {
        root.closeRequested();
    }

    function isScaleSelected(value) {
        return Math.abs(Config.uiScale - value) < 0.015;
    }

    function formatScale(value) {
        return value.toFixed(value % 0.1 === 0 ? 1 : 2);
    }

    readonly property var effectiveScreen: root.targetScreen ? root.targetScreen : (root.barWindow ? root.barWindow.screen : null)

    screen: root.effectiveScreen
    visible: root.effectiveScreen !== null && (root.open || root.openProgress > 0.001)
    color: Theme.transparent
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mi-shell-settings"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onEffectiveScreenChanged: {
        if (!root.effectiveScreen && root.open)
            root.closeRequested();
    }

    onOpenChanged: {
        if (root.open) {
            root.confirmingReset = false;
            root.weatherSearchSubmitted = false;
            root.icalDraftUrl = Config.icalUrl;
            icalUrlInput.text = Config.icalUrl;
            root.obsDraftPort = String(Config.obsPort);
            obsPortInput.text = String(Config.obsPort);
            root.obsDraftPassword = Config.obsPassword;
            obsPasswordInput.text = Config.obsPassword;
            KdeThemeService.refresh();
            WallpaperThemeService.refresh(false);
            if (Config.enableNotifications)
                NotificationService.refreshDaemonStatus();
            settingsFlick.contentY = 0;
            Qt.callLater(function() {
                card.forceActiveFocus();
            });
        } else {
            root.confirmingReset = false;
            root.weatherSearchSubmitted = false;
            WeatherService.clearSearch();
        }
    }

    // Fondo sutil clicable para cerrar
    Rectangle {
        anchors.fill: parent
        color: Theme.scrimBackground
        opacity: root.openProgress

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: root.closeRequested()
        }
    }

    Rectangle {
        id: card
        readonly property int pad: Math.round(Theme.popupPadding * Config.uiScale)
        readonly property int headerH: Math.round(headerRow.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) + Theme.borderWidth)

        width: Math.min(root.cardWidth, Math.max(Math.round(300 * Config.uiScale), root.width - root.edgePad * 2))
        height: Math.round(Math.min(
            card.pad * 2 + card.headerH + Math.round(Theme.spacingMd * Config.uiScale) + contentCol.implicitHeight,
            root.maxCardHeight
        ))
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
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
                ? Math.round((1.0 - root.openProgress) * Theme.animSlideOffset * Config.uiScale)
                : 0
        }

        Keys.onEscapePressed: {
            if (root.confirmingReset)
                root.confirmingReset = false;
            else
                root.closeRequested();
        }

        // Evita que los clics dentro de la tarjeta cierren el panel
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
            anchors.fill: parent
            anchors.margins: card.pad
            spacing: Math.round(Theme.spacingMd * Config.uiScale)

            // --- Cabecera ---
            RowLayout {
                id: headerRow
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                ControlGlyph {
                    name: "settings"
                    size: Math.round((Theme.iconSize + 2) * Config.uiScale)
                    strokeColor: Theme.textPrimary
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: "Configuración"
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeTitle * Config.uiScale)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Los cambios se aplican y guardan automáticamente"
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    implicitWidth: Math.round(28 * Config.uiScale)
                    implicitHeight: Math.round(28 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: closeMouse.containsMouse ? Theme.surfaceHover : Theme.transparent

                    ControlGlyph {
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

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.divider
            }

            // --- Contenido desplazable ---
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Flickable {
                    id: settingsFlick
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: contentCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: contentCol
                        width: settingsFlick.width - (settingsFlick.contentHeight > settingsFlick.height
                            ? Math.round((Theme.settingsScrollBarWidth + Theme.spacingSm) * Config.uiScale)
                            : 0)
                        spacing: Math.round(Theme.spacingMd * Config.uiScale)

                        // === SECCIÓN: BARRA ===
                        Text {
                            text: "BARRA"
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.6
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(barSectionCol.implicitHeight + Math.round(Theme.spacingMd * Config.uiScale) * 2)
                            radius: Theme.radiusMd
                            color: Theme.glassCardBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            ColumnLayout {
                                id: barSectionCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Math.round(Theme.spacingMd * Config.uiScale)
                                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                                // Posición de la barra
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Posición de la barra"
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                        font.weight: Font.Medium
                                    }

                                    RowLayout {
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        Repeater {
                                            model: [
                                                { label: "Arriba", value: "top" },
                                                { label: "Abajo", value: "bottom" }
                                            ]

                                            Rectangle {
                                                id: posBtn
                                                required property var modelData
                                                readonly property bool selected: Config.barPosition === posBtn.modelData.value

                                                implicitHeight: Math.round(Theme.settingsSegmentHeight * Config.uiScale)
                                                implicitWidth: Math.round(posLabel.implicitWidth + Math.round(24 * Config.uiScale))
                                                radius: Theme.radiusSm
                                                color: posBtn.selected
                                                    ? Theme.surfaceAccent
                                                    : (posMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                                border.width: Theme.borderWidth
                                                border.color: posBtn.selected ? Theme.surfaceAccent : Theme.borderSubtle

                                                Behavior on color {
                                                    ColorAnimation { duration: Theme.animFast }
                                                }

                                                Text {
                                                    id: posLabel
                                                    anchors.centerIn: parent
                                                    text: posBtn.modelData.label
                                                    renderType: Text.NativeRendering
                                                    color: posBtn.selected ? Theme.textInverse : Theme.textSecondary
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                    font.weight: posBtn.selected ? Font.DemiBold : Font.Normal
                                                }

                                                MouseArea {
                                                    id: posMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Config.setBarPosition(posBtn.modelData.value)
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Estilo de la barra (Acoplada / Flotante)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Estilo de barra"
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                        font.weight: Font.Medium
                                    }

                                    RowLayout {
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        Repeater {
                                            model: [
                                                { label: "Acoplada", value: "docked" },
                                                { label: "Flotante", value: "floating" }
                                            ]

                                            Rectangle {
                                                id: styleBtn
                                                required property var modelData
                                                readonly property bool selected: Config.barStyle === styleBtn.modelData.value

                                                implicitHeight: Math.round(Theme.settingsSegmentHeight * Config.uiScale)
                                                implicitWidth: Math.round(styleLabel.implicitWidth + Math.round(22 * Config.uiScale))
                                                radius: Theme.radiusSm
                                                color: styleBtn.selected
                                                    ? Theme.surfaceAccent
                                                    : (styleMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                                border.width: Theme.borderWidth
                                                border.color: styleBtn.selected ? Theme.surfaceAccent : Theme.borderSubtle

                                                Behavior on color {
                                                    ColorAnimation { duration: Theme.animFast }
                                                }

                                                Text {
                                                    id: styleLabel
                                                    anchors.centerIn: parent
                                                    text: styleBtn.modelData.label
                                                    renderType: Text.NativeRendering
                                                    color: styleBtn.selected ? Theme.textInverse : Theme.textSecondary
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                    font.weight: styleBtn.selected ? Font.DemiBold : Font.Normal
                                                }

                                                MouseArea {
                                                    id: styleMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Config.setBarStyle(styleBtn.modelData.value)
                                                }
                                            }
                                        }
                                    }
                                }

                                // Margen flotante (solo visible cuando barStyle === "floating")
                                ColumnLayout {
                                    visible: Config.barStyle === "floating"
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Margen flotante"
                                            renderType: Text.NativeRendering
                                            color: Theme.textSecondary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            text: `${Config.barFloatingMargin} px`
                                            renderType: Text.NativeRendering
                                            color: Theme.textSecondary
                                            font.family: Theme.monoFamily
                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        }
                                    }

                                    ControlSlider {
                                        Layout.fillWidth: true
                                        value: root.normalizedFloatingMargin
                                        onValueEdited: function(newVal) {
                                            Config.setBarFloatingMargin(root.minFloatingMargin + newVal * root.floatingMarginSpan);
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Escala de interfaz
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Escala de interfaz"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            text: root.formatScale(Config.uiScale) + "×"
                                            renderType: Text.NativeRendering
                                            color: Theme.textSecondary
                                            font.family: Theme.monoFamily
                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        Repeater {
                                            model: root.scalePresets

                                            Rectangle {
                                                id: scaleBtn
                                                required property real modelData
                                                readonly property bool selected: root.isScaleSelected(scaleBtn.modelData)

                                                Layout.fillWidth: true
                                                implicitHeight: Math.round(Theme.settingsSegmentHeight * Config.uiScale)
                                                radius: Theme.radiusSm
                                                color: scaleBtn.selected
                                                    ? Theme.surfaceAccent
                                                    : (scaleMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                                border.width: Theme.borderWidth
                                                border.color: scaleBtn.selected ? Theme.surfaceAccent : Theme.borderSubtle

                                                Behavior on color {
                                                    ColorAnimation { duration: Theme.animFast }
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: root.formatScale(scaleBtn.modelData)
                                                    renderType: Text.NativeRendering
                                                    color: scaleBtn.selected ? Theme.textInverse : Theme.textSecondary
                                                    font.family: Theme.monoFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                    font.weight: scaleBtn.selected ? Font.DemiBold : Font.Normal
                                                }

                                                MouseArea {
                                                    id: scaleMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Config.setUiScale(scaleBtn.modelData)
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Opacidad de la barra
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Opacidad de la barra"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            text: `${Math.round(Config.barOpacity * 100)}%`
                                            renderType: Text.NativeRendering
                                            color: Theme.textSecondary
                                            font.family: Theme.monoFamily
                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        }
                                    }

                                    ControlSlider {
                                        Layout.fillWidth: true
                                        value: root.normalizedOpacity
                                        onValueEdited: function(newVal) {
                                            Config.setBarOpacity(root.minOpacity + newVal * root.opacitySpan);
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Toggle: Apps en barra
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Apps en barra"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Aplicaciones ancladas y tareas abiertas"
                                            renderType: Text.NativeRendering
                                            color: Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    SettingsSwitch {
                                        checked: Config.barShowPinnedApps
                                        onToggled: function(nextValue) { Config.setBarShowPinnedApps(nextValue); }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Acción de clic del medio en barra de tareas (y Dock)
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Clic del medio en barra de tareas"
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                        font.weight: Font.Medium
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        Repeater {
                                            model: [
                                                { label: "Nueva instancia", value: "new-instance" },
                                                { label: "Cerrar ventana", value: "close" }
                                            ]

                                            Rectangle {
                                                id: midClickBtn
                                                required property var modelData
                                                readonly property bool selected: Config.taskbarMiddleClickAction === midClickBtn.modelData.value

                                                Layout.fillWidth: true
                                                implicitHeight: Math.round(Theme.settingsSegmentHeight * Config.uiScale)
                                                radius: Theme.radiusSm
                                                color: midClickBtn.selected
                                                    ? Theme.surfaceAccent
                                                    : (midClickMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                                border.width: Theme.borderWidth
                                                border.color: midClickBtn.selected ? Theme.surfaceAccent : Theme.borderSubtle

                                                Behavior on color {
                                                    ColorAnimation { duration: Theme.animFast }
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: midClickBtn.modelData.label
                                                    renderType: Text.NativeRendering
                                                    color: midClickBtn.selected ? Theme.textInverse : Theme.textSecondary
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                    font.weight: midClickBtn.selected ? Font.DemiBold : Font.Normal
                                                }

                                                MouseArea {
                                                    id: midClickMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Config.setTaskbarMiddleClickAction(midClickBtn.modelData.value)
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Toggle: Cápsula de música
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Cápsula de música"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Control MPRIS compacto cuando hay reproducción"
                                            renderType: Text.NativeRendering
                                            color: Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    SettingsSwitch {
                                        checked: Config.barShowMedia
                                        onToggled: function(nextValue) { Config.setBarShowMedia(nextValue); }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Toggle: Ecualizador de música
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Ecualizador de música"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: AudioVisualizerService.available
                                                ? "Onda en vivo con cava solo mientras suena música"
                                                : "cava no detectado en el sistema"
                                            renderType: Text.NativeRendering
                                            color: AudioVisualizerService.available ? Theme.textMuted : Theme.danger
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    SettingsSwitch {
                                        checked: Config.enableMusicVisualizer
                                        onToggled: function(nextValue) { Config.setEnableMusicVisualizer(nextValue); }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Toggle: Bandeja del sistema
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Bandeja del sistema"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Iconos de apps en segundo plano y menú contextual"
                                            renderType: Text.NativeRendering
                                            color: Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    SettingsSwitch {
                                        checked: Config.barShowTray
                                        onToggled: function(nextValue) { Config.setBarShowTray(nextValue); }
                                    }
                                }
                            }
                        }

                        // === SECCIÓN: DOCK OPCIONAL ===
                        Text {
                            text: "DOCK OPCIONAL"
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.6
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(dockSectionCol.implicitHeight + Math.round(Theme.spacingMd * Config.uiScale) * 2)
                            radius: Theme.radiusMd
                            color: Theme.glassCardBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            ColumnLayout {
                                id: dockSectionCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Math.round(Theme.spacingMd * Config.uiScale)
                                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Dock flotante"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Muestra el dock independiente además de la barra"
                                            renderType: Text.NativeRendering
                                            color: Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    SettingsSwitch {
                                        checked: Config.enableDock
                                        onToggled: function(nextValue) { Config.setEnableDock(nextValue); }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)
                                    opacity: Config.enableDock ? 1.0 : Theme.mutedOpacity

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Auto-ocultar dock"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: Config.enableDock
                                                ? "Oculta el dock hasta acercar el cursor al borde"
                                                : "Activá el dock para usarlo"
                                            renderType: Text.NativeRendering
                                            color: Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    SettingsSwitch {
                                        checked: Config.dockAutoHide
                                        onToggled: function(nextValue) { Config.setDockAutoHide(nextValue); }
                                    }
                                }
                            }
                        }

                        // === SECCIÓN: APARIENCIA ===
                        Text {
                            text: "APARIENCIA"
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.6
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(themeSectionCol.implicitHeight + Math.round(Theme.spacingMd * Config.uiScale) * 2)
                            radius: Theme.radiusMd
                            color: Theme.glassCardBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            ColumnLayout {
                                id: themeSectionCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Math.round(Theme.spacingMd * Config.uiScale)
                                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                                // Selector visual de paleta de colores
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Transparencia de paneles y popups"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            text: `${Math.round(Config.panelOpacity * 100)}%`
                                            renderType: Text.NativeRendering
                                            color: Theme.textSecondary
                                            font.family: Theme.monoFamily
                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Aplica efecto cristal a popups, tarjetas y overlays"
                                        renderType: Text.NativeRendering
                                        color: Theme.textMuted
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                        elide: Text.ElideRight
                                    }

                                    ControlSlider {
                                        Layout.fillWidth: true
                                        value: root.normalizedPanelOpacity
                                        onValueEdited: function(newVal) {
                                            Config.setPanelOpacity(root.minPanelOpacity + newVal * root.panelOpacitySpan);
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Selector visual de paleta de colores (continuación)
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Paleta de colores"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            text: Theme.activePalette.label
                                            renderType: Text.NativeRendering
                                            color: Theme.textSecondary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        }
                                    }

                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        Repeater {
                                            model: Theme.colorPresets

                                            Rectangle {
                                                id: presetBtn
                                                required property var modelData
                                                readonly property bool selected: Config.colorPreset === presetBtn.modelData.id

                                                implicitHeight: Math.round(Theme.settingsSegmentHeight * Config.uiScale)
                                                implicitWidth: Math.round(presetRow.implicitWidth + Math.round(18 * Config.uiScale))
                                                radius: Theme.radiusSm
                                                color: presetBtn.selected
                                                    ? Theme.accentSubtle
                                                    : (presetMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                                border.width: Theme.borderWidth
                                                border.color: presetBtn.selected
                                                    ? Theme.accentBorder
                                                    : (presetMouse.containsMouse ? Theme.borderStrong : Theme.borderSubtle)

                                                Behavior on color {
                                                    ColorAnimation { duration: Theme.animFast }
                                                }
                                                Behavior on border.color {
                                                    ColorAnimation { duration: Theme.animFast }
                                                }

                                                RowLayout {
                                                    id: presetRow
                                                    anchors.centerIn: parent
                                                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                                    // Muestra visual: fondo + acento de la paleta
                                                    Item {
                                                        implicitWidth: Math.round((Theme.settingsSwatchSize + 6) * Config.uiScale)
                                                        implicitHeight: Math.round((Theme.settingsSwatchSize - 2) * Config.uiScale)

                                                        Rectangle {
                                                            width: Math.round((Theme.settingsSwatchSize - 2) * Config.uiScale)
                                                            height: width
                                                            radius: Theme.radiusPill
                                                            color: presetBtn.modelData.background
                                                            border.width: Theme.borderWidth
                                                            border.color: Theme.borderStrong
                                                            anchors.left: parent.left
                                                            anchors.verticalCenter: parent.verticalCenter
                                                        }

                                                        Rectangle {
                                                            width: Math.round((Theme.settingsSwatchSize - 2) * Config.uiScale)
                                                            height: width
                                                            radius: Theme.radiusPill
                                                            color: presetBtn.modelData.accent
                                                            border.width: Theme.borderWidth
                                                            border.color: Theme.borderStrong
                                                            anchors.right: parent.right
                                                            anchors.verticalCenter: parent.verticalCenter
                                                        }
                                                    }

                                                    Text {
                                                        text: presetBtn.modelData.label
                                                        renderType: Text.NativeRendering
                                                        color: presetBtn.selected ? Theme.textPrimary : Theme.textSecondary
                                                        font.family: Theme.fontFamily
                                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                        font.weight: presetBtn.selected ? Font.DemiBold : Font.Normal
                                                    }
                                                }

                                                MouseArea {
                                                    id: presetMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (presetBtn.modelData.id === "dynamic")
                                                            WallpaperThemeService.refresh(false);
                                                        Config.setColorPreset(presetBtn.modelData.id);
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Vista previa de la paleta extraída del fondo y botón Reanalizar
                                    Rectangle {
                                        visible: Config.colorPreset === "dynamic"
                                        Layout.fillWidth: true
                                        implicitHeight: Math.round(dynamicBoxCol.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                                        radius: Theme.radiusSm
                                        color: Theme.glassOverlayBackground
                                        border.width: Theme.borderWidth
                                        border.color: Theme.glassBorderSubtle

                                        ColumnLayout {
                                            id: dynamicBoxCol
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: Math.round(2 * Config.uiScale)

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: {
                                                            if (WallpaperThemeService.analyzing)
                                                                return "Analizando fondo de pantalla...";
                                                            if (WallpaperThemeService.errorMessage.length > 0)
                                                                return WallpaperThemeService.errorMessage;
                                                            if (WallpaperThemeService.hasPalette)
                                                                return WallpaperThemeService.sourceTypeLabel + ": " + WallpaperThemeService.sourceName;
                                                            return "Sin fondo analizado todavía";
                                                        }
                                                        renderType: Text.NativeRendering
                                                        color: WallpaperThemeService.errorMessage.length > 0
                                                            ? Theme.danger
                                                            : Theme.textSecondary
                                                        font.family: Theme.fontFamily
                                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                        elide: Text.ElideRight
                                                    }

                                                    // Muestras de los colores extraídos (fondo, superficie, tarjeta, acento, acento suave, texto)
                                                    RowLayout {
                                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                                        Repeater {
                                                            model: [
                                                                { label: "Fondo", col: WallpaperThemeService.backgroundHex },
                                                                { label: "Base", col: WallpaperThemeService.surfaceHex },
                                                                { label: "Tarjeta", col: WallpaperThemeService.surfaceElevatedHex },
                                                                { label: "Acento", col: WallpaperThemeService.accentHex },
                                                                { label: "Suave", col: WallpaperThemeService.accentSoftHex },
                                                                { label: "Texto", col: WallpaperThemeService.textPrimaryHex }
                                                            ]

                                                            Rectangle {
                                                                required property var modelData
                                                                implicitWidth: Math.round(Theme.settingsSwatchSize * Config.uiScale)
                                                                implicitHeight: Math.round(Theme.settingsSwatchSize * Config.uiScale)
                                                                radius: Theme.radiusPill
                                                                color: modelData.col
                                                                border.width: Theme.borderWidth
                                                                border.color: Theme.glassBorderStrong
                                                            }
                                                        }

                                                        Text {
                                                            text: WallpaperThemeService.accentHex
                                                            renderType: Text.NativeRendering
                                                            color: Theme.textMuted
                                                            font.family: Theme.monoFamily
                                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                        }
                                                    }
                                                }

                                                Rectangle {
                                                    implicitHeight: Math.round(Theme.settingsSegmentHeight * Config.uiScale)
                                                    implicitWidth: Math.round(reanalyzeRow.implicitWidth + Math.round(16 * Config.uiScale))
                                                    radius: Theme.radiusSm
                                                    color: reanalyzeMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                                                    border.width: Theme.borderWidth
                                                    border.color: reanalyzeMouse.containsMouse ? Theme.borderStrong : Theme.borderSubtle
                                                    opacity: WallpaperThemeService.analyzing ? Theme.mutedOpacity : 1.0

                                                    RowLayout {
                                                        id: reanalyzeRow
                                                        anchors.centerIn: parent
                                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                                        ControlGlyph {
                                                            name: "refresh"
                                                            size: Math.round(11 * Config.uiScale)
                                                            strokeColor: Theme.textPrimary
                                                        }

                                                        Text {
                                                            text: WallpaperThemeService.analyzing ? "..." : "Reanalizar fondo"
                                                            renderType: Text.NativeRendering
                                                            color: Theme.textPrimary
                                                            font.family: Theme.fontFamily
                                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                            font.weight: Font.Medium
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: reanalyzeMouse
                                                        anchors.fill: parent
                                                        enabled: !WallpaperThemeService.analyzing
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: WallpaperThemeService.refresh(true)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Sincronizar color de énfasis de KDE (solo pisa el acento)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(2 * Config.uiScale)

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Sincronizar color de énfasis de KDE"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                            Rectangle {
                                                visible: KdeThemeService.hasAccent
                                                implicitWidth: Math.round((Theme.settingsSwatchSize - 4) * Config.uiScale)
                                                implicitHeight: Math.round((Theme.settingsSwatchSize - 4) * Config.uiScale)
                                                radius: Theme.radiusPill
                                                color: KdeThemeService.accentColor
                                                border.width: Theme.borderWidth
                                                border.color: Theme.borderStrong
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: KdeThemeService.hasAccent
                                                    ? `Detectado en KDE: ${KdeThemeService.accentHex} (solo acento)`
                                                    : "No se detectó color de énfasis en kdeglobals"
                                                renderType: Text.NativeRendering
                                                color: Theme.textMuted
                                                font.family: Theme.monoFamily
                                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    SettingsSwitch {
                                        checked: Config.syncKdeAccent
                                        onToggled: function(nextValue) {
                                            if (nextValue)
                                                KdeThemeService.refresh();
                                            Config.setSyncKdeAccent(nextValue);
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Animaciones de la shell
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Animaciones de la shell"
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                        font.weight: Font.Medium
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        Repeater {
                                            model: [
                                                { label: "Fluida", value: "smooth" },
                                                { label: "Rápida", value: "snappy" },
                                                { label: "Desactivadas", value: "none" }
                                            ]

                                            Rectangle {
                                                id: animBtn
                                                required property var modelData
                                                readonly property bool selected: Config.animationPreset === animBtn.modelData.value

                                                Layout.fillWidth: true
                                                implicitHeight: Math.round(Theme.settingsSegmentHeight * Config.uiScale)
                                                radius: Theme.radiusSm
                                                color: animBtn.selected
                                                    ? Theme.surfaceAccent
                                                    : (animMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                                border.width: Theme.borderWidth
                                                border.color: animBtn.selected ? Theme.surfaceAccent : Theme.borderSubtle

                                                Behavior on color {
                                                    ColorAnimation { duration: Theme.animFast }
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: animBtn.modelData.label
                                                    renderType: Text.NativeRendering
                                                    color: animBtn.selected ? Theme.textInverse : Theme.textSecondary
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                    font.weight: animBtn.selected ? Font.DemiBold : Font.Normal
                                                }

                                                MouseArea {
                                                    id: animMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Config.setAnimationPreset(animBtn.modelData.value)
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Estilo de menú de sesión (Compacto / Pantalla completa)
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Estilo de menú de sesión"
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                        font.weight: Font.Medium
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        Repeater {
                                            model: [
                                                { label: "Compacto", value: "compact" },
                                                { label: "Pantalla completa", value: "fullscreen" }
                                            ]

                                            Rectangle {
                                                id: sessStyleBtn
                                                required property var modelData
                                                readonly property bool selected: Config.sessionMenuStyle === sessStyleBtn.modelData.value

                                                Layout.fillWidth: true
                                                implicitHeight: Math.round(Theme.settingsSegmentHeight * Config.uiScale)
                                                radius: Theme.radiusSm
                                                color: sessStyleBtn.selected
                                                    ? Theme.surfaceAccent
                                                    : (sessStyleMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                                border.width: Theme.borderWidth
                                                border.color: sessStyleBtn.selected ? Theme.surfaceAccent : Theme.borderSubtle

                                                Behavior on color {
                                                    ColorAnimation { duration: Theme.animFast }
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: sessStyleBtn.modelData.label
                                                    renderType: Text.NativeRendering
                                                    color: sessStyleBtn.selected ? Theme.textInverse : Theme.textSecondary
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                    font.weight: sessStyleBtn.selected ? Font.DemiBold : Font.Normal
                                                }

                                                MouseArea {
                                                    id: sessStyleMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: Config.setSessionMenuStyle(sessStyleBtn.modelData.value)
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Acceso directo a Efectos de escritorio de KWin
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Efectos de ventanas de KDE"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Animaciones de maximizar, minimizar y compositor"
                                            renderType: Text.NativeRendering
                                            color: Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Rectangle {
                                        implicitHeight: Math.round(Theme.settingsSegmentHeight * Config.uiScale)
                                        implicitWidth: Math.round(effectsLabel.implicitWidth + Math.round(20 * Config.uiScale))
                                        radius: Theme.radiusSm
                                        color: effectsMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                                        border.width: Theme.borderWidth
                                        border.color: effectsMouse.containsMouse ? Theme.borderStrong : Theme.borderSubtle

                                        Behavior on color {
                                            ColorAnimation { duration: Theme.animFast }
                                        }

                                        Text {
                                            id: effectsLabel
                                            anchors.centerIn: parent
                                            text: "Abrir"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        MouseArea {
                                            id: effectsMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.closeRequested();
                                                SystemService.openKdeEffects();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // === SECCIÓN: OSD, NOTIFICACIONES E ISLA ===
                        Text {
                            text: "OSD, NOTIFICACIONES E ISLA"
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.6
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(extrasSectionCol.implicitHeight + Math.round(Theme.spacingMd * Config.uiScale) * 2)
                            radius: Theme.radiusMd
                            color: Theme.glassCardBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            ColumnLayout {
                                id: extrasSectionCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Math.round(Theme.spacingMd * Config.uiScale)
                                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                                // OSD en pantalla
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: "OSD en pantalla"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: Config.enableDynamicIsland
                                                ? "Mostrado dentro de la Isla Dinámica"
                                                : "Cartel breve al cambiar volumen, micrófono o Luz nocturna"
                                            renderType: Text.NativeRendering
                                            color: Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    SettingsSwitch {
                                        checked: Config.enableOsd
                                        onToggled: function(nextValue) { Config.setEnableOsd(nextValue); }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Notificaciones propias
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(2 * Config.uiScale)

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Notificaciones propias"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: {
                                                if (!Config.enableNotifications)
                                                    return "Desactivadas";
                                                if (NotificationService.daemonActive)
                                                    return "Daemon activo en org.freedesktop.Notifications";
                                                if (NotificationService.conflictOwner.length > 0)
                                                    return `Bus en uso por ${NotificationService.conflictOwner} (ceder desde Plasma)`;
                                                if (NotificationService.checkingBus)
                                                    return "Verificando disponibilidad del bus D-Bus...";
                                                return "En espera del bus org.freedesktop.Notifications";
                                            }
                                            renderType: Text.NativeRendering
                                            color: (Config.enableNotifications && NotificationService.conflictOwner.length > 0)
                                                ? Theme.danger
                                                : Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Rectangle {
                                        visible: Config.enableNotifications && NotificationService.conflictOwner.length > 0
                                        implicitWidth: Math.round(26 * Config.uiScale)
                                        implicitHeight: Math.round(26 * Config.uiScale)
                                        radius: Theme.radiusSm
                                        color: notifRetryMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                                        border.width: Theme.borderWidth
                                        border.color: Theme.borderSubtle

                                        ControlGlyph {
                                            anchors.centerIn: parent
                                            name: "refresh"
                                            size: Math.round(12 * Config.uiScale)
                                            strokeColor: Theme.textPrimary
                                        }

                                        MouseArea {
                                            id: notifRetryMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: NotificationService.refreshDaemonStatus()
                                        }
                                    }

                                    SettingsSwitch {
                                        checked: Config.enableNotifications
                                        onToggled: function(nextValue) { Config.setEnableNotifications(nextValue); }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // No molestar
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)
                                    opacity: Config.enableNotifications ? 1.0 : Theme.mutedOpacity

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: "No molestar"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Silencia los popups y guarda los avisos en el historial"
                                            renderType: Text.NativeRendering
                                            color: Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    SettingsSwitch {
                                        enabled: Config.enableNotifications
                                        checked: Config.doNotDisturb
                                        onToggled: function(nextValue) { Config.setDoNotDisturb(nextValue); }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Isla Dinámica opcional
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Isla Dinámica"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Cápsula arriba-centro (luce mejor con la barra abajo)"
                                            renderType: Text.NativeRendering
                                            color: Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    SettingsSwitch {
                                        checked: Config.enableDynamicIsland
                                        onToggled: function(nextValue) { Config.setEnableDynamicIsland(nextValue); }
                                    }
                                }
                            }
                        }

                        // === SECCIÓN: CLIMA ===
                        Text {
                            text: "CLIMA EN CALENDARIO"
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.6
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(weatherSectionCol.implicitHeight + Math.round(Theme.spacingMd * Config.uiScale) * 2)
                            radius: Theme.radiusMd
                            color: Theme.glassCardBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            ColumnLayout {
                                id: weatherSectionCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Math.round(Theme.spacingMd * Config.uiScale)
                                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                                // Interruptor clima
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Mostrar clima en el calendario"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: `Actual: ${Config.weatherCity} (${Config.weatherLat.toFixed(2)}, ${Config.weatherLon.toFixed(2)})`
                                            renderType: Text.NativeRendering
                                            color: Theme.textMuted
                                            font.family: Theme.monoFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    SettingsSwitch {
                                        checked: Config.enableWeather
                                        onToggled: function(nextValue) { Config.setEnableWeather(nextValue); }
                                    }
                                }

                                Rectangle {
                                    visible: Config.enableWeather
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // Buscador de ciudad (Open-Meteo Geocoding)
                                ColumnLayout {
                                    visible: Config.enableWeather
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Buscar ciudad"
                                        renderType: Text.NativeRendering
                                        color: Theme.textSecondary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        font.weight: Font.Medium
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: Math.round(Theme.weatherInputHeight * Config.uiScale)
                                            radius: Theme.radiusSm
                                            color: Theme.glassOverlayBackground
                                            border.width: Theme.borderWidth
                                            border.color: weatherCityInput.activeFocus ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                                            TextInput {
                                                id: weatherCityInput
                                                anchors.fill: parent
                                                anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                verticalAlignment: TextInput.AlignVCenter
                                                renderType: Text.NativeRendering
                                                color: Theme.textPrimary
                                                selectionColor: Theme.surfaceActive
                                                selectedTextColor: Theme.textPrimary
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                clip: true

                                                Keys.onReturnPressed: function(event) {
                                                    root.weatherSearchSubmitted = true;
                                                    WeatherService.searchCity(weatherCityInput.text);
                                                    event.accepted = true;
                                                }
                                                Keys.onEnterPressed: function(event) {
                                                    root.weatherSearchSubmitted = true;
                                                    WeatherService.searchCity(weatherCityInput.text);
                                                    event.accepted = true;
                                                }
                                                Keys.onEscapePressed: function(event) {
                                                    WeatherService.clearSearch();
                                                    root.weatherSearchSubmitted = false;
                                                    card.forceActiveFocus();
                                                    event.accepted = true;
                                                }
                                            }

                                            Text {
                                                anchors.fill: parent
                                                anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                verticalAlignment: Text.AlignVCenter
                                                visible: weatherCityInput.text.length === 0
                                                text: "Ej: Córdoba, Buenos Aires, Madrid..."
                                                renderType: Text.NativeRendering
                                                color: Theme.textMuted
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                elide: Text.ElideRight
                                            }
                                        }

                                        Rectangle {
                                            implicitHeight: Math.round(Theme.weatherInputHeight * Config.uiScale)
                                            implicitWidth: Math.round(searchCityLabel.implicitWidth + Math.round(20 * Config.uiScale))
                                            radius: Theme.radiusSm
                                            color: searchCityMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground
                                            border.width: Theme.borderWidth
                                            border.color: searchCityMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                                            Text {
                                                id: searchCityLabel
                                                anchors.centerIn: parent
                                                text: WeatherService.searching ? "..." : "Buscar"
                                                renderType: Text.NativeRendering
                                                color: Theme.textPrimary
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                font.weight: Font.Medium
                                            }

                                            MouseArea {
                                                id: searchCityMouse
                                                anchors.fill: parent
                                                enabled: !WeatherService.searching
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.weatherSearchSubmitted = true;
                                                    WeatherService.searchCity(weatherCityInput.text);
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        visible: root.weatherSearchSubmitted && !WeatherService.searching && (WeatherService.searchError || WeatherService.searchResults.length === 0)
                                        Layout.fillWidth: true
                                        text: WeatherService.searchError
                                            ? "No se pudo consultar la API de geocodificación."
                                            : "No se encontraron ciudades con ese nombre."
                                        renderType: Text.NativeRendering
                                        color: WeatherService.searchError ? Theme.danger : Theme.textMuted
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    }

                                    ColumnLayout {
                                        visible: WeatherService.searchResults.length > 0
                                        Layout.fillWidth: true
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        Repeater {
                                            model: WeatherService.searchResults

                                            Rectangle {
                                                id: cityRow
                                                required property var modelData
                                                Layout.fillWidth: true
                                                implicitHeight: Math.round(cityRowCol.implicitHeight + Math.round(Theme.spacingXs * Config.uiScale) * 2)
                                                radius: Theme.radiusSm
                                                color: cityRowMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground
                                                border.width: Theme.borderWidth
                                                border.color: cityRowMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                                                ColumnLayout {
                                                    id: cityRowCol
                                                    anchors.fill: parent
                                                    anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                    anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                    anchors.topMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                                    anchors.bottomMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                                    spacing: 1

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: cityRow.modelData.name
                                                        renderType: Text.NativeRendering
                                                        color: Theme.textPrimary
                                                        font.family: Theme.fontFamily
                                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                        font.weight: Font.Medium
                                                        elide: Text.ElideRight
                                                    }

                                                    Text {
                                                        visible: cityRow.modelData.subtitle.length > 0
                                                        Layout.fillWidth: true
                                                        text: cityRow.modelData.subtitle
                                                        renderType: Text.NativeRendering
                                                        color: Theme.textMuted
                                                        font.family: Theme.fontFamily
                                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                MouseArea {
                                                    id: cityRowMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        Config.setWeatherLocation(
                                                            cityRow.modelData.name,
                                                            cityRow.modelData.latitude,
                                                            cityRow.modelData.longitude
                                                        );
                                                        weatherCityInput.text = "";
                                                        root.weatherSearchSubmitted = false;
                                                        WeatherService.clearSearch();
                                                        card.forceActiveFocus();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // === SECCIÓN: EVENTOS iCAL ===
                        Text {
                            text: "EVENTOS DEL CALENDARIO (iCAL)"
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.6
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(icalSectionCol.implicitHeight + Math.round(Theme.spacingMd * Config.uiScale) * 2)
                            radius: Theme.radiusMd
                            color: Theme.glassCardBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            ColumnLayout {
                                id: icalSectionCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Math.round(Theme.spacingMd * Config.uiScale)
                                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                                // Interruptor de eventos iCal
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Mostrar eventos en el Hub Central"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: {
                                                if (!Config.enableCalendarEvents)
                                                    return "Desactivado";
                                                if (!CalendarEventsService.hasUrl)
                                                    return "Sin URL .ics configurada";
                                                if (CalendarEventsService.loading)
                                                    return "Actualizando eventos...";
                                                if (CalendarEventsService.error)
                                                    return CalendarEventsService.errorMessage || "Error al cargar el feed";
                                                if (CalendarEventsService.lastUpdatedText.length > 0)
                                                    return `${CalendarEventsService.eventCount} evento(s) · Actualizado ${CalendarEventsService.lastUpdatedText}`;
                                                return "Feed configurado";
                                            }
                                            renderType: Text.NativeRendering
                                            color: (Config.enableCalendarEvents && CalendarEventsService.error)
                                                ? Theme.danger
                                                : Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }

                                    SettingsSwitch {
                                        checked: Config.enableCalendarEvents
                                        onToggled: function(nextValue) { Config.setEnableCalendarEvents(nextValue); }
                                    }
                                }

                                Rectangle {
                                    visible: Config.enableCalendarEvents
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                // URL de suscripción iCal (.ics) + botón probar/refrescar
                                ColumnLayout {
                                    visible: Config.enableCalendarEvents
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    Text {
                                        Layout.fillWidth: true
                                        text: "URL de suscripción .ics (Google Calendar, etc.)"
                                        renderType: Text.NativeRendering
                                        color: Theme.textSecondary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        font.weight: Font.Medium
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: Math.round(Theme.weatherInputHeight * Config.uiScale)
                                            radius: Theme.radiusSm
                                            color: Theme.glassOverlayBackground
                                            border.width: Theme.borderWidth
                                            border.color: icalUrlInput.activeFocus ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                                            TextInput {
                                                id: icalUrlInput
                                                anchors.fill: parent
                                                anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                verticalAlignment: TextInput.AlignVCenter
                                                renderType: Text.NativeRendering
                                                color: Theme.textPrimary
                                                selectionColor: Theme.surfaceActive
                                                selectedTextColor: Theme.textPrimary
                                                font.family: Theme.monoFamily
                                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                clip: true
                                                onTextChanged: root.icalDraftUrl = text

                                                Keys.onReturnPressed: function(event) {
                                                    Config.setIcalUrl(icalUrlInput.text);
                                                    if (String(icalUrlInput.text || "").trim().length > 0)
                                                        CalendarEventsService.refresh();
                                                    card.forceActiveFocus();
                                                    event.accepted = true;
                                                }
                                                Keys.onEnterPressed: function(event) {
                                                    Config.setIcalUrl(icalUrlInput.text);
                                                    if (String(icalUrlInput.text || "").trim().length > 0)
                                                        CalendarEventsService.refresh();
                                                    card.forceActiveFocus();
                                                    event.accepted = true;
                                                }
                                                Keys.onEscapePressed: function(event) {
                                                    card.forceActiveFocus();
                                                    event.accepted = true;
                                                }
                                            }

                                            Text {
                                                anchors.fill: parent
                                                anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                verticalAlignment: Text.AlignVCenter
                                                visible: icalUrlInput.text.length === 0
                                                text: "https://calendar.google.com/.../basic.ics"
                                                renderType: Text.NativeRendering
                                                color: Theme.textMuted
                                                font.family: Theme.monoFamily
                                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                elide: Text.ElideRight
                                            }
                                        }

                                        Rectangle {
                                            implicitHeight: Math.round(Theme.weatherInputHeight * Config.uiScale)
                                            implicitWidth: Math.round(icalTestLabel.implicitWidth + Math.round(18 * Config.uiScale))
                                            radius: Theme.radiusSm
                                            color: icalTestMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground
                                            border.width: Theme.borderWidth
                                            border.color: icalTestMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle
                                            opacity: CalendarEventsService.loading ? Theme.mutedOpacity : 1.0

                                            Text {
                                                id: icalTestLabel
                                                anchors.centerIn: parent
                                                text: CalendarEventsService.loading ? "..." : "Probar"
                                                renderType: Text.NativeRendering
                                                color: Theme.textPrimary
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                font.weight: Font.Medium
                                            }

                                            MouseArea {
                                                id: icalTestMouse
                                                anchors.fill: parent
                                                enabled: !CalendarEventsService.loading
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    const trimmed = String(icalUrlInput.text || "").trim();
                                                    if (trimmed !== Config.icalUrl)
                                                        Config.setIcalUrl(trimmed);
                                                    else if (trimmed.length > 0)
                                                        CalendarEventsService.refresh();
                                                    card.forceActiveFocus();
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        wrapMode: Text.Wrap
                                        text: "Pegá la dirección pública o secreta en formato iCal. Se refresca automáticamente cada 30 minutos; dejalo vacío para desactivar las consultas."
                                        renderType: Text.NativeRendering
                                        color: Theme.textMuted
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                    }
                                }
                            }
                        }

                        // === SECCIÓN: OBS STUDIO (WEBSOCKET) ===
                        Text {
                            text: "OBS STUDIO (WEBSOCKET)"
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.6
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(obsSectionCol.implicitHeight + Math.round(Theme.spacingMd * Config.uiScale) * 2)
                            radius: Theme.radiusMd
                            color: Theme.glassCardBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            ColumnLayout {
                                id: obsSectionCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Math.round(Theme.spacingMd * Config.uiScale)
                                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(2 * Config.uiScale)

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Control directo de OBS Studio"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                            Rectangle {
                                                implicitWidth: Math.round(Theme.obsDotSize * Config.uiScale)
                                                implicitHeight: Math.round(Theme.obsDotSize * Config.uiScale)
                                                radius: Theme.radiusPill
                                                color: {
                                                    if (!Config.enableObsControl)
                                                        return Theme.textMuted;
                                                    if (ObsService.authError)
                                                        return Theme.danger;
                                                    if (ObsService.connected)
                                                        return Theme.obsConnectedColor;
                                                    return Theme.textMuted;
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: ObsService.statusText + (ObsService.connected && ObsService.isActive
                                                    ? (" · " + (ObsService.paused ? "En pausa " : "Grabando ") + ObsService.elapsedText)
                                                    : "")
                                                renderType: Text.NativeRendering
                                                color: ObsService.authError ? Theme.danger : Theme.textMuted
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    SettingsSwitch {
                                        checked: Config.enableObsControl
                                        onToggled: function(nextValue) { Config.setEnableObsControl(nextValue); }
                                    }
                                }

                                Rectangle {
                                    visible: Config.enableObsControl
                                    Layout.fillWidth: true
                                    implicitHeight: Theme.borderWidth
                                    color: Theme.divider
                                }

                                RowLayout {
                                    visible: Config.enableObsControl
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ColumnLayout {
                                        Layout.preferredWidth: Math.round(Theme.obsPortInputWidth * Config.uiScale)
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        Text {
                                            text: "Puerto"
                                            renderType: Text.NativeRendering
                                            color: Theme.textSecondary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: Math.round(Theme.weatherInputHeight * Config.uiScale)
                                            radius: Theme.radiusSm
                                            color: Theme.glassOverlayBackground
                                            border.width: Theme.borderWidth
                                            border.color: obsPortInput.activeFocus ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                                            TextInput {
                                                id: obsPortInput
                                                anchors.fill: parent
                                                anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                verticalAlignment: TextInput.AlignVCenter
                                                renderType: Text.NativeRendering
                                                color: Theme.textPrimary
                                                selectionColor: Theme.surfaceActive
                                                selectedTextColor: Theme.textPrimary
                                                font.family: Theme.monoFamily
                                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                clip: true
                                                text: String(Config.obsPort)
                                                inputMethodHints: Qt.ImhDigitsOnly
                                                onTextChanged: root.obsDraftPort = text
                                                onEditingFinished: Config.setObsPort(Number(obsPortInput.text))
                                                Keys.onReturnPressed: function(event) {
                                                    Config.setObsPort(Number(obsPortInput.text));
                                                    Config.setObsPassword(obsPasswordInput.text);
                                                    card.forceActiveFocus();
                                                    event.accepted = true;
                                                }
                                                Keys.onEnterPressed: function(event) {
                                                    Config.setObsPort(Number(obsPortInput.text));
                                                    Config.setObsPassword(obsPasswordInput.text);
                                                    card.forceActiveFocus();
                                                    event.accepted = true;
                                                }
                                                Keys.onEscapePressed: function(event) {
                                                    card.forceActiveFocus();
                                                    event.accepted = true;
                                                }
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        Text {
                                            text: "Contraseña WebSocket"
                                            renderType: Text.NativeRendering
                                            color: Theme.textSecondary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: Math.round(Theme.weatherInputHeight * Config.uiScale)
                                            radius: Theme.radiusSm
                                            color: Theme.glassOverlayBackground
                                            border.width: Theme.borderWidth
                                            border.color: obsPasswordInput.activeFocus ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                                            TextInput {
                                                id: obsPasswordInput
                                                anchors.fill: parent
                                                anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                verticalAlignment: TextInput.AlignVCenter
                                                renderType: Text.NativeRendering
                                                echoMode: TextInput.Password
                                                color: Theme.textPrimary
                                                selectionColor: Theme.surfaceActive
                                                selectedTextColor: Theme.textPrimary
                                                font.family: Theme.monoFamily
                                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                clip: true
                                                text: Config.obsPassword
                                                onTextChanged: root.obsDraftPassword = text
                                                onEditingFinished: Config.setObsPassword(obsPasswordInput.text)
                                                Keys.onReturnPressed: function(event) {
                                                    Config.setObsPort(Number(obsPortInput.text));
                                                    Config.setObsPassword(obsPasswordInput.text);
                                                    card.forceActiveFocus();
                                                    event.accepted = true;
                                                }
                                                Keys.onEnterPressed: function(event) {
                                                    Config.setObsPort(Number(obsPortInput.text));
                                                    Config.setObsPassword(obsPasswordInput.text);
                                                    card.forceActiveFocus();
                                                    event.accepted = true;
                                                }
                                                Keys.onEscapePressed: function(event) {
                                                    card.forceActiveFocus();
                                                    event.accepted = true;
                                                }
                                            }

                                            Text {
                                                anchors.fill: parent
                                                anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                verticalAlignment: Text.AlignVCenter
                                                visible: obsPasswordInput.text.length === 0
                                                text: "Sin contraseña"
                                                renderType: Text.NativeRendering
                                                color: Theme.textMuted
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.alignment: Qt.AlignBottom
                                        implicitHeight: Math.round(Theme.weatherInputHeight * Config.uiScale)
                                        implicitWidth: Math.round(obsApplyLabel.implicitWidth + Math.round(18 * Config.uiScale))
                                        radius: Theme.radiusSm
                                        color: obsApplyMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground
                                        border.width: Theme.borderWidth
                                        border.color: obsApplyMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                                        Text {
                                            id: obsApplyLabel
                                            anchors.centerIn: parent
                                            text: "Aplicar"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                            font.weight: Font.Medium
                                        }

                                        MouseArea {
                                            id: obsApplyMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                Config.setObsPort(Number(obsPortInput.text));
                                                Config.setObsPassword(obsPasswordInput.text);
                                                ObsService.syncConfig();
                                                card.forceActiveFocus();
                                            }
                                        }
                                    }
                                }

                                Text {
                                    visible: Config.enableObsControl
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                    text: `Conexión local ws://${Config.obsHost}:${Config.obsPort}. Reconexión automática silenciosa cada 6 s cuando OBS está cerrado.`
                                    renderType: Text.NativeRendering
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                }
                            }
                        }

                        // === RESTABLECER ===
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(resetRow.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                            radius: Theme.radiusMd
                            color: root.confirmingReset ? Theme.dangerSurface : Theme.glassCardBackground
                            border.width: Theme.borderWidth
                            border.color: root.confirmingReset ? Theme.dangerBorder : Theme.glassBorderSubtle

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }
                            Behavior on border.color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            RowLayout {
                                id: resetRow
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                Text {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                    text: root.confirmingReset
                                        ? "¿Restaurar todos los valores por defecto?"
                                        : "Restaurar valores por defecto"
                                    renderType: Text.NativeRendering
                                    color: root.confirmingReset ? Theme.danger : Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: root.confirmingReset ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    visible: root.confirmingReset
                                    implicitHeight: Math.round(Theme.settingsSegmentHeight * Config.uiScale)
                                    implicitWidth: Math.round(cancelResetLabel.implicitWidth + Math.round(20 * Config.uiScale))
                                    radius: Theme.radiusSm
                                    color: cancelResetMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                                    border.width: Theme.borderWidth
                                    border.color: Theme.borderSubtle

                                    Text {
                                        id: cancelResetLabel
                                        anchors.centerIn: parent
                                        text: "Cancelar"
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    }

                                    MouseArea {
                                        id: cancelResetMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.confirmingReset = false
                                    }
                                }

                                Rectangle {
                                    implicitHeight: Math.round(Theme.settingsSegmentHeight * Config.uiScale)
                                    implicitWidth: Math.round(resetBtnLabel.implicitWidth + Math.round(20 * Config.uiScale))
                                    radius: Theme.radiusSm
                                    color: root.confirmingReset
                                        ? Theme.danger
                                        : (resetBtnMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                    border.width: Theme.borderWidth
                                    border.color: root.confirmingReset
                                        ? Theme.danger
                                        : (resetBtnMouse.containsMouse ? Theme.borderStrong : Theme.borderSubtle)

                                    Text {
                                        id: resetBtnLabel
                                        anchors.centerIn: parent
                                        text: root.confirmingReset ? "Confirmar" : "Restaurar"
                                        renderType: Text.NativeRendering
                                        color: root.confirmingReset ? Theme.background : Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        font.weight: root.confirmingReset ? Font.DemiBold : Font.Normal
                                    }

                                    MouseArea {
                                        id: resetBtnMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.confirmingReset) {
                                                Config.resetToDefaults();
                                                root.icalDraftUrl = Config.icalUrl;
                                                icalUrlInput.text = Config.icalUrl;
                                                root.obsDraftPort = String(Config.obsPort);
                                                obsPortInput.text = String(Config.obsPort);
                                                root.obsDraftPassword = Config.obsPassword;
                                                obsPasswordInput.text = Config.obsPassword;
                                                root.confirmingReset = false;
                                            } else {
                                                root.confirmingReset = true;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Indicador sutil de desplazamiento cuando no entra todo en pantalla
                Rectangle {
                    visible: settingsFlick.contentHeight > settingsFlick.height
                    anchors.right: parent.right
                    width: Math.round(Theme.settingsScrollBarWidth * Config.uiScale)
                    radius: Theme.radiusPill
                    color: Theme.borderStrong
                    y: Math.round((settingsFlick.contentY / Math.max(1, settingsFlick.contentHeight)) * settingsFlick.height)
                    height: Math.round(Math.max(
                        Math.round(28 * Config.uiScale),
                        (settingsFlick.height / Math.max(1, settingsFlick.contentHeight)) * settingsFlick.height
                    ))
                }
            }
        }
    }
}
