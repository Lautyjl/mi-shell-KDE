import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"

PanelWindow {
    id: root

    property var barWindow: null
    property Item anchorItem: null
    property bool open: false

    // "" | "reboot" | "poweroff"
    property string pendingAction: ""
    property real cardX: 0
    property real openProgress: root.open ? 1.0 : 0.0

    Behavior on openProgress {
        NumberAnimation {
            duration: root.open ? Theme.animNormal : Theme.animFast
            easing.type: Easing.OutCubic
        }
    }

    readonly property bool isBottom: Config.barPosition === "bottom"
    readonly property int cardWidth: Math.round(230 * Config.uiScale)
    readonly property int edgePad: Math.round(Theme.barMarginHorizontal * Config.uiScale)
    readonly property int cardGap: Math.round(Theme.popupGap * Config.uiScale)

    signal closeRequested()

    screen: root.barWindow ? root.barWindow.screen : null
    visible: root.open || root.openProgress > 0.001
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
    WlrLayershell.namespace: "mi-shell-session"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onOpenChanged: {
        root.pendingAction = "";
        if (root.open) {
            Qt.callLater(function() {
                root.updateCardPosition();
                card.forceActiveFocus();
            });
        }
    }

    onWidthChanged: {
        if (root.open)
            root.updateCardPosition();
    }

    function updateCardPosition() {
        if (!root.barWindow || !root.anchorItem || root.width <= 0)
            return;
        const pos = root.anchorItem.mapToItem(root.barWindow.contentItem, 0, 0);
        const rawX = pos.x + root.anchorItem.width - root.cardWidth;
        const maxX = Math.max(root.edgePad, root.width - root.cardWidth - root.edgePad);
        root.cardX = Math.max(root.edgePad, Math.min(maxX, Math.round(rawX)));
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

    // Capa invisible para cerrar al hacer clic afuera del popup
    MouseArea {
        id: clickAwayArea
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
            layout.implicitHeight + Math.round(Theme.popupPadding * Config.uiScale) * 2,
            Math.max(100, root.height - root.cardGap - root.edgePad)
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
            if (root.pendingAction.length > 0)
                root.pendingAction = "";
            else
                root.closeRequested();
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
            id: layout
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(Theme.popupPadding * Config.uiScale)
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            // Vista principal de acciones
            ColumnLayout {
                visible: root.pendingAction.length === 0
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                Text {
                    text: "Sesión"
                    renderType: Text.NativeRendering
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
                    color: lockMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: lockMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle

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
                            renderType: Text.NativeRendering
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
                    color: rebootMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: rebootMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle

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
                            renderType: Text.NativeRendering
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
                    color: powerMouse.containsMouse ? Theme.dangerSurface : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: powerMouse.containsMouse ? Theme.dangerBorder : Theme.glassBorderSubtle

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
                            renderType: Text.NativeRendering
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
                    renderType: Text.NativeRendering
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
                        color: cancelMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: Theme.glassBorderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: "Cancelar"
                            renderType: Text.NativeRendering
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
                            renderType: Text.NativeRendering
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
