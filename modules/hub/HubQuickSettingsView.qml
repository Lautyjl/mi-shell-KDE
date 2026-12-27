import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"
import "../../theme"
import "../bar"
import "../controlcenter"

Item {
    id: root

    property bool hubOpen: false
    // "" (principal) | "wifi" | "bluetooth"
    property string activeSubView: ""
    // "" | "power" | "nightlight" (paneles inline debajo de la grilla 2×3)
    property string inlinePanel: ""
    property bool outputsExpanded: false
    property bool inputsExpanded: false

    readonly property bool audioDrawerOpen: root.outputsExpanded || root.inputsExpanded

    signal closeRequested()
    signal wallpaperPickerRequested()

    function handleEscape() {
        if (root.activeSubView.length > 0) {
            root.activeSubView = "";
            return true;
        }
        if (root.audioDrawerOpen) {
            root.outputsExpanded = false;
            root.inputsExpanded = false;
            return true;
        }
        if (root.inlinePanel.length > 0) {
            root.inlinePanel = "";
            return true;
        }
        return false;
    }

    function openSubView(viewName) {
        root.outputsExpanded = false;
        root.inputsExpanded = false;
        root.inlinePanel = "";
        root.activeSubView = viewName;
        if (viewName === "wifi")
            NetworkService.refreshNetworks(false);
        else if (viewName === "bluetooth")
            BluetoothService.refresh();
    }

    function toggleInlinePanel(panelName) {
        root.outputsExpanded = false;
        root.inputsExpanded = false;
        root.inlinePanel = (root.inlinePanel === panelName) ? "" : panelName;
        if (root.inlinePanel.length > 0)
            ControlService.refresh();
    }

    function toggleOutputsDrawer() {
        root.inlinePanel = "";
        root.outputsExpanded = !root.outputsExpanded;
        if (root.outputsExpanded)
            root.inputsExpanded = false;
    }

    function toggleInputsDrawer() {
        root.inlinePanel = "";
        root.inputsExpanded = !root.inputsExpanded;
        if (root.inputsExpanded)
            root.outputsExpanded = false;
    }

    function refreshAll() {
        NetworkService.refresh();
        BluetoothService.refresh();
        ControlService.refresh();
        if (root.activeSubView === "wifi")
            NetworkService.refreshNetworks(true);
    }

    Timer {
        id: deferredRefreshTimer
        interval: 90
        repeat: false
        onTriggered: {
            if (!root.hubOpen)
                return;
            NetworkService.refresh();
            BluetoothService.refresh();
            ControlService.refresh();
        }
    }

    Component.onCompleted: {
        deferredRefreshTimer.restart();
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Math.round(Theme.spacingMd * Config.uiScale)

        // Cabecera fija
        RowLayout {
            readonly property int hdrH: Math.round(Theme.hubHeaderHeight * Config.uiScale)
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.minimumWidth: 0
            Layout.preferredHeight: hdrH
            Layout.maximumHeight: hdrH
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            Rectangle {
                visible: root.activeSubView.length > 0
                readonly property int backS: Math.round(30 * Config.uiScale)
                Layout.fillHeight: false
                Layout.preferredWidth: backS
                Layout.preferredHeight: backS
                Layout.maximumHeight: backS
                implicitWidth: backS
                implicitHeight: backS
                radius: Math.round(height / 2)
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

            Rectangle {
                visible: root.activeSubView.length === 0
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

                IconGlyph {
                    anchors.centerIn: parent
                    name: "sliders"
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
                    font.pixelSize: Math.round((Theme.fontSizeTitle + 2) * Config.uiScale)
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: {
                        if (root.activeSubView === "wifi")
                            return NetworkService.statusSummary;
                        if (root.activeSubView === "bluetooth")
                            return BluetoothService.statusSummary;
                        return "Audio, conectividad, tiling y OBS Studio";
                    }
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    elide: Text.ElideRight
                }
            }

            // Toggle rápido en subvista Wi-Fi
            Rectangle {
                visible: root.activeSubView === "wifi" && NetworkService.wifiAvailable
                readonly property int togH: Math.round(26 * Config.uiScale)
                Layout.fillHeight: false
                Layout.preferredHeight: togH
                Layout.maximumHeight: togH
                Layout.preferredWidth: Math.round(wifiSubLabel.implicitWidth + Math.round(20 * Config.uiScale))
                implicitHeight: togH
                implicitWidth: Layout.preferredWidth
                radius: Math.round(height / 2)
                color: NetworkService.wifiEnabled ? Theme.surfaceAccent : Theme.glassCardBackground
                border.width: Theme.borderWidth
                border.color: NetworkService.wifiEnabled ? Theme.surfaceAccent : Theme.glassBorderSubtle

                Text {
                    id: wifiSubLabel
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

            // Toggle rápido en subvista Bluetooth
            Rectangle {
                visible: root.activeSubView === "bluetooth" && BluetoothService.available
                readonly property int togH: Math.round(26 * Config.uiScale)
                Layout.fillHeight: false
                Layout.preferredHeight: togH
                Layout.maximumHeight: togH
                Layout.preferredWidth: Math.round(btSubLabel.implicitWidth + Math.round(20 * Config.uiScale))
                implicitHeight: togH
                implicitWidth: Layout.preferredWidth
                radius: Math.round(height / 2)
                color: BluetoothService.powered ? Theme.surfaceAccent : Theme.glassCardBackground
                border.width: Theme.borderWidth
                border.color: BluetoothService.powered ? Theme.surfaceAccent : Theme.glassBorderSubtle

                Text {
                    id: btSubLabel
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

            // Refrescar
            Rectangle {
                readonly property int refS: Math.round(30 * Config.uiScale)
                Layout.fillHeight: false
                Layout.preferredWidth: refS
                Layout.preferredHeight: refS
                Layout.maximumHeight: refS
                implicitWidth: refS
                implicitHeight: refS
                radius: Math.round(height / 2)
                color: refreshMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                border.width: Theme.borderWidth
                border.color: Theme.glassBorderSubtle

                ControlGlyph {
                    anchors.centerIn: parent
                    name: "refresh"
                    size: Math.round(13 * Config.uiScale)
                    strokeColor: refreshMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                }

                MouseArea {
                    id: refreshMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.refreshAll()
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

        // =====================================================================
        // VISTA PRINCIPAL: Flujo vertical de ancho completo (~750 px)
        // =====================================================================
        Flickable {
            id: mainFlick
            visible: root.activeSubView.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 0
            clip: true
            contentWidth: width
            contentHeight: mainColumn.implicitHeight
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: mainColumn
                width: mainFlick.width
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                // -------------------------------------------------------------
                // 1. FILA SUPERIOR — Audio 50/50 (Salida + Micrófono iguales)
                // -------------------------------------------------------------
                RowLayout {
                    id: audioRow
                    readonly property int audioPad: Math.round(Theme.hubAudioCardPadding * Config.uiScale)
                    readonly property int cardH: Math.round(
                        Math.max(outCardCol.implicitHeight, inCardCol.implicitHeight)
                        + audioPad * 2
                    )
                    readonly property int hdrRowH: Math.round(Theme.hubAudioHeaderHeight * Config.uiScale)
                    readonly property int sliderRowH: Math.round(Theme.controlCenterSliderHitHeight * Config.uiScale)
                    readonly property int valBadgeW: Math.round(Theme.hubValueBadgeWidth * Config.uiScale)
                    readonly property int chevS: Math.round(26 * Config.uiScale)

                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    spacing: Math.round(Theme.spacingMd * Config.uiScale)

                    // Tarjeta izquierda: Salida
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.minimumWidth: 0
                        Layout.fillHeight: false
                        Layout.preferredHeight: audioRow.cardH
                        Layout.maximumHeight: audioRow.cardH
                        implicitHeight: audioRow.cardH
                        radius: Theme.radiusMd
                        color: Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: root.outputsExpanded ? Theme.hubAccentPillBorder : Theme.glassBorderSubtle
                        clip: true

                        ColumnLayout {
                            id: outCardCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: audioRow.audioPad
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            // Fila superior: mute + etiqueta + % + chevron
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.minimumWidth: 0
                                Layout.preferredHeight: audioRow.hdrRowH
                                Layout.maximumHeight: audioRow.hdrRowH
                                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                Rectangle {
                                    Layout.fillHeight: false
                                    Layout.preferredWidth: audioRow.hdrRowH
                                    Layout.preferredHeight: audioRow.hdrRowH
                                    Layout.maximumHeight: audioRow.hdrRowH
                                    implicitWidth: audioRow.hdrRowH
                                    implicitHeight: audioRow.hdrRowH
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

                                Text {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: "Salida"
                                    renderType: Text.NativeRendering
                                    color: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: false
                                    Layout.preferredWidth: audioRow.valBadgeW
                                    horizontalAlignment: Text.AlignRight
                                    text: SystemService.isMuted
                                        ? "Mute"
                                        : `${String(SystemService.volumePercent).padStart(2, "0")}%`
                                    renderType: Text.NativeRendering
                                    color: SystemService.isMuted ? Theme.textMuted : Theme.surfaceAccent
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }

                                Rectangle {
                                    Layout.fillHeight: false
                                    Layout.preferredWidth: audioRow.chevS
                                    Layout.preferredHeight: audioRow.chevS
                                    Layout.maximumHeight: audioRow.chevS
                                    implicitWidth: audioRow.chevS
                                    implicitHeight: audioRow.chevS
                                    radius: Theme.radiusSm
                                    color: (outExpandMouse.containsMouse || root.outputsExpanded)
                                        ? Theme.glassCardHoverBackground
                                        : Theme.transparent
                                    border.width: root.outputsExpanded ? Theme.borderWidth : 0
                                    border.color: Theme.hubAccentPillBorder

                                    ControlGlyph {
                                        anchors.centerIn: parent
                                        name: root.outputsExpanded ? "chevron_down" : "chevron_right"
                                        size: Math.round(12 * Config.uiScale)
                                        strokeColor: root.outputsExpanded ? Theme.surfaceAccent : Theme.textSecondary
                                    }

                                    MouseArea {
                                        id: outExpandMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleOutputsDrawer()
                                    }
                                }
                            }

                            // Slider ancho 100%
                            ControlSlider {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.fillHeight: false
                                Layout.preferredHeight: audioRow.sliderRowH
                                Layout.maximumHeight: audioRow.sliderRowH
                                value: SystemService.volume
                                muted: SystemService.isMuted
                                enabled: true
                                onValueEdited: function(newValue) {
                                    SystemService.setVolume(newValue);
                                }
                            }

                            // Nombre completo del dispositivo con elipsis limpia
                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: SystemService.audioSinkLabel
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                elide: Text.ElideRight
                            }
                        }
                    }

                    // Tarjeta derecha: Micrófono
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.minimumWidth: 0
                        Layout.fillHeight: false
                        Layout.preferredHeight: audioRow.cardH
                        Layout.maximumHeight: audioRow.cardH
                        implicitHeight: audioRow.cardH
                        radius: Theme.radiusMd
                        color: Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: root.inputsExpanded ? Theme.hubAccentPillBorder : Theme.glassBorderSubtle
                        clip: true

                        ColumnLayout {
                            id: inCardCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: audioRow.audioPad
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            // Fila superior: mute + etiqueta + % + chevron
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.minimumWidth: 0
                                Layout.preferredHeight: audioRow.hdrRowH
                                Layout.maximumHeight: audioRow.hdrRowH
                                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                Rectangle {
                                    Layout.fillHeight: false
                                    Layout.preferredWidth: audioRow.hdrRowH
                                    Layout.preferredHeight: audioRow.hdrRowH
                                    Layout.maximumHeight: audioRow.hdrRowH
                                    implicitWidth: audioRow.hdrRowH
                                    implicitHeight: audioRow.hdrRowH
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

                                Text {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: "Micrófono"
                                    renderType: Text.NativeRendering
                                    color: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: false
                                    Layout.preferredWidth: audioRow.valBadgeW
                                    horizontalAlignment: Text.AlignRight
                                    text: SystemService.isMicMuted
                                        ? "Mute"
                                        : `${String(SystemService.micVolumePercent).padStart(2, "0")}%`
                                    renderType: Text.NativeRendering
                                    color: SystemService.isMicMuted ? Theme.textMuted : Theme.surfaceAccent
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }

                                Rectangle {
                                    Layout.fillHeight: false
                                    Layout.preferredWidth: audioRow.chevS
                                    Layout.preferredHeight: audioRow.chevS
                                    Layout.maximumHeight: audioRow.chevS
                                    implicitWidth: audioRow.chevS
                                    implicitHeight: audioRow.chevS
                                    radius: Theme.radiusSm
                                    color: (inExpandMouse.containsMouse || root.inputsExpanded)
                                        ? Theme.glassCardHoverBackground
                                        : Theme.transparent
                                    border.width: root.inputsExpanded ? Theme.borderWidth : 0
                                    border.color: Theme.hubAccentPillBorder

                                    ControlGlyph {
                                        anchors.centerIn: parent
                                        name: root.inputsExpanded ? "chevron_down" : "chevron_right"
                                        size: Math.round(12 * Config.uiScale)
                                        strokeColor: root.inputsExpanded ? Theme.surfaceAccent : Theme.textSecondary
                                    }

                                    MouseArea {
                                        id: inExpandMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleInputsDrawer()
                                    }
                                }
                            }

                            // Slider ancho 100%
                            ControlSlider {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.fillHeight: false
                                Layout.preferredHeight: audioRow.sliderRowH
                                Layout.maximumHeight: audioRow.sliderRowH
                                value: SystemService.micVolume
                                muted: SystemService.isMicMuted
                                enabled: true
                                onValueEdited: function(newValue) {
                                    SystemService.setMicVolume(newValue);
                                }
                            }

                            // Nombre completo del dispositivo con elipsis limpia
                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: SystemService.audioSourceLabel
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                // Selector desplegable de dispositivos de audio (ancho completo, sin deformar tarjetas)
                Rectangle {
                    id: audioDrawer
                    visible: root.audioDrawerOpen
                    readonly property int drawerPad: Math.round(Theme.spacingMd * Config.uiScale)
                    readonly property var activeDevices: root.outputsExpanded
                        ? SystemService.outputDevices
                        : SystemService.inputDevices
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: Math.round(audioDrawerCol.implicitHeight + drawerPad * 2)
                    Layout.maximumHeight: Layout.preferredHeight
                    implicitHeight: Layout.preferredHeight
                    radius: Theme.radiusMd
                    color: Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.hubAccentPillBorder
                    clip: true

                    ColumnLayout {
                        id: audioDrawerCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: audioDrawer.drawerPad
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.minimumWidth: 0
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: root.outputsExpanded ? "Dispositivos de salida" : "Dispositivos de entrada"
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                readonly property int closeS: Math.round(22 * Config.uiScale)
                                Layout.fillHeight: false
                                Layout.preferredWidth: closeS
                                Layout.preferredHeight: closeS
                                Layout.maximumHeight: closeS
                                implicitWidth: closeS
                                implicitHeight: closeS
                                radius: Theme.radiusSm
                                color: audioDrawerCloseMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                                ControlGlyph {
                                    anchors.centerIn: parent
                                    name: "close"
                                    size: Math.round(10 * Config.uiScale)
                                    strokeColor: Theme.textSecondary
                                }

                                MouseArea {
                                    id: audioDrawerCloseMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.outputsExpanded = false;
                                        root.inputsExpanded = false;
                                    }
                                }
                            }
                        }

                        Repeater {
                            model: audioDrawer.activeDevices

                            Rectangle {
                                id: audioDevRow
                                required property var modelData
                                readonly property int devH: Math.round(Theme.hubDeviceRowHeight * Config.uiScale)
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                Layout.minimumWidth: 0
                                Layout.preferredHeight: devH
                                Layout.maximumHeight: devH
                                implicitHeight: devH
                                radius: Theme.radiusSm
                                color: audioDevRow.modelData.isDefault
                                    ? Theme.hubAccentPillBg
                                    : (audioDevMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground)
                                border.width: Theme.borderWidth
                                border.color: audioDevRow.modelData.isDefault ? Theme.hubAccentPillBorder : Theme.glassBorderSubtle
                                clip: true

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: audioDevRow.modelData.label
                                        renderType: Text.NativeRendering
                                        color: audioDevRow.modelData.isDefault ? Theme.surfaceAccent : Theme.textSecondary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                        font.weight: audioDevRow.modelData.isDefault ? Font.DemiBold : Font.Normal
                                        elide: Text.ElideRight
                                    }

                                    ControlGlyph {
                                        visible: audioDevRow.modelData.isDefault
                                        name: "check"
                                        size: Math.round(12 * Config.uiScale)
                                        strokeColor: Theme.surfaceAccent
                                    }
                                }

                                MouseArea {
                                    id: audioDevMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.outputsExpanded)
                                            SystemService.setDefaultOutput(audioDevRow.modelData.node);
                                        else
                                            SystemService.setDefaultInput(audioDevRow.modelData.node);
                                        root.outputsExpanded = false;
                                        root.inputsExpanded = false;
                                    }
                                }
                            }
                        }

                        Text {
                            visible: audioDrawer.activeDevices.length === 0
                            Layout.fillWidth: true
                            text: root.outputsExpanded
                                ? "No se encontraron salidas de audio."
                                : "No se encontraron entradas de audio."
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        }
                    }
                }

                // -------------------------------------------------------------
                // 2. GRILLA CENTRAL — Toggles 2×3 (3 columnas × 2 filas)
                // -------------------------------------------------------------
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    columns: 3
                    rowSpacing: Math.round(Theme.spacingMd * Config.uiScale)
                    columnSpacing: Math.round(Theme.spacingMd * Config.uiScale)

                    // Wi-Fi / Red
                    Rectangle {
                        id: wifiTile
                        readonly property bool isOn: NetworkService.wifiAvailable ? NetworkService.wifiEnabled : NetworkService.connected
                        readonly property int tH: Math.round(Theme.hubToggleHeight * Config.uiScale)
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: tH
                        Layout.maximumHeight: tH
                        implicitHeight: tH
                        radius: Theme.radiusMd
                        opacity: NetworkService.available ? 1.0 : Theme.mutedOpacity
                        color: wifiTile.isOn ? Theme.surfaceAccent : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: wifiTile.isOn ? Theme.surfaceAccent : Theme.glassBorderSubtle
                        clip: true

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumWidth: 0

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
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
                                        Layout.minimumWidth: 0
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
                                    enabled: NetworkService.available && NetworkService.wifiAvailable
                                    hoverEnabled: enabled
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: NetworkService.toggleWifi()
                                }
                            }

                            Rectangle {
                                visible: NetworkService.wifiAvailable
                                Layout.fillHeight: false
                                Layout.preferredWidth: Theme.borderWidth
                                Layout.preferredHeight: Math.round(28 * Config.uiScale)
                                color: wifiTile.isOn ? Theme.textInverse : Theme.hubDivider
                                opacity: wifiTile.isOn ? 0.22 : 1.0
                            }

                            Rectangle {
                                visible: NetworkService.wifiAvailable
                                Layout.fillHeight: true
                                Layout.preferredWidth: Math.round(28 * Config.uiScale)
                                implicitWidth: Math.round(28 * Config.uiScale)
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

                    // Bluetooth
                    Rectangle {
                        id: btTile
                        readonly property bool isOn: BluetoothService.powered
                        readonly property int tH: Math.round(Theme.hubToggleHeight * Config.uiScale)
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: tH
                        Layout.maximumHeight: tH
                        implicitHeight: tH
                        radius: Theme.radiusMd
                        opacity: BluetoothService.available ? 1.0 : Theme.mutedOpacity
                        color: btTile.isOn ? Theme.surfaceAccent : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: btTile.isOn ? Theme.surfaceAccent : Theme.glassBorderSubtle
                        clip: true

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumWidth: 0

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                    anchors.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ControlGlyph {
                                        name: "bluetooth"
                                        size: Math.round(Theme.iconSize * Config.uiScale)
                                        strokeColor: btTile.isOn ? Theme.textInverse : Theme.textPrimary
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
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
                                Layout.fillHeight: false
                                Layout.preferredWidth: Theme.borderWidth
                                Layout.preferredHeight: Math.round(28 * Config.uiScale)
                                color: btTile.isOn ? Theme.textInverse : Theme.hubDivider
                                opacity: btTile.isOn ? 0.22 : 1.0
                            }

                            Rectangle {
                                visible: BluetoothService.available
                                Layout.fillHeight: true
                                Layout.preferredWidth: Math.round(28 * Config.uiScale)
                                implicitWidth: Math.round(28 * Config.uiScale)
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

                    // Perfil de energía (ciclo 1 clic + subvista inline con >)
                    Rectangle {
                        id: powerTile
                        readonly property bool isPerf: ControlService.activePowerProfile === "performance"
                        readonly property bool isOpen: root.inlinePanel === "power"
                        readonly property int tH: Math.round(Theme.hubToggleHeight * Config.uiScale)
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: tH
                        Layout.maximumHeight: tH
                        implicitHeight: tH
                        radius: Theme.radiusMd
                        opacity: ControlService.powerProfilesAvailable ? 1.0 : Theme.mutedOpacity
                        color: powerTile.isPerf
                            ? Theme.surfaceAccent
                            : (powerTileMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                        border.width: Theme.borderWidth
                        border.color: powerTile.isPerf
                            ? Theme.surfaceAccent
                            : (powerTile.isOpen ? Theme.hubAccentPillBorder : Theme.glassBorderSubtle)
                        clip: true

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumWidth: 0

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                    anchors.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ControlGlyph {
                                        name: "power_profile"
                                        size: Math.round(Theme.iconSize * Config.uiScale)
                                        strokeColor: powerTile.isPerf ? Theme.textInverse : Theme.textPrimary
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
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

                            Rectangle {
                                visible: ControlService.powerProfilesAvailable
                                Layout.fillHeight: false
                                Layout.preferredWidth: Theme.borderWidth
                                Layout.preferredHeight: Math.round(28 * Config.uiScale)
                                color: powerTile.isPerf ? Theme.textInverse : Theme.hubDivider
                                opacity: powerTile.isPerf ? 0.22 : 1.0
                            }

                            Rectangle {
                                visible: ControlService.powerProfilesAvailable
                                Layout.fillHeight: true
                                Layout.preferredWidth: Math.round(28 * Config.uiScale)
                                implicitWidth: Math.round(28 * Config.uiScale)
                                color: powerArrowMouse.containsMouse
                                    ? (powerTile.isPerf ? Theme.accentHoverOverlay : Theme.surfaceHover)
                                    : Theme.transparent

                                ControlGlyph {
                                    anchors.centerIn: parent
                                    name: powerTile.isOpen ? "chevron_down" : "chevron_right"
                                    size: Math.round(11 * Config.uiScale)
                                    strokeColor: powerTile.isPerf ? Theme.textInverse : Theme.textSecondary
                                }

                                MouseArea {
                                    id: powerArrowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleInlinePanel("power")
                                }
                            }
                        }
                    }

                    // Luz nocturna (toggle 1 clic + subvista inline con >)
                    Rectangle {
                        id: nightTile
                        readonly property bool isOn: ControlService.nightLightEnabled
                        readonly property bool isOpen: root.inlinePanel === "nightlight"
                        readonly property int tH: Math.round(Theme.hubToggleHeight * Config.uiScale)
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: tH
                        Layout.maximumHeight: tH
                        implicitHeight: tH
                        radius: Theme.radiusMd
                        opacity: ControlService.nightLightAvailable ? 1.0 : Theme.mutedOpacity
                        color: nightTile.isOn
                            ? Theme.surfaceAccent
                            : (nightTileMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                        border.width: Theme.borderWidth
                        border.color: nightTile.isOn
                            ? Theme.surfaceAccent
                            : (nightTile.isOpen ? Theme.hubAccentPillBorder : Theme.glassBorderSubtle)
                        clip: true

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 0

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumWidth: 0

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                    anchors.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    ControlGlyph {
                                        name: "nightlight"
                                        size: Math.round(Theme.iconSize * Config.uiScale)
                                        strokeColor: nightTile.isOn ? Theme.textInverse : Theme.textPrimary
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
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

                            Rectangle {
                                visible: ControlService.nightLightAvailable
                                Layout.fillHeight: false
                                Layout.preferredWidth: Theme.borderWidth
                                Layout.preferredHeight: Math.round(28 * Config.uiScale)
                                color: nightTile.isOn ? Theme.textInverse : Theme.hubDivider
                                opacity: nightTile.isOn ? 0.22 : 1.0
                            }

                            Rectangle {
                                visible: ControlService.nightLightAvailable
                                Layout.fillHeight: true
                                Layout.preferredWidth: Math.round(28 * Config.uiScale)
                                implicitWidth: Math.round(28 * Config.uiScale)
                                color: nightArrowMouse.containsMouse
                                    ? (nightTile.isOn ? Theme.accentHoverOverlay : Theme.surfaceHover)
                                    : Theme.transparent

                                ControlGlyph {
                                    anchors.centerIn: parent
                                    name: nightTile.isOpen ? "chevron_down" : "chevron_right"
                                    size: Math.round(11 * Config.uiScale)
                                    strokeColor: nightTile.isOn ? Theme.textInverse : Theme.textSecondary
                                }

                                MouseArea {
                                    id: nightArrowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleInlinePanel("nightlight")
                                }
                            }
                        }
                    }

                    // Mantener despierto
                    Rectangle {
                        id: awakeTile
                        readonly property bool isOn: ControlService.keepAwake
                        readonly property int tH: Math.round(Theme.hubToggleHeight * Config.uiScale)
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.columnSpan: Config.enableNotifications ? 1 : 2
                        Layout.preferredHeight: tH
                        Layout.maximumHeight: tH
                        implicitHeight: tH
                        radius: Theme.radiusMd
                        color: awakeTile.isOn
                            ? Theme.surfaceAccent
                            : (awakeTileMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                        border.width: Theme.borderWidth
                        border.color: awakeTile.isOn
                            ? Theme.surfaceAccent
                            : (awakeTileMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle)
                        clip: true

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            ControlGlyph {
                                name: "awake"
                                size: Math.round(Theme.iconSize * Config.uiScale)
                                strokeColor: awakeTile.isOn ? Theme.textInverse : Theme.textPrimary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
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

                    // No molestar
                    Rectangle {
                        id: dndTile
                        visible: Config.enableNotifications
                        readonly property bool isOn: Config.doNotDisturb
                        readonly property int tH: Math.round(Theme.hubToggleHeight * Config.uiScale)
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: tH
                        Layout.maximumHeight: tH
                        implicitHeight: tH
                        radius: Theme.radiusMd
                        color: dndTile.isOn
                            ? Theme.surfaceAccent
                            : (dndTileMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                        border.width: Theme.borderWidth
                        border.color: dndTile.isOn
                            ? Theme.surfaceAccent
                            : (dndTileMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle)
                        clip: true

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            ControlGlyph {
                                name: dndTile.isOn ? "bell_off" : "bell"
                                size: Math.round(Theme.iconSize * Config.uiScale)
                                strokeColor: dndTile.isOn ? Theme.textInverse : Theme.textPrimary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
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
                }

                // Subvista inline: Energía
                Rectangle {
                    visible: root.inlinePanel === "power"
                    readonly property int pad: Math.round(Theme.spacingMd * Config.uiScale)
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: Math.round(powerInlineCol.implicitHeight + pad * 2)
                    Layout.maximumHeight: Layout.preferredHeight
                    implicitHeight: Layout.preferredHeight
                    radius: Theme.radiusMd
                    color: Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.hubAccentPillBorder
                    clip: true

                    ColumnLayout {
                        id: powerInlineCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: parent.pad
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.minimumWidth: 0

                            Text {
                                Layout.fillWidth: true
                                text: "Perfil de energía"
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: Font.DemiBold
                            }

                            Rectangle {
                                readonly property int closeS: Math.round(22 * Config.uiScale)
                                Layout.fillHeight: false
                                Layout.preferredWidth: closeS
                                Layout.preferredHeight: closeS
                                Layout.maximumHeight: closeS
                                implicitWidth: closeS
                                implicitHeight: closeS
                                radius: Theme.radiusSm
                                color: pwrCloseMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                                ControlGlyph {
                                    anchors.centerIn: parent
                                    name: "close"
                                    size: Math.round(10 * Config.uiScale)
                                    strokeColor: Theme.textSecondary
                                }

                                MouseArea {
                                    id: pwrCloseMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.inlinePanel = ""
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.minimumWidth: 0
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            Repeater {
                                model: ControlService.powerProfiles

                                Rectangle {
                                    id: profBtn
                                    required property string modelData
                                    readonly property bool active: ControlService.activePowerProfile === profBtn.modelData
                                    readonly property int btnH: Math.round(Theme.hubDeviceRowHeight * Config.uiScale)
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.minimumWidth: 0
                                    Layout.fillHeight: false
                                    Layout.preferredHeight: btnH
                                    Layout.maximumHeight: btnH
                                    implicitHeight: btnH
                                    radius: Theme.radiusSm
                                    color: profBtn.active
                                        ? Theme.surfaceAccent
                                        : (profMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground)
                                    border.width: Theme.borderWidth
                                    border.color: profBtn.active ? Theme.surfaceAccent : Theme.glassBorderSubtle
                                    clip: true

                                    Text {
                                        anchors.centerIn: parent
                                        text: ControlService.powerProfileLabel(profBtn.modelData)
                                        renderType: Text.NativeRendering
                                        color: profBtn.active ? Theme.textInverse : Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                        font.weight: profBtn.active ? Font.DemiBold : Font.Medium
                                    }

                                    MouseArea {
                                        id: profMouse
                                        anchors.fill: parent
                                        enabled: !ControlService.powerBusy
                                        hoverEnabled: enabled
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.BusyCursor
                                        onClicked: ControlService.setPowerProfile(profBtn.modelData)
                                    }
                                }
                            }
                        }
                    }
                }

                // Subvista inline: Luz nocturna
                Rectangle {
                    visible: root.inlinePanel === "nightlight"
                    readonly property int pad: Math.round(Theme.spacingMd * Config.uiScale)
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: Math.round(nightInlineRow.implicitHeight + pad * 2)
                    Layout.maximumHeight: Layout.preferredHeight
                    implicitHeight: Layout.preferredHeight
                    radius: Theme.radiusMd
                    color: Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.hubAccentPillBorder
                    clip: true

                    RowLayout {
                        id: nightInlineRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: parent.pad
                        anchors.rightMargin: parent.pad
                        spacing: Math.round(Theme.spacingMd * Config.uiScale)

                        ControlGlyph {
                            name: "nightlight"
                            size: Math.round(Theme.iconSize * Config.uiScale)
                            strokeColor: ControlService.nightLightEnabled ? Theme.surfaceAccent : Theme.textSecondary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 0

                            Text {
                                Layout.fillWidth: true
                                text: "Luz nocturna de KDE"
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: {
                                    if (!ControlService.nightLightAvailable)
                                        return "No disponible en esta sesión";
                                    const state = ControlService.nightLightEnabled ? "Activa" : "Apagada";
                                    return ControlService.nightLightTemperature > 0
                                        ? `${state} · ${ControlService.nightLightTemperature} K`
                                        : state;
                                }
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: ControlService.nightLightTemperature > 0 ? Theme.monoFamily : Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            readonly property int togH: Math.round(28 * Config.uiScale)
                            Layout.fillHeight: false
                            Layout.preferredHeight: togH
                            Layout.maximumHeight: togH
                            Layout.preferredWidth: Math.round(nlBtnText.implicitWidth + Math.round(22 * Config.uiScale))
                            implicitHeight: togH
                            implicitWidth: Layout.preferredWidth
                            radius: Math.round(height / 2)
                            opacity: ControlService.nightLightBusy ? Theme.mutedOpacity : 1.0
                            color: ControlService.nightLightEnabled ? Theme.surfaceAccent : Theme.glassOverlayBackground
                            border.width: Theme.borderWidth
                            border.color: ControlService.nightLightEnabled ? Theme.surfaceAccent : Theme.glassBorderSubtle

                            Text {
                                id: nlBtnText
                                anchors.centerIn: parent
                                text: ControlService.nightLightEnabled ? "Apagar" : "Activar"
                                renderType: Text.NativeRendering
                                color: ControlService.nightLightEnabled ? Theme.textInverse : Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                font.weight: Font.DemiBold
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: ControlService.nightLightAvailable && !ControlService.nightLightBusy
                                hoverEnabled: enabled
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: ControlService.toggleNightLight()
                            }
                        }

                        Rectangle {
                            readonly property int closeS: Math.round(22 * Config.uiScale)
                            Layout.fillHeight: false
                            Layout.preferredWidth: closeS
                            Layout.preferredHeight: closeS
                            Layout.maximumHeight: closeS
                            implicitWidth: closeS
                            implicitHeight: closeS
                            radius: Theme.radiusSm
                            color: nlCloseMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                            ControlGlyph {
                                anchors.centerIn: parent
                                name: "close"
                                size: Math.round(10 * Config.uiScale)
                                strokeColor: Theme.textSecondary
                            }

                            MouseArea {
                                id: nlCloseMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.inlinePanel = ""
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // 3. FILA DE ACCESOS RÁPIDOS 50/50 (Launcher + Fondos)
                // -------------------------------------------------------------
                RowLayout {
                    id: quickRow
                    visible: Config.enableLauncher || Config.enableWallpaperPicker
                    readonly property int rowH: Math.round(Theme.hubQuickActionHeight * Config.uiScale)
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    spacing: Math.round(Theme.spacingMd * Config.uiScale)

                    // Launcher (Cuadrícula / Lista)
                    Rectangle {
                        visible: Config.enableLauncher
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.minimumWidth: 0
                        Layout.fillHeight: false
                        Layout.preferredHeight: quickRow.rowH
                        Layout.maximumHeight: quickRow.rowH
                        implicitHeight: quickRow.rowH
                        radius: Theme.radiusMd
                        color: launcherLayoutMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: launcherLayoutMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle
                        clip: true

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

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
                                Layout.minimumWidth: 0
                                text: "Launcher"
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                readonly property int bH: Math.round(24 * Config.uiScale)
                                Layout.fillHeight: false
                                Layout.preferredHeight: bH
                                Layout.maximumHeight: bH
                                Layout.preferredWidth: Math.round(launcherBadgeText.implicitWidth + Math.round(18 * Config.uiScale))
                                implicitHeight: bH
                                implicitWidth: Layout.preferredWidth
                                radius: Math.round(height / 2)
                                color: Theme.hubAccentPillBg
                                border.width: Theme.borderWidth
                                border.color: Theme.hubAccentPillBorder

                                Text {
                                    id: launcherBadgeText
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

                    // Fondos
                    Rectangle {
                        visible: Config.enableWallpaperPicker
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.minimumWidth: 0
                        Layout.fillHeight: false
                        Layout.preferredHeight: quickRow.rowH
                        Layout.maximumHeight: quickRow.rowH
                        implicitHeight: quickRow.rowH
                        radius: Theme.radiusMd
                        color: wallpaperMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: wallpaperMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle
                        clip: true

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            ControlGlyph {
                                name: "wallpaper"
                                size: Math.round(Theme.iconSize * Config.uiScale)
                                strokeColor: wallpaperMouse.containsMouse ? Theme.surfaceAccent : Theme.textPrimary
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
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
                            id: wallpaperMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.wallpaperPickerRequested()
                        }
                    }
                }

                // -------------------------------------------------------------
                // 3b. TILING DINÁMICO ESTILO HYPRLAND (Dwindle en KWin 6)
                // -------------------------------------------------------------
                Rectangle {
                    id: tilingCard
                    readonly property int padH: Math.round(Theme.spacingMd * Config.uiScale)
                    readonly property int cardH: Math.round(Theme.hubQuickActionHeight * Config.uiScale + Math.round(4 * Config.uiScale))
                    readonly property bool isOn: WindowService.tilingEnabled
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: cardH
                    Layout.maximumHeight: cardH
                    implicitHeight: cardH
                    radius: Theme.radiusMd
                    color: tilingCard.isOn ? Theme.hubAccentPillBg : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: tilingCard.isOn ? Theme.hubAccentPillBorder : Theme.glassBorderSubtle
                    clip: true

                    Behavior on color { ColorAnimation { duration: Theme.animFast } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: tilingCard.padH
                        anchors.rightMargin: tilingCard.padH
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        // Área clicable izquierda para encender/apagar Tiling
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumWidth: 0

                            RowLayout {
                                anchors.fill: parent
                                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                ControlGlyph {
                                    name: "tiling"
                                    size: Math.round(Theme.iconSize * Config.uiScale)
                                    strokeColor: tilingCard.isOn ? Theme.surfaceAccent : Theme.textPrimary
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 0

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Tiling"
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: tilingCard.isOn
                                            ? (`Hyprland · ${Config.tilingInnerGap} px` + (WindowService.tilingFloatingCount > 0 ? ` · ${WindowService.tilingFloatingCount} flot.` : ""))
                                            : "Flotante"
                                        renderType: Text.NativeRendering
                                        color: tilingCard.isOn ? Theme.surfaceAccent : Theme.textMuted
                                        font.family: tilingCard.isOn ? Theme.monoFamily : Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WindowService.toggleTiling()
                            }
                        }

                        // Acción inline: Reordenar escritorio actual
                        Rectangle {
                            visible: tilingCard.isOn
                            readonly property int btnH: Math.round(28 * Config.uiScale)
                            Layout.fillHeight: false
                            Layout.preferredHeight: btnH
                            Layout.maximumHeight: btnH
                            Layout.preferredWidth: Math.round(retileRow.implicitWidth + Math.round(18 * Config.uiScale))
                            implicitHeight: btnH
                            implicitWidth: Layout.preferredWidth
                            radius: Math.round(height / 2)
                            color: retileMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground
                            border.width: Theme.borderWidth
                            border.color: retileMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle
                            clip: true

                            RowLayout {
                                id: retileRow
                                anchors.centerIn: parent
                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                ControlGlyph {
                                    name: "refresh"
                                    size: Math.round(11 * Config.uiScale)
                                    strokeColor: retileMouse.containsMouse ? Theme.surfaceAccent : Theme.textSecondary
                                }

                                Text {
                                    text: "Reordenar"
                                    renderType: Text.NativeRendering
                                    color: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                id: retileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WindowService.retile()
                            }
                        }

                        // Acción inline: Flotar/volver al tiling la ventana activa
                        Rectangle {
                            id: floatActiveBtn
                            visible: tilingCard.isOn
                            readonly property int btnH: Math.round(28 * Config.uiScale)
                            readonly property bool activeFloating: WindowService.activeWindowIsFloating
                            Layout.fillHeight: false
                            Layout.preferredHeight: btnH
                            Layout.maximumHeight: btnH
                            Layout.preferredWidth: Math.round(floatActiveRow.implicitWidth + Math.round(18 * Config.uiScale))
                            implicitHeight: btnH
                            implicitWidth: Layout.preferredWidth
                            radius: Math.round(height / 2)
                            color: floatActiveBtn.activeFloating
                                ? Theme.hubAccentPillBg
                                : (floatActiveMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground)
                            border.width: Theme.borderWidth
                            border.color: floatActiveBtn.activeFloating
                                ? Theme.surfaceAccent
                                : (floatActiveMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle)
                            clip: true

                            RowLayout {
                                id: floatActiveRow
                                anchors.centerIn: parent
                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                ControlGlyph {
                                    name: "float_window"
                                    size: Math.round(11 * Config.uiScale)
                                    strokeColor: floatActiveBtn.activeFloating ? Theme.surfaceAccent : Theme.textSecondary
                                }

                                Text {
                                    text: "Flotar ventana activa"
                                    renderType: Text.NativeRendering
                                    color: floatActiveBtn.activeFloating ? Theme.surfaceAccent : Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                id: floatActiveMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WindowService.toggleFloatActive()
                            }
                        }

                        // Toggle explícito Activo / Apagado
                        Rectangle {
                            readonly property int togH: Math.round(28 * Config.uiScale)
                            Layout.fillHeight: false
                            Layout.preferredHeight: togH
                            Layout.maximumHeight: togH
                            Layout.preferredWidth: Math.round(tilingStateLabel.implicitWidth + Math.round(22 * Config.uiScale))
                            implicitHeight: togH
                            implicitWidth: Layout.preferredWidth
                            radius: Math.round(height / 2)
                            color: tilingCard.isOn ? Theme.surfaceAccent : Theme.glassOverlayBackground
                            border.width: Theme.borderWidth
                            border.color: tilingCard.isOn ? Theme.surfaceAccent : Theme.glassBorderSubtle

                            Text {
                                id: tilingStateLabel
                                anchors.centerIn: parent
                                text: tilingCard.isOn ? "Activo" : "Apagado"
                                renderType: Text.NativeRendering
                                color: tilingCard.isOn ? Theme.textInverse : Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                font.weight: Font.DemiBold
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WindowService.toggleTiling()
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // 4. BARRA INFERIOR — OBS Studio a ancho completo
                //    (conserva fix 1-clic Detener: onPressed + preventStealing)
                // -------------------------------------------------------------
                Rectangle {
                    id: obsCard
                    visible: Config.enableObsControl
                    readonly property int padH: Math.round(Theme.spacingLg * Config.uiScale)
                    readonly property int padV: Math.round(Theme.spacingMd * Config.uiScale)
                    readonly property int baseH: Math.round(Theme.hubObsBarHeight * Config.uiScale)
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: Math.round(Math.max(baseH, obsCol.implicitHeight + padV * 2))
                    Layout.maximumHeight: Layout.preferredHeight
                    implicitHeight: Layout.preferredHeight
                    radius: Theme.radiusMd
                    color: ObsService.isActive
                        ? (ObsService.paused ? Theme.obsPausedSurface : Theme.obsRecordingSurface)
                        : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: ObsService.isActive
                        ? (ObsService.paused ? Theme.obsPausedBorder : Theme.obsRecordingBorder)
                        : (!ObsService.connected && ObsService.authError ? Theme.dangerBorder : Theme.glassBorderSubtle)
                    clip: true

                    ColumnLayout {
                        id: obsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: obsCard.padH
                        anchors.rightMargin: obsCard.padH
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.minimumWidth: 0
                            spacing: Math.round(Theme.spacingMd * Config.uiScale)

                            Rectangle {
                                readonly property int dotS: Math.round((Theme.obsDotSize + 2) * Config.uiScale)
                                Layout.fillHeight: false
                                Layout.preferredWidth: dotS
                                Layout.preferredHeight: dotS
                                Layout.maximumHeight: dotS
                                implicitWidth: dotS
                                implicitHeight: dotS
                                radius: Math.round(height / 2)
                                color: {
                                    if (!ObsService.connected)
                                        return ObsService.authError ? Theme.danger : Theme.textMuted;
                                    if (ObsService.paused)
                                        return Theme.obsPausedColor;
                                    return ObsService.recording ? Theme.obsRecordingColor : Theme.obsConnectedColor;
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: Math.round(1 * Config.uiScale)

                                Text {
                                    Layout.fillWidth: true
                                    text: {
                                        if (!ObsService.connected)
                                            return "OBS Studio";
                                        if (ObsService.paused)
                                            return "OBS Studio · En pausa";
                                        return ObsService.recording ? "OBS Studio · Grabando" : "OBS Studio · Conectado";
                                    }
                                    renderType: Text.NativeRendering
                                    color: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: {
                                        if (!ObsService.connected) {
                                            if (ObsService.authError)
                                                return "Error de contraseña en WebSocket";
                                            return ObsService.launching ? "Iniciando OBS Studio..." : "Cerrado · listo para abrir";
                                        }
                                        return ObsService.isActive
                                            ? ObsService.elapsedText
                                            : "Listo para grabar";
                                    }
                                    renderType: Text.NativeRendering
                                    color: !ObsService.connected && ObsService.authError ? Theme.danger : Theme.textMuted
                                    font.family: (ObsService.connected && ObsService.isActive) ? Theme.monoFamily : Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    elide: Text.ElideRight
                                }
                            }

                            // Abrir OBS (cuando está cerrado)
                            Rectangle {
                                visible: !ObsService.connected
                                readonly property int btnH: Math.round(32 * Config.uiScale)
                                Layout.fillHeight: false
                                Layout.preferredHeight: btnH
                                Layout.maximumHeight: btnH
                                Layout.preferredWidth: Math.round(obsOpenLabel.implicitWidth + Math.round(28 * Config.uiScale))
                                implicitHeight: btnH
                                implicitWidth: Layout.preferredWidth
                                radius: Math.round(height / 2)
                                opacity: ObsService.launching ? Theme.mutedOpacity : 1.0
                                color: obsOpenMouse.pressed
                                    ? Theme.glassCardActiveBackground
                                    : ((obsOpenMouse.containsMouse && !ObsService.launching)
                                        ? Theme.glassCardHoverBackground
                                        : Theme.glassOverlayBackground)
                                border.width: Theme.borderWidth
                                border.color: (obsOpenMouse.containsMouse && !ObsService.launching)
                                    ? Theme.glassBorderStrong
                                    : Theme.glassBorderSubtle

                                Text {
                                    id: obsOpenLabel
                                    anchors.centerIn: parent
                                    text: ObsService.launching ? "Abriendo..." : "Abrir OBS"
                                    renderType: Text.NativeRendering
                                    color: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    id: obsOpenMouse
                                    anchors.fill: parent
                                    z: 1
                                    enabled: !ObsService.launching
                                    hoverEnabled: enabled
                                    preventStealing: true
                                    acceptedButtons: Qt.LeftButton
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: ObsService.launchObs()
                                }
                            }

                            // Grabar (conectado y detenido)
                            Rectangle {
                                visible: ObsService.connected && !ObsService.isActive
                                readonly property int btnH: Math.round(32 * Config.uiScale)
                                Layout.fillHeight: false
                                Layout.preferredHeight: btnH
                                Layout.maximumHeight: btnH
                                Layout.preferredWidth: Math.round(obsRecRow.implicitWidth + Math.round(26 * Config.uiScale))
                                implicitHeight: btnH
                                implicitWidth: Layout.preferredWidth
                                radius: Math.round(height / 2)
                                opacity: ObsService.busy ? Theme.mutedOpacity : 1.0
                                color: (obsRecMouse.pressed || obsRecMouse.containsMouse)
                                    ? Theme.obsRecordingSurface
                                    : Theme.glassOverlayBackground
                                border.width: Theme.borderWidth
                                border.color: (obsRecMouse.pressed || obsRecMouse.containsMouse)
                                    ? Theme.obsRecordingBorder
                                    : Theme.glassBorderSubtle

                                RowLayout {
                                    id: obsRecRow
                                    anchors.centerIn: parent
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    IconGlyph {
                                        name: "record"
                                        size: Math.round(11 * Config.uiScale)
                                        strokeColor: Theme.obsRecordingColor
                                    }

                                    Text {
                                        text: "Grabar"
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        font.weight: Font.DemiBold
                                    }
                                }

                                MouseArea {
                                    id: obsRecMouse
                                    anchors.fill: parent
                                    z: 1
                                    enabled: !ObsService.busy
                                    hoverEnabled: true
                                    preventStealing: true
                                    acceptedButtons: Qt.LeftButton
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.BusyCursor
                                    onClicked: ObsService.toggleRecord()
                                }
                            }

                            // Pausar / Reanudar (grabando o en pausa)
                            Rectangle {
                                visible: ObsService.connected && ObsService.isActive
                                readonly property int btnH: Math.round(32 * Config.uiScale)
                                Layout.fillHeight: false
                                Layout.preferredHeight: btnH
                                Layout.maximumHeight: btnH
                                Layout.preferredWidth: Math.round(obsPauseRow.implicitWidth + Math.round(22 * Config.uiScale))
                                implicitHeight: btnH
                                implicitWidth: Layout.preferredWidth
                                radius: Math.round(height / 2)
                                opacity: ObsService.busy ? Theme.mutedOpacity : 1.0
                                color: obsPauseMouse.pressed
                                    ? Theme.glassCardActiveBackground
                                    : (obsPauseMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground)
                                border.width: Theme.borderWidth
                                border.color: (obsPauseMouse.pressed || obsPauseMouse.containsMouse)
                                    ? Theme.glassBorderStrong
                                    : Theme.glassBorderSubtle

                                RowLayout {
                                    id: obsPauseRow
                                    anchors.centerIn: parent
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    IconGlyph {
                                        name: ObsService.paused ? "obs_play" : "obs_pause"
                                        size: Math.round(11 * Config.uiScale)
                                        strokeColor: ObsService.paused ? Theme.obsConnectedColor : Theme.obsPausedColor
                                    }

                                    Text {
                                        text: ObsService.paused ? "Reanudar" : "Pausa"
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        font.weight: Font.DemiBold
                                    }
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
                            }

                            // Detener en 1 clic (onPressed + preventStealing: true, SIN bloqueo por busy)
                            Rectangle {
                                visible: ObsService.connected && ObsService.isActive
                                readonly property int btnH: Math.round(32 * Config.uiScale)
                                Layout.fillHeight: false
                                Layout.preferredHeight: btnH
                                Layout.maximumHeight: btnH
                                Layout.preferredWidth: Math.round(obsStopRow.implicitWidth + Math.round(24 * Config.uiScale))
                                implicitWidth: Layout.preferredWidth
                                implicitHeight: btnH
                                radius: Math.round(height / 2)
                                color: (obsStopMouse.pressed || obsStopMouse.containsMouse)
                                    ? Theme.dangerSurface
                                    : Theme.glassOverlayBackground
                                border.width: Theme.borderWidth
                                border.color: (obsStopMouse.pressed || obsStopMouse.containsMouse)
                                    ? Theme.dangerBorder
                                    : Theme.glassBorderSubtle

                                RowLayout {
                                    id: obsStopRow
                                    anchors.centerIn: parent
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    IconGlyph {
                                        name: "obs_stop"
                                        size: Math.round(10 * Config.uiScale)
                                        strokeColor: (obsStopMouse.pressed || obsStopMouse.containsMouse) ? Theme.danger : Theme.textPrimary
                                    }

                                    Text {
                                        text: "Detener"
                                        renderType: Text.NativeRendering
                                        color: (obsStopMouse.pressed || obsStopMouse.containsMouse) ? Theme.danger : Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        font.weight: Font.DemiBold
                                    }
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
                            }
                        }

                        Rectangle {
                            visible: ObsService.connected && ObsService.lastError.length > 0
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: Math.round(obsErrText.implicitHeight + Math.round(Theme.spacingXs * Config.uiScale) * 2)
                            radius: Theme.radiusSm
                            color: Theme.dangerSurface
                            border.width: Theme.borderWidth
                            border.color: Theme.dangerBorder

                            Text {
                                id: obsErrText
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                text: ObsService.lastError
                                renderType: Text.NativeRendering
                                color: Theme.danger
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // SUBVISTA WI-FI
        // =====================================================================
        ColumnLayout {
            visible: root.activeSubView === "wifi"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 0
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            Text {
                visible: NetworkService.lastError.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: false
                wrapMode: Text.WordWrap
                text: NetworkService.lastError
                renderType: Text.NativeRendering
                color: Theme.danger
                font.family: Theme.fontFamily
                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                Layout.minimumHeight: 0
                radius: Theme.radiusMd
                color: Theme.glassCardBackground
                border.width: Theme.borderWidth
                border.color: Theme.glassBorderSubtle
                clip: true

                ListView {
                    id: wifiList
                    anchors.fill: parent
                    anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                    clip: true
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)
                    boundsBehavior: Flickable.StopAtBounds
                    model: NetworkService.wifiEnabled ? NetworkService.networks : []

                    delegate: Rectangle {
                        id: wifiRow
                        required property var modelData
                        readonly property bool isConnecting: NetworkService.connectingSsid === wifiRow.modelData.ssid
                        width: wifiList.width
                        height: Math.round(Theme.hubActionRowHeight * Config.uiScale)
                        radius: Theme.radiusSm
                        color: wifiRow.modelData.inUse
                            ? Theme.hubAccentPillBg
                            : (wifiRowMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground)
                        border.width: Theme.borderWidth
                        border.color: wifiRow.modelData.inUse ? Theme.hubAccentPillBorder : Theme.glassBorderSubtle
                        clip: true

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            ControlGlyph {
                                name: "wifi"
                                size: Math.round(Theme.iconSize * Config.uiScale)
                                strokeColor: wifiRow.modelData.inUse ? Theme.surfaceAccent : Theme.textSecondary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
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
                                    color: wifiRow.modelData.inUse ? Theme.surfaceAccent : Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                }
                            }

                            ControlGlyph {
                                visible: wifiRow.modelData.secured && !wifiRow.modelData.inUse
                                name: "lock"
                                size: Math.round(12 * Config.uiScale)
                                strokeColor: Theme.textMuted
                            }

                            ControlGlyph {
                                visible: wifiRow.modelData.inUse
                                name: "check"
                                size: Math.round(13 * Config.uiScale)
                                strokeColor: Theme.surfaceAccent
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
        }

        // =====================================================================
        // SUBVISTA BLUETOOTH
        // =====================================================================
        ColumnLayout {
            visible: root.activeSubView === "bluetooth"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 0
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            Text {
                visible: BluetoothService.lastError.length > 0
                Layout.fillWidth: true
                Layout.fillHeight: false
                wrapMode: Text.WordWrap
                text: BluetoothService.lastError
                renderType: Text.NativeRendering
                color: Theme.danger
                font.family: Theme.fontFamily
                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                Layout.minimumHeight: 0
                radius: Theme.radiusMd
                color: Theme.glassCardBackground
                border.width: Theme.borderWidth
                border.color: Theme.glassBorderSubtle
                clip: true

                ListView {
                    id: btList
                    anchors.fill: parent
                    anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                    clip: true
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)
                    boundsBehavior: Flickable.StopAtBounds
                    model: BluetoothService.pairedDevices

                    delegate: Rectangle {
                        id: btRow
                        required property var modelData
                        readonly property bool isWorking: BluetoothService.busyMac === btRow.modelData.mac
                        width: btList.width
                        height: Math.round(Theme.hubActionRowHeight * Config.uiScale)
                        radius: Theme.radiusSm
                        color: btRow.modelData.connected
                            ? Theme.hubAccentPillBg
                            : (btRowMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground)
                        border.width: Theme.borderWidth
                        border.color: btRow.modelData.connected ? Theme.hubAccentPillBorder : Theme.glassBorderSubtle
                        clip: true

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            ControlGlyph {
                                name: "bluetooth"
                                size: Math.round(Theme.iconSize * Config.uiScale)
                                strokeColor: btRow.modelData.connected ? Theme.surfaceAccent : Theme.textSecondary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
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
                                    color: btRow.modelData.connected ? Theme.surfaceAccent : Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                }
                            }

                            Text {
                                visible: BluetoothService.powered && !btRow.isWorking
                                text: btRow.modelData.connected ? "Desconectar" : "Conectar"
                                renderType: Text.NativeRendering
                                color: btRow.modelData.connected ? Theme.surfaceAccent : Theme.textSecondary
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
