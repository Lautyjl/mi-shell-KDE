import QtQuick
import "../../config"
import "../../theme"

Rectangle {
    id: root

    property bool checked: false

    signal toggled(bool nextValue)

    readonly property int switchW: Math.round(Theme.settingsSwitchWidth * Config.uiScale)
    readonly property int switchH: Math.round(Theme.settingsSwitchHeight * Config.uiScale)
    readonly property int thumbSize: Math.round(Theme.settingsSwitchThumbSize * Config.uiScale)
    readonly property int thumbInset: Math.round((switchH - thumbSize) / 2)

    implicitWidth: root.switchW
    implicitHeight: root.switchH
    width: root.switchW
    height: root.switchH
    radius: Theme.radiusPill
    opacity: root.enabled ? 1.0 : Theme.mutedOpacity
    color: root.checked ? Theme.surfaceAccent : Theme.surfaceHover
    border.width: Theme.borderWidth
    border.color: root.checked
        ? Theme.surfaceAccent
        : (switchMouse.containsMouse ? Theme.borderStrong : Theme.borderSubtle)

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }
    Behavior on border.color {
        ColorAnimation { duration: Theme.animFast }
    }

    Rectangle {
        width: root.thumbSize
        height: root.thumbSize
        radius: Theme.radiusPill
        y: root.thumbInset
        x: Math.round(root.checked ? (root.switchW - root.thumbSize - root.thumbInset) : root.thumbInset)
        color: root.checked ? Theme.textInverse : Theme.textSecondary

        Behavior on x {
            NumberAnimation {
                duration: Theme.animFast
                easing.type: Easing.OutCubic
            }
        }
        Behavior on color {
            ColorAnimation { duration: Theme.animFast }
        }
    }

    MouseArea {
        id: switchMouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: enabled
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.toggled(!root.checked)
    }
}
