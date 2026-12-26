import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"

PanelWindow {
    id: root

    property var targetScreen: null
    property var barWindow: null
    property Item anchorItem: null
    property bool open: false

    // "" (principal) | "wifi" | "bluetooth"
    property string activeSubView: ""
    property bool outputsExpanded: false
    property bool inputsExpanded: false
    property real cardX: 0
    property real openProgress: root.open ? 1.0 : 0.0

    Behavior on openProgress {
        NumberAnimation {
            duration: root.open ? Theme.animNormal : Theme.animFast
            easing.type: Easing.OutCubic
        }
    }

    readonly property bool isBottom: Config.barPosition === "bottom"
    readonly property int cardWidth: Math.round(Theme.controlCenterWidth * Config.uiScale)
    readonly property int edgePad: Math.round(Theme.barMarginHorizontal * Config.uiScale)
    readonly property int cardGap: Math.round(Theme.popupGap * Config.uiScale)
    readonly property int maxCardHeight: Math.min(
        Math.round(Theme.controlCenterMaxHeight * Config.uiScale),
        Math.max(Math.round(240 * Config.uiScale), root.height - root.cardGap - root.edgePad)
    )

    signal closeRequested()
    signal settingsRequested()
    signal wallpaperPickerRequested()

    function openPanel() {
        root.open = true;
    }

    function close() {
        root.closeRequested();
    }

    function toggle() {
        if (root.open)
            root.closeRequested();
        else
            root.openPanel();
    }

    function openSubView(viewName) {
        root.outputsExpanded = false;
        root.inputsExpanded = false;
        root.activeSubView = viewName;
        if (viewName === "wifi")
            NetworkService.refreshNetworks(false);
        else if (viewName === "bluetooth")
            BluetoothService.refresh();
        Qt.callLater(function() { card.forceActiveFocus(); });
    }

    function refreshAll() {
        NetworkService.refresh();
        BluetoothService.refresh();
        ControlService.refresh();
        if (root.activeSubView === "wifi")
            NetworkService.refreshNetworks(true);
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

    margins {
        top: root.isBottom ? 0 : (root.barWindow ? root.barWindow.popupEdgeOffset : 0)
        bottom: root.isBottom ? (root.barWindow ? root.barWindow.popupEdgeOffset : 0) : 0
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mi-shell-controlcenter"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Timer {
        id: deferredOpenRefreshTimer
        interval: 110
        repeat: false
        onTriggered: {
            if (!root.open)
                return;
            NetworkService.refresh();
            BluetoothService.refresh();
            ControlService.refresh();
        }
    }

    onEffectiveScreenChanged: {
        if (!root.effectiveScreen && root.open)
            root.closeRequested();
    }

    onOpenChanged: {
        if (root.open) {
            root.activeSubView = "";
            root.outputsExpanded = false;
            root.inputsExpanded = false;
            // Diferir refrescos externos para que el primer frame se abra de forma instantánea
            deferredOpenRefreshTimer.restart();
            Qt.callLater(function() {
                root.updateCardPosition();
                card.forceActiveFocus();
            });
        } else {
            deferredOpenRefreshTimer.stop();
        }
    }

    onWidthChanged: {
        if (root.open)
            root.updateCardPosition();
    }

    function updateCardPosition() {
        if (root.width <= 0)
            return;
        let rawX = root.width - root.cardWidth - root.edgePad;
        if (root.barWindow && root.barWindow.contentItem && root.anchorItem) {
            const pos = root.anchorItem.mapToItem(root.barWindow.contentItem, 0, 0);
            rawX = pos.x + root.anchorItem.width - root.cardWidth;
        }
        const maxX = Math.max(root.edgePad, root.width - root.cardWidth - root.edgePad);
        root.cardX = Math.max(root.edgePad, Math.min(maxX, Math.round(rawX)));
    }

    // Capa invisible para cerrar al hacer clic afuera
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.closeRequested()
    }

    Rectangle {
        id: card
        x: Math.round(root.cardX)
        y: Math.round(root.isBottom
            ? Math.max(root.edgePad, root.height - height - root.cardGap)
            : root.cardGap)
        width: root.cardWidth
        height: Math.round(Math.min(
            mainLayout.implicitHeight + Math.round(Theme.popupPadding * Config.uiScale) * 2,
            root.maxCardHeight
        ))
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
                ? Math.round((1.0 - root.openProgress) * (root.isBottom ? 1 : -1) * Theme.animSlideOffset * Config.uiScale)
                : 0
        }

        Keys.onEscapePressed: {
            if (root.activeSubView.length > 0)
                root.activeSubView = "";
            else if (root.outputsExpanded || root.inputsExpanded) {
                root.outputsExpanded = false;
                root.inputsExpanded = false;
            } else {
                root.closeRequested();
            }
        }

        // Evita que los clics dentro de la tarjeta cierren el popup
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
            id: mainLayout
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(Theme.popupPadding * Config.uiScale)
            spacing: Math.round(Theme.spacingMd * Config.uiScale)

            // --- Cabecera común ---
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                Rectangle {
                    visible: root.activeSubView.length > 0
                    implicitWidth: Math.round(26 * Config.uiScale)
                    implicitHeight: Math.round(26 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: backMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.glassBorderSubtle

                    ControlGlyph {
                        anchors.centerIn: parent
                        name: "chevron_left"
                        size: Math.round(12 * Config.uiScale)
                        strokeColor: Theme.textPrimary
                    }

                    MouseArea {
                        id: backMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeSubView = ""
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: {
                        if (root.activeSubView === "wifi")
                            return "Redes Wi-Fi";
                        if (root.activeSubView === "bluetooth")
                            return "Bluetooth";
                        return "Ajustes rápidos";
                    }
                    renderType: Text.NativeRendering
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeTitle * Config.uiScale)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                // Toggle rápido en subvista Wi-Fi / Bluetooth
                Rectangle {
                    visible: root.activeSubView === "wifi" && NetworkService.wifiAvailable
                    implicitHeight: Math.round(24 * Config.uiScale)
                    implicitWidth: Math.round(wifiSubToggleLabel.implicitWidth + Math.round(16 * Config.uiScale))
                    radius: Theme.radiusPill
                    color: NetworkService.wifiEnabled ? Theme.surfaceAccent : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: NetworkService.wifiEnabled ? Theme.surfaceAccent : Theme.glassBorderSubtle

                    Text {
                        id: wifiSubToggleLabel
                        anchors.centerIn: parent
                        text: NetworkService.wifiEnabled ? "Activo" : "Apagado"
                        renderType: Text.NativeRendering
                        color: NetworkService.wifiEnabled ? Theme.textInverse : Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: NetworkService.toggleWifi()
                    }
                }

                Rectangle {
                    visible: root.activeSubView === "bluetooth" && BluetoothService.available
                    implicitHeight: Math.round(24 * Config.uiScale)
                    implicitWidth: Math.round(btSubToggleLabel.implicitWidth + Math.round(16 * Config.uiScale))
                    radius: Theme.radiusPill
                    color: BluetoothService.powered ? Theme.surfaceAccent : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: BluetoothService.powered ? Theme.surfaceAccent : Theme.glassBorderSubtle

                    Text {
                        id: btSubToggleLabel
                        anchors.centerIn: parent
                        text: BluetoothService.powered ? "Activo" : "Apagado"
                        renderType: Text.NativeRendering
                        color: BluetoothService.powered ? Theme.textInverse : Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: BluetoothService.togglePower()
                    }
                }

                // Abrir panel de configuración visual (Fase 5)
                Rectangle {
                    visible: Config.enableSettings
                    implicitWidth: Math.round(26 * Config.uiScale)
                    implicitHeight: Math.round(26 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: settingsBtnMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                    ControlGlyph {
                        anchors.centerIn: parent
                        name: "settings"
                        size: Math.round(13 * Config.uiScale)
                        strokeColor: settingsBtnMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                    }

                    MouseArea {
                        id: settingsBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.closeRequested();
                            root.settingsRequested();
                        }
                    }
                }

                // Refrescar
                Rectangle {
                    implicitWidth: Math.round(26 * Config.uiScale)
                    implicitHeight: Math.round(26 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: refreshMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                    ControlGlyph {
                        anchors.centerIn: parent
                        name: "refresh"
                        size: Math.round(12 * Config.uiScale)
                        strokeColor: refreshMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                    }

                    MouseArea {
                        id: refreshMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.refreshAll()
                    }
                }

                // Cerrar
                Rectangle {
                    implicitWidth: Math.round(26 * Config.uiScale)
                    implicitHeight: Math.round(26 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: closeMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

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

            // =====================================================
            // VISTA PRINCIPAL
            // =====================================================
            ColumnLayout {
                visible: root.activeSubView.length === 0
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                // Bloque de Audio (salida y micrófono + selectores inline)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(audioCol.implicitHeight + Math.round(Theme.spacingMd * Config.uiScale) * 2)
                    radius: Theme.radiusMd
                    color: Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.glassBorderSubtle

                    ColumnLayout {
                        id: audioCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Math.round(Theme.spacingMd * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        // --- Salida de audio ---
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            Rectangle {
                                implicitWidth: Math.round(Theme.controlCenterIconBadgeSize * Config.uiScale)
                                implicitHeight: Math.round(Theme.controlCenterIconBadgeSize * Config.uiScale)
                                radius: Theme.radiusSm
                                color: outMuteMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground
                                border.width: Theme.borderWidth
                                border.color: Theme.glassBorderSubtle

                                ControlGlyph {
                                    anchors.centerIn: parent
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

                                MouseArea {
                                    id: outMuteMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: SystemService.toggleMute()
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Math.round(2 * Config.uiScale)

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                    Text {
                                        text: "Salida"
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        font.weight: Font.Medium
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: SystemService.isMuted
                                            ? "Mute"
                                            : `${String(SystemService.volumePercent).padStart(2, "0")}%`
                                        renderType: Text.NativeRendering
                                        color: SystemService.isMuted ? Theme.textMuted : Theme.textSecondary
                                        font.family: Theme.monoFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    }
                                }

                                ControlSlider {
                                    Layout.fillWidth: true
                                    value: SystemService.volume
                                    muted: SystemService.isMuted
                                    enabled: true
                                    onValueEdited: function(newValue) {
                                        SystemService.setVolume(newValue);
                                    }
                                }
                            }

                            Rectangle {
                                implicitWidth: Math.round(26 * Config.uiScale)
                                implicitHeight: Math.round(26 * Config.uiScale)
                                radius: Theme.radiusSm
                                color: (outExpandMouse.containsMouse || root.outputsExpanded) ? Theme.glassCardHoverBackground : Theme.transparent

                                ControlGlyph {
                                    anchors.centerIn: parent
                                    name: root.outputsExpanded ? "chevron_down" : "chevron_right"
                                    size: Math.round(12 * Config.uiScale)
                                    strokeColor: Theme.textSecondary
                                }

                                MouseArea {
                                    id: outExpandMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.outputsExpanded = !root.outputsExpanded;
                                        if (root.outputsExpanded)
                                            root.inputsExpanded = false;
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.leftMargin: Math.round((Theme.controlCenterIconBadgeSize + Theme.spacingSm) * Config.uiScale)
                            visible: !root.outputsExpanded
                            text: SystemService.audioSinkLabel
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            elide: Text.ElideRight
                        }

                        // Selector desplegable inline de salidas
                        ColumnLayout {
                            visible: root.outputsExpanded
                            Layout.fillWidth: true
                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                            Repeater {
                                model: SystemService.outputDevices

                                Rectangle {
                                    id: outDevRow
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: Math.round(32 * Config.uiScale)
                                    radius: Theme.radiusSm
                                    color: outDevRow.modelData.isDefault
                                        ? Theme.glassCardActiveBackground
                                        : (outDevMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground)
                                    border.width: Theme.borderWidth
                                    border.color: outDevRow.modelData.isDefault ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                        anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                        Text {
                                            Layout.fillWidth: true
                                            text: outDevRow.modelData.label
                                            renderType: Text.NativeRendering
                                            color: outDevRow.modelData.isDefault ? Theme.textPrimary : Theme.textSecondary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            font.weight: outDevRow.modelData.isDefault ? Font.DemiBold : Font.Normal
                                            elide: Text.ElideRight
                                        }

                                        ControlGlyph {
                                            visible: outDevRow.modelData.isDefault
                                            name: "check"
                                            size: Math.round(12 * Config.uiScale)
                                            strokeColor: Theme.textPrimary
                                        }
                                    }

                                    MouseArea {
                                        id: outDevMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            SystemService.setDefaultOutput(outDevRow.modelData.node);
                                            root.outputsExpanded = false;
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: SystemService.outputDevices.length === 0
                                text: "No se encontraron salidas de audio."
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Theme.borderWidth
                            color: Theme.divider
                            Layout.topMargin: Math.round(2 * Config.uiScale)
                            Layout.bottomMargin: Math.round(2 * Config.uiScale)
                        }

                        // --- Micrófono ---
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            Rectangle {
                                implicitWidth: Math.round(Theme.controlCenterIconBadgeSize * Config.uiScale)
                                implicitHeight: Math.round(Theme.controlCenterIconBadgeSize * Config.uiScale)
                                radius: Theme.radiusSm
                                color: micMuteMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground
                                border.width: Theme.borderWidth
                                border.color: Theme.glassBorderSubtle

                                ControlGlyph {
                                    anchors.centerIn: parent
                                    name: SystemService.isMicMuted ? "mic_muted" : "mic"
                                    size: Math.round(Theme.iconSize * Config.uiScale)
                                    strokeColor: SystemService.isMicMuted ? Theme.textMuted : Theme.textPrimary
                                }

                                MouseArea {
                                    id: micMuteMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: SystemService.toggleMicMute()
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Math.round(2 * Config.uiScale)

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                    Text {
                                        text: "Micrófono"
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        font.weight: Font.Medium
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: SystemService.isMicMuted
                                            ? "Mute"
                                            : `${String(SystemService.micVolumePercent).padStart(2, "0")}%`
                                        renderType: Text.NativeRendering
                                        color: SystemService.isMicMuted ? Theme.textMuted : Theme.textSecondary
                                        font.family: Theme.monoFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    }
                                }

                                ControlSlider {
                                    Layout.fillWidth: true
                                    value: SystemService.micVolume
                                    muted: SystemService.isMicMuted
                                    enabled: true
                                    onValueEdited: function(newValue) {
                                        SystemService.setMicVolume(newValue);
                                    }
                                }
                            }

                            Rectangle {
                                implicitWidth: Math.round(26 * Config.uiScale)
                                implicitHeight: Math.round(26 * Config.uiScale)
                                radius: Theme.radiusSm
                                color: (inExpandMouse.containsMouse || root.inputsExpanded) ? Theme.glassCardHoverBackground : Theme.transparent

                                ControlGlyph {
                                    anchors.centerIn: parent
                                    name: root.inputsExpanded ? "chevron_down" : "chevron_right"
                                    size: Math.round(12 * Config.uiScale)
                                    strokeColor: Theme.textSecondary
                                }

                                MouseArea {
                                    id: inExpandMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.inputsExpanded = !root.inputsExpanded;
                                        if (root.inputsExpanded)
                                            root.outputsExpanded = false;
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.leftMargin: Math.round((Theme.controlCenterIconBadgeSize + Theme.spacingSm) * Config.uiScale)
                            visible: !root.inputsExpanded
                            text: SystemService.audioSourceLabel
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            elide: Text.ElideRight
                        }

                        // Selector desplegable inline de entradas
                        ColumnLayout {
                            visible: root.inputsExpanded
                            Layout.fillWidth: true
                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                            Repeater {
                                model: SystemService.inputDevices

                                Rectangle {
                                    id: inDevRow
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: Math.round(32 * Config.uiScale)
                                    radius: Theme.radiusSm
                                    color: inDevRow.modelData.isDefault
                                        ? Theme.glassCardActiveBackground
                                        : (inDevMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground)
                                    border.width: Theme.borderWidth
                                    border.color: inDevRow.modelData.isDefault ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                        anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                        Text {
                                            Layout.fillWidth: true
                                            text: inDevRow.modelData.label
                                            renderType: Text.NativeRendering
                                            color: inDevRow.modelData.isDefault ? Theme.textPrimary : Theme.textSecondary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            font.weight: inDevRow.modelData.isDefault ? Font.DemiBold : Font.Normal
                                            elide: Text.ElideRight
                                        }

                                        ControlGlyph {
                                            visible: inDevRow.modelData.isDefault
                                            name: "check"
                                            size: Math.round(12 * Config.uiScale)
                                            strokeColor: Theme.textPrimary
                                        }
                                    }

                                    MouseArea {
                                        id: inDevMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            SystemService.setDefaultInput(inDevRow.modelData.node);
                                            root.inputsExpanded = false;
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: SystemService.inputDevices.length === 0
                                text: "No se encontraron entradas de audio."
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            }
                        }
                    }
                }

                // Cuadrícula de toggles rápidos
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: Math.round(Theme.spacingSm * Config.uiScale)
                    columnSpacing: Math.round(Theme.spacingSm * Config.uiScale)

                    // --- Wi-Fi ---
                    Rectangle {
                        id: wifiTile
                        readonly property bool isOn: NetworkService.wifiAvailable ? NetworkService.wifiEnabled : NetworkService.connected
                        readonly property bool canInteract: NetworkService.available && NetworkService.wifiAvailable
                        Layout.fillWidth: true
                        implicitHeight: Math.round(Theme.controlCenterToggleHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        opacity: NetworkService.available ? 1.0 : Theme.mutedOpacity
                        color: wifiTile.isOn ? Theme.surfaceAccent : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: wifiTile.isOn ? Theme.surfaceAccent : Theme.glassBorderSubtle

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                    anchors.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ControlGlyph {
                                        name: {
                                            if (NetworkService.connectionType === "ethernet")
                                                return "ethernet";
                                            return NetworkService.wifiEnabled ? "wifi" : "wifi_off";
                                        }
                                        size: Math.round(Theme.iconSize * Config.uiScale)
                                        strokeColor: wifiTile.isOn ? Theme.textInverse : Theme.textPrimary
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: NetworkService.connectionType === "ethernet" ? "Red" : "Wi-Fi"
                                            renderType: Text.NativeRendering
                                            color: wifiTile.isOn ? Theme.textInverse : Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: NetworkService.statusSummary
                                            renderType: Text.NativeRendering
                                            color: wifiTile.isOn ? Theme.textInverse : Theme.textMuted
                                            opacity: wifiTile.isOn ? 0.78 : 1.0
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: wifiTile.canInteract
                                    hoverEnabled: enabled
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: NetworkService.toggleWifi()
                                }
                            }

                            Rectangle {
                                visible: NetworkService.wifiAvailable
                                Layout.fillHeight: true
                                Layout.topMargin: Math.round(10 * Config.uiScale)
                                Layout.bottomMargin: Math.round(10 * Config.uiScale)
                                implicitWidth: Theme.borderWidth
                                color: wifiTile.isOn ? Theme.textInverse : Theme.divider
                                opacity: wifiTile.isOn ? 0.2 : 1.0
                            }

                            Rectangle {
                                visible: NetworkService.wifiAvailable
                                Layout.fillHeight: true
                                implicitWidth: Math.round(28 * Config.uiScale)
                                radius: Theme.radiusMd
                                color: wifiArrowMouse.containsMouse
                                    ? (wifiTile.isOn ? Theme.accentHoverOverlay : Theme.surfaceHover)
                                    : Theme.transparent

                                ControlGlyph {
                                    anchors.centerIn: parent
                                    name: "chevron_right"
                                    size: Math.round(11 * Config.uiScale)
                                    strokeColor: wifiTile.isOn ? Theme.textInverse : Theme.textSecondary
                                }

                                MouseArea {
                                    id: wifiArrowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.openSubView("wifi")
                                }
                            }
                        }
                    }

                    // --- Bluetooth ---
                    Rectangle {
                        id: btTile
                        readonly property bool isOn: BluetoothService.powered
                        Layout.fillWidth: true
                        implicitHeight: Math.round(Theme.controlCenterToggleHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        opacity: BluetoothService.available ? 1.0 : Theme.mutedOpacity
                        color: btTile.isOn ? Theme.surfaceAccent : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: btTile.isOn ? Theme.surfaceAccent : Theme.glassBorderSubtle

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                    anchors.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ControlGlyph {
                                        name: "bluetooth"
                                        size: Math.round(Theme.iconSize * Config.uiScale)
                                        strokeColor: btTile.isOn ? Theme.textInverse : Theme.textPrimary
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Bluetooth"
                                            renderType: Text.NativeRendering
                                            color: btTile.isOn ? Theme.textInverse : Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: BluetoothService.statusSummary
                                            renderType: Text.NativeRendering
                                            color: btTile.isOn ? Theme.textInverse : Theme.textMuted
                                            opacity: btTile.isOn ? 0.78 : 1.0
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: BluetoothService.available
                                    hoverEnabled: enabled
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: BluetoothService.togglePower()
                                }
                            }

                            Rectangle {
                                visible: BluetoothService.available
                                Layout.fillHeight: true
                                Layout.topMargin: Math.round(10 * Config.uiScale)
                                Layout.bottomMargin: Math.round(10 * Config.uiScale)
                                implicitWidth: Theme.borderWidth
                                color: btTile.isOn ? Theme.textInverse : Theme.divider
                                opacity: btTile.isOn ? 0.2 : 1.0
                            }

                            Rectangle {
                                visible: BluetoothService.available
                                Layout.fillHeight: true
                                implicitWidth: Math.round(28 * Config.uiScale)
                                radius: Theme.radiusMd
                                color: btArrowMouse.containsMouse
                                    ? (btTile.isOn ? Theme.accentHoverOverlay : Theme.surfaceHover)
                                    : Theme.transparent

                                ControlGlyph {
                                    anchors.centerIn: parent
                                    name: "chevron_right"
                                    size: Math.round(11 * Config.uiScale)
                                    strokeColor: btTile.isOn ? Theme.textInverse : Theme.textSecondary
                                }

                                MouseArea {
                                    id: btArrowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.openSubView("bluetooth")
                                }
                            }
                        }
                    }

                    // --- Perfil de energía ---
                    Rectangle {
                        id: powerTile
                        readonly property bool isPerf: ControlService.activePowerProfile === "performance"
                        Layout.fillWidth: true
                        implicitHeight: Math.round(Theme.controlCenterToggleHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        opacity: ControlService.powerProfilesAvailable ? 1.0 : Theme.mutedOpacity
                        color: powerTile.isPerf
                            ? Theme.surfaceAccent
                            : (powerTileMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                        border.width: Theme.borderWidth
                        border.color: powerTile.isPerf ? Theme.surfaceAccent : (powerTileMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle)

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            ControlGlyph {
                                name: "power_profile"
                                size: Math.round(Theme.iconSize * Config.uiScale)
                                strokeColor: powerTile.isPerf ? Theme.textInverse : Theme.textPrimary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: "Energía"
                                    renderType: Text.NativeRendering
                                    color: powerTile.isPerf ? Theme.textInverse : Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: ControlService.activePowerProfileLabel
                                    renderType: Text.NativeRendering
                                    color: powerTile.isPerf ? Theme.textInverse : Theme.textMuted
                                    opacity: powerTile.isPerf ? 0.78 : 1.0
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: powerTileMouse
                            anchors.fill: parent
                            enabled: ControlService.powerProfilesAvailable
                            hoverEnabled: enabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: ControlService.cyclePowerProfile()
                        }
                    }

                    // --- Luz nocturna (KDE KWin) ---
                    Rectangle {
                        id: nightTile
                        readonly property bool isOn: ControlService.nightLightEnabled
                        Layout.fillWidth: true
                        implicitHeight: Math.round(Theme.controlCenterToggleHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        opacity: ControlService.nightLightAvailable ? 1.0 : Theme.mutedOpacity
                        color: nightTile.isOn
                            ? Theme.surfaceAccent
                            : (nightTileMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                        border.width: Theme.borderWidth
                        border.color: nightTile.isOn ? Theme.surfaceAccent : (nightTileMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle)

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            ControlGlyph {
                                name: "nightlight"
                                size: Math.round(Theme.iconSize * Config.uiScale)
                                strokeColor: nightTile.isOn ? Theme.textInverse : Theme.textPrimary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: "Luz nocturna"
                                    renderType: Text.NativeRendering
                                    color: nightTile.isOn ? Theme.textInverse : Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: !ControlService.nightLightAvailable
                                        ? "No disponible"
                                        : (nightTile.isOn ? "Activa" : "Apagada")
                                    renderType: Text.NativeRendering
                                    color: nightTile.isOn ? Theme.textInverse : Theme.textMuted
                                    opacity: nightTile.isOn ? 0.78 : 1.0
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: nightTileMouse
                            anchors.fill: parent
                            enabled: ControlService.nightLightAvailable
                            hoverEnabled: enabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: ControlService.toggleNightLight()
                        }
                    }

                    // --- Mantener despierto (systemd-inhibit) ---
                    Rectangle {
                        id: awakeTile
                        readonly property bool isOn: ControlService.keepAwake
                        Layout.fillWidth: true
                        Layout.columnSpan: Config.enableNotifications ? 1 : 2
                        implicitHeight: Math.round(Theme.controlCenterToggleHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        color: awakeTile.isOn
                            ? Theme.surfaceAccent
                            : (awakeTileMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                        border.width: Theme.borderWidth
                        border.color: awakeTile.isOn ? Theme.surfaceAccent : (awakeTileMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle)

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            ControlGlyph {
                                name: "awake"
                                size: Math.round(Theme.iconSize * Config.uiScale)
                                strokeColor: awakeTile.isOn ? Theme.textInverse : Theme.textPrimary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: "Despierto"
                                    renderType: Text.NativeRendering
                                    color: awakeTile.isOn ? Theme.textInverse : Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: awakeTile.isOn ? "Activo" : "Normal"
                                    renderType: Text.NativeRendering
                                    color: awakeTile.isOn ? Theme.textInverse : Theme.textMuted
                                    opacity: awakeTile.isOn ? 0.78 : 1.0
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: awakeTileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ControlService.toggleKeepAwake()
                        }
                    }

                    // --- No molestar (silencia popups de notificaciones) ---
                    Rectangle {
                        id: dndTile
                        visible: Config.enableNotifications
                        readonly property bool isOn: Config.doNotDisturb
                        Layout.fillWidth: true
                        implicitHeight: Math.round(Theme.controlCenterToggleHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        color: dndTile.isOn
                            ? Theme.surfaceAccent
                            : (dndTileMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                        border.width: Theme.borderWidth
                        border.color: dndTile.isOn ? Theme.surfaceAccent : (dndTileMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle)

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            ControlGlyph {
                                name: dndTile.isOn ? "bell_off" : "bell"
                                size: Math.round(Theme.iconSize * Config.uiScale)
                                strokeColor: dndTile.isOn ? Theme.textInverse : Theme.textPrimary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: "No molestar"
                                    renderType: Text.NativeRendering
                                    color: dndTile.isOn ? Theme.textInverse : Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: dndTile.isOn ? "Silenciadas" : "Avisos activos"
                                    renderType: Text.NativeRendering
                                    color: dndTile.isOn ? Theme.textInverse : Theme.textMuted
                                    opacity: dndTile.isOn ? 0.78 : 1.0
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: dndTileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Config.toggleDoNotDisturb()
                        }
                    }

                    // --- Toggle rápido: Vista del Launcher (Cuadrícula / Lista) ---
                    Rectangle {
                        id: launcherLayoutTile
                        visible: Config.enableLauncher
                        Layout.fillWidth: true
                        Layout.columnSpan: 2
                        implicitHeight: Math.round(Theme.controlCenterRowHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        color: launcherLayoutMouse.containsMouse
                            ? Theme.glassCardHoverBackground
                            : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: launcherLayoutMouse.containsMouse
                            ? Theme.glassBorderStrong
                            : Theme.glassBorderSubtle

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            ControlGlyph {
                                name: Config.launcherLayout === "grid" ? "grid" : "list"
                                size: Math.round(Theme.iconSize * Config.uiScale)
                                strokeColor: launcherLayoutMouse.containsMouse ? Theme.surfaceAccent : Theme.textPrimary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "Launcher"
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                implicitHeight: Math.round(22 * Config.uiScale)
                                implicitWidth: Math.round(launcherLayoutBadgeText.implicitWidth + Math.round(14 * Config.uiScale))
                                radius: Theme.radiusPill
                                color: Theme.accentSubtle
                                border.width: Theme.borderWidth
                                border.color: Theme.accentBorder

                                Text {
                                    id: launcherLayoutBadgeText
                                    anchors.centerIn: parent
                                    text: Config.launcherLayout === "grid" ? "Cuadrícula" : "Lista"
                                    renderType: Text.NativeRendering
                                    color: Theme.surfaceAccent
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        MouseArea {
                            id: launcherLayoutMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Config.toggleLauncherLayout()
                        }
                    }

                    // --- Botón rápido: Selector de Fondos ---
                    Rectangle {
                        id: wallpaperTile
                        visible: Config.enableWallpaperPicker && Config.enableLauncher
                        Layout.fillWidth: true
                        Layout.columnSpan: 2
                        implicitHeight: Math.round(Theme.controlCenterRowHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        color: wallpaperTileMouse.containsMouse
                            ? Theme.glassCardHoverBackground
                            : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: wallpaperTileMouse.containsMouse
                            ? Theme.glassBorderStrong
                            : Theme.glassBorderSubtle

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            ControlGlyph {
                                name: "wallpaper"
                                size: Math.round(Theme.iconSize * Config.uiScale)
                                strokeColor: Theme.textPrimary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "Fondos"
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                text: WallpaperThemeService.sourceTypeLabel !== "Sin detectar"
                                    ? WallpaperThemeService.sourceTypeLabel
                                    : "Explorar"
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            }

                            ControlGlyph {
                                name: "chevron_right"
                                size: Math.round(11 * Config.uiScale)
                                strokeColor: Theme.textSecondary
                            }
                        }

                        MouseArea {
                            id: wallpaperTileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.closeRequested();
                                root.wallpaperPickerRequested();
                            }
                        }
                    }
                }
            }

            // =====================================================
            // SUBVISTA WI-FI
            // =====================================================
            ColumnLayout {
                visible: root.activeSubView === "wifi"
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                Text {
                    visible: NetworkService.lastError.length > 0
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: NetworkService.lastError
                    renderType: Text.NativeRendering
                    color: Theme.danger
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                ListView {
                    id: wifiList
                    Layout.fillWidth: true
                    implicitHeight: Math.round(Math.min(
                        Math.max(Math.round(92 * Config.uiScale), contentHeight),
                        Math.round(Theme.controlCenterListMaxHeight * Config.uiScale)
                    ))
                    clip: true
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)
                    boundsBehavior: Flickable.StopAtBounds
                    model: NetworkService.wifiEnabled ? NetworkService.networks : []

                    delegate: Rectangle {
                        id: wifiRow
                        required property var modelData
                        readonly property bool isConnecting: NetworkService.connectingSsid === wifiRow.modelData.ssid
                        width: wifiList.width
                        height: Math.round(Theme.controlCenterRowHeight * Config.uiScale)
                        radius: Theme.radiusSm
                        color: wifiRow.modelData.inUse
                            ? Theme.glassCardActiveBackground
                            : (wifiRowMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                        border.width: Theme.borderWidth
                        border.color: wifiRow.modelData.inUse ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            ControlGlyph {
                                name: "wifi"
                                size: Math.round(Theme.iconSize * Config.uiScale)
                                strokeColor: wifiRow.modelData.inUse ? Theme.textPrimary : Theme.textSecondary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: wifiRow.modelData.ssid
                                    renderType: Text.NativeRendering
                                    color: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: wifiRow.modelData.inUse ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: {
                                        if (wifiRow.isConnecting)
                                            return "Conectando...";
                                        if (wifiRow.modelData.inUse)
                                            return `Conectada · ${wifiRow.modelData.signal}%`;
                                        return `${wifiRow.modelData.signal}%${wifiRow.modelData.secured ? " · Segura" : ""}`;
                                    }
                                    renderType: Text.NativeRendering
                                    color: wifiRow.modelData.inUse ? Theme.textSecondary : Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                }
                            }

                            ControlGlyph {
                                visible: wifiRow.modelData.secured && !wifiRow.modelData.inUse
                                name: "lock"
                                size: Math.round(11 * Config.uiScale)
                                strokeColor: Theme.textMuted
                            }

                            ControlGlyph {
                                visible: wifiRow.modelData.inUse
                                name: "check"
                                size: Math.round(12 * Config.uiScale)
                                strokeColor: Theme.textPrimary
                            }
                        }

                        MouseArea {
                            id: wifiRowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wifiRow.modelData.inUse)
                                    NetworkService.disconnectWifi();
                                else
                                    NetworkService.connectWifi(wifiRow.modelData.ssid);
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !NetworkService.wifiEnabled || NetworkService.networks.length === 0
                        horizontalAlignment: Text.AlignHCenter
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        text: {
                            if (!NetworkService.wifiEnabled)
                                return "El Wi-Fi está apagado.";
                            if (NetworkService.scanning)
                                return "Buscando redes cercanas...";
                            return "No se encontraron redes Wi-Fi.";
                        }
                    }
                }
            }

            // =====================================================
            // SUBVISTA BLUETOOTH
            // =====================================================
            ColumnLayout {
                visible: root.activeSubView === "bluetooth"
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                Text {
                    visible: BluetoothService.lastError.length > 0
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: BluetoothService.lastError
                    renderType: Text.NativeRendering
                    color: Theme.danger
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                ListView {
                    id: btList
                    Layout.fillWidth: true
                    implicitHeight: Math.round(Math.min(
                        Math.max(Math.round(92 * Config.uiScale), contentHeight),
                        Math.round(Theme.controlCenterListMaxHeight * Config.uiScale)
                    ))
                    clip: true
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)
                    boundsBehavior: Flickable.StopAtBounds
                    model: BluetoothService.pairedDevices

                    delegate: Rectangle {
                        id: btRow
                        required property var modelData
                        readonly property bool isWorking: BluetoothService.busyMac === btRow.modelData.mac
                        width: btList.width
                        height: Math.round(Theme.controlCenterRowHeight * Config.uiScale)
                        radius: Theme.radiusSm
                        color: btRow.modelData.connected
                            ? Theme.glassCardActiveBackground
                            : (btRowMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                        border.width: Theme.borderWidth
                        border.color: btRow.modelData.connected ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            ControlGlyph {
                                name: "bluetooth"
                                size: Math.round(Theme.iconSize * Config.uiScale)
                                strokeColor: btRow.modelData.connected ? Theme.textPrimary : Theme.textSecondary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: btRow.modelData.name
                                    renderType: Text.NativeRendering
                                    color: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: btRow.modelData.connected ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: {
                                        if (btRow.isWorking)
                                            return btRow.modelData.connected ? "Desconectando..." : "Conectando...";
                                        if (btRow.modelData.connected)
                                            return "Conectado";
                                        return BluetoothService.powered ? "Emparejado" : "Adaptador apagado";
                                    }
                                    renderType: Text.NativeRendering
                                    color: btRow.modelData.connected ? Theme.textSecondary : Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                }
                            }

                            Text {
                                visible: BluetoothService.powered && !btRow.isWorking
                                text: btRow.modelData.connected ? "Desconectar" : "Conectar"
                                renderType: Text.NativeRendering
                                color: btRow.modelData.connected ? Theme.textPrimary : Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: btRowMouse
                            anchors.fill: parent
                            enabled: BluetoothService.powered && !BluetoothService.busy
                            hoverEnabled: enabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: BluetoothService.toggleDevice(btRow.modelData.mac, btRow.modelData.connected)
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: BluetoothService.pairedDevices.length === 0
                        horizontalAlignment: Text.AlignHCenter
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        text: BluetoothService.available
                            ? "No hay dispositivos emparejados."
                            : "No se detectó adaptador Bluetooth."
                    }
                }
            }
        }
    }
}
