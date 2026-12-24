import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../config"
import "../../services"
import "../../theme"

PopupWindow {
    id: root

    property var barWindow: null
    property Item anchorItem: null
    property bool open: false

    // "" | "reboot" | "poweroff"
    property string pendingAction: ""

    signal closeRequested()

    visible: root.open
    color: Theme.transparent
    implicitWidth: Math.round(230 * Config.uiScale)
    implicitHeight: card.implicitHeight

    anchor.window: root.barWindow
    anchor.item: root.anchorItem
    anchor.edges: Config.barPosition === "bottom" ? Edges.Top : Edges.Bottom
    anchor.gravity: Config.barPosition === "bottom" ? Edges.Top : Edges.Bottom
    anchor.adjustment: PopupAdjustment.Slide
    anchor.margins.top: Config.barPosition === "bottom" ? 0 : Math.round(Theme.popupGap * Config.uiScale)
    anchor.margins.bottom: Config.barPosition === "bottom" ? Math.round(Theme.popupGap * Config.uiScale) : 0

    onOpenChanged: {
        root.pendingAction = "";
        if (root.open)
            card.forceActiveFocus();
    }

    function executeConfirmedAction() {
        const action = root.pendingAction;
        root.pendingAction = "";
        root.closeRequested();
        if (action === "reboot") {
            SystemService.rebootSystem();
        } else if (action === "poweroff") {
            SystemService.powerOffSystem();
        }
    }

    Rectangle {
        id: card
        width: root.implicitWidth
        implicitHeight: layout.implicitHeight + Math.round(Theme.popupPadding * Config.uiScale) * 2
        radius: Theme.radiusLg
        color: Theme.popupBackground
        border.width: Theme.borderWidth
        border.color: Theme.borderStrong
        focus: true

        Keys.onEscapePressed: {
            if (root.pendingAction.length > 0)
                root.pendingAction = "";
            else
                root.closeRequested();
        }

        ColumnLayout {
            id: layout
            anchors.fill: parent
            anchors.margins: Math.round(Theme.popupPadding * Config.uiScale)
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            // Vista principal de acciones
            ColumnLayout {
                visible: root.pendingAction.length === 0
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                Text {
                    text: "Sesión"
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    font.weight: Font.Medium
                    Layout.bottomMargin: Math.round(2 * Config.uiScale)
                }

                // Bloquear
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(34 * Config.uiScale)
                    radius: Theme.radiusMd
                    color: lockMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated
                    border.width: Theme.borderWidth
                    border.color: lockMouse.containsMouse ? Theme.borderStrong : Theme.borderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        IconGlyph {
                            name: "lock"
                            size: Math.round(Theme.iconSize * Config.uiScale)
                            strokeColor: Theme.textPrimary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Bloquear"
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                        }
                    }

                    MouseArea {
                        id: lockMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.closeRequested();
                            SystemService.lockSession();
                        }
                    }
                }

                // Reiniciar
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(34 * Config.uiScale)
                    radius: Theme.radiusMd
                    color: rebootMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated
                    border.width: Theme.borderWidth
                    border.color: rebootMouse.containsMouse ? Theme.borderStrong : Theme.borderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        IconGlyph {
                            name: "reboot"
                            size: Math.round(Theme.iconSize * Config.uiScale)
                            strokeColor: Theme.textPrimary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Reiniciar"
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                        }
                    }

                    MouseArea {
                        id: rebootMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pendingAction = "reboot"
                    }
                }

                // Apagar
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(34 * Config.uiScale)
                    radius: Theme.radiusMd
                    color: powerMouse.containsMouse ? Theme.dangerSurface : Theme.surfaceElevated
                    border.width: Theme.borderWidth
                    border.color: powerMouse.containsMouse ? Theme.dangerBorder : Theme.borderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        IconGlyph {
                            name: "power"
                            size: Math.round(Theme.iconSize * Config.uiScale)
                            strokeColor: powerMouse.containsMouse ? Theme.danger : Theme.textPrimary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Apagar"
                            color: powerMouse.containsMouse ? Theme.danger : Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                        }
                    }

                    MouseArea {
                        id: powerMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pendingAction = "poweroff"
                    }
                }
            }

            // Vista de confirmación antes de reiniciar o apagar
            ColumnLayout {
                visible: root.pendingAction.length > 0
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: root.pendingAction === "reboot"
                        ? "¿Confirmar reinicio del equipo?"
                        : "¿Confirmar apagado del equipo?"
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                    font.weight: Font.Medium
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(32 * Config.uiScale)
                        radius: Theme.radiusMd
                        color: cancelMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated
                        border.width: Theme.borderWidth
                        border.color: Theme.borderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: "Cancelar"
                            color: Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        }

                        MouseArea {
                            id: cancelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.pendingAction = ""
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(32 * Config.uiScale)
                        radius: Theme.radiusMd
                        color: confirmMouse.containsMouse ? Theme.danger : Theme.dangerSurface
                        border.width: Theme.borderWidth
                        border.color: Theme.dangerBorder

                        Text {
                            anchors.centerIn: parent
                            text: "Confirmar"
                            color: confirmMouse.containsMouse ? Theme.textPrimary : Theme.danger
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: confirmMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.executeConfirmedAction()
                        }
                    }
                }
            }
        }
    }
}
