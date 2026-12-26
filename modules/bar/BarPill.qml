import QtQuick
import Quickshell
import "../../config"
import "../../theme"

Rectangle {
    id: root

    default property alias content: innerContainer.data

    property var hostWindow: null
    property bool interactive: true
    property bool active: false
    property bool subtle: false
    property real horizontalPadding: Math.round(Theme.pillPaddingHorizontal * Config.uiScale)
    property string tooltipText: ""

    signal clicked()
    signal middleClicked()
    signal wheelScrolled(real angleDeltaY)

    readonly property bool hovered: mouseArea.containsMouse

    implicitHeight: Math.round(Theme.pillHeight * Config.uiScale)
    implicitWidth: Math.round(innerContainer.implicitWidth + horizontalPadding * 2)
    radius: Theme.radiusPill

    color: {
        if (root.active)
            return Theme.pillActiveBackground;
        if (root.interactive && root.hovered)
            return Theme.pillHoverBackground;
        if (root.subtle)
            return Theme.transparent;
        return Theme.pillBackground;
    }

    border.width: (root.subtle && !(root.interactive && root.hovered) && !root.active) ? 0 : Theme.borderWidth
    border.color: ((root.interactive && root.hovered) || root.active) ? Theme.borderStrong : Theme.borderSubtle

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }
    Behavior on border.color {
        ColorAnimation { duration: Theme.animFast }
    }

    Item {
        id: innerContainer
        anchors.centerIn: parent
        implicitWidth: childrenRect.width
        implicitHeight: childrenRect.height
        width: implicitWidth
        height: implicitHeight
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.interactive || root.tooltipText.length > 0
        hoverEnabled: true
        acceptedButtons: root.interactive ? (Qt.LeftButton | Qt.MiddleButton) : Qt.NoButton
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor

        onClicked: function(mouse) {
            if (!root.interactive)
                return;
            if (mouse.button === Qt.MiddleButton)
                root.middleClicked();
            else if (mouse.button === Qt.LeftButton)
                root.clicked();
        }
        onWheel: function(wheel) {
            if (root.interactive && wheel.angleDelta.y !== 0) {
                root.wheelScrolled(wheel.angleDelta.y);
                wheel.accepted = true;
            }
        }
    }

    PopupWindow {
        visible: root.hostWindow !== null && root.hostWindow.screen !== null && root.tooltipText.length > 0 && root.hovered
        color: Theme.transparent
        implicitWidth: Math.round(tipText.implicitWidth + Math.round(16 * Config.uiScale))
        implicitHeight: Math.round(tipText.implicitHeight + Math.round(10 * Config.uiScale))

        anchor.window: root.hostWindow
        anchor.item: root
        anchor.edges: Config.barPosition === "bottom" ? Edges.Top : Edges.Bottom
        anchor.gravity: Config.barPosition === "bottom" ? Edges.Top : Edges.Bottom
        anchor.adjustment: PopupAdjustment.Slide
        anchor.margins.top: Config.barPosition === "bottom" ? 0 : Math.round(Theme.spacingSm * Config.uiScale)
        anchor.margins.bottom: Config.barPosition === "bottom" ? Math.round(Theme.spacingSm * Config.uiScale) : 0

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusSm
            color: Theme.popupBackground
            border.width: Theme.borderWidth
            border.color: Theme.borderStrong

            Text {
                id: tipText
                anchors.centerIn: parent
                text: root.tooltipText
                renderType: Text.NativeRendering
                color: Theme.textPrimary
                font.family: Theme.monoFamily
                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
            }
        }
    }
}
