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

    property var barWindow: null
    property bool open: false
    property bool confirmingReset: false

    readonly property var scalePresets: [0.9, 1.0, 1.1, 1.15, 1.25]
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

    screen: root.barWindow ? root.barWindow.screen : null
    visible: root.open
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

    onOpenChanged: {
        if (root.open) {
            root.confirmingReset = false;
            KdeThemeService.refresh();
            settingsFlick.contentY = 0;
            Qt.callLater(function() {
                card.forceActiveFocus();
            });
        } else {
            root.confirmingReset = false;
        }
    }

    // Fondo sutil clicable para cerrar
    Rectangle {
        anchors.fill: parent
        color: Theme.scrimBackground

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
        color: Theme.popupBackground
        border.width: Theme.borderWidth
        border.color: Theme.borderStrong
        focus: true
        clip: true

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
                            color: Theme.surfaceElevated
                            border.width: Theme.borderWidth
                            border.color: Theme.borderSubtle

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
                            color: Theme.surfaceElevated
                            border.width: Theme.borderWidth
                            border.color: Theme.borderSubtle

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
                            implicitHeight: Math.round(themeSectionRow.implicitHeight + Math.round(Theme.spacingMd * Config.uiScale) * 2)
                            radius: Theme.radiusMd
                            color: Theme.surfaceElevated
                            border.width: Theme.borderWidth
                            border.color: Theme.borderSubtle

                            RowLayout {
                                id: themeSectionRow
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Math.round(Theme.spacingMd * Config.uiScale)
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
                                                ? `Detectado en KDE: ${KdeThemeService.accentHex}`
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
                        }

                        // === RESTABLECER ===
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(resetRow.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                            radius: Theme.radiusMd
                            color: root.confirmingReset ? Theme.dangerSurface : Theme.surfaceElevated
                            border.width: Theme.borderWidth
                            border.color: root.confirmingReset ? Theme.dangerBorder : Theme.borderSubtle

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
