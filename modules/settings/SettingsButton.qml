import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../theme"
import "../controlcenter"

Rectangle {
    id: root

    property string text: ""
    property string iconName: ""
    property bool primary: false
    property bool danger: false
    property bool busy: false
    property int buttonHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)

    signal clicked()

    implicitHeight: root.buttonHeight
    implicitWidth: Math.round(btnContent.implicitWidth + Math.round(22 * Config.uiScale))
    radius: Theme.radiusSm
    opacity: (root.enabled && !root.busy) ? 1.0 : Theme.mutedOpacity
    color: {
        if (root.danger)
            return btnMouse.containsMouse ? Theme.danger : Theme.dangerSurface;
        if (root.primary)
            return btnMouse.containsMouse ? Theme.accentSoft : Theme.surfaceAccent;
        return btnMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground;
    }
    border.width: Theme.borderWidth
    border.color: {
        if (root.danger)
            return Theme.dangerBorder;
        if (root.primary)
            return Theme.surfaceAccent;
        return btnMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle;
    }

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }
    Behavior on border.color {
        ColorAnimation { duration: Theme.animFast }
    }

    RowLayout {
        id: btnContent
        anchors.centerIn: parent
        spacing: Math.round(Theme.spacingXs * Config.uiScale)

        ControlGlyph {
            visible: root.iconName.length > 0
            name: root.iconName
            size: Math.round(12 * Config.uiScale)
            strokeColor: {
                if (root.danger)
                    return btnMouse.containsMouse ? Theme.background : Theme.danger;
                if (root.primary)
                    return Theme.textInverse;
                return Theme.textPrimary;
            }
        }

        Text {
            visible: root.text.length > 0
            text: root.text
            renderType: Text.NativeRendering
            color: {
                if (root.danger)
                    return btnMouse.containsMouse ? Theme.background : Theme.danger;
                if (root.primary)
                    return Theme.textInverse;
                return Theme.textPrimary;
            }
            font.family: Theme.fontFamily
            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
            font.weight: (root.primary || root.danger) ? Font.DemiBold : Font.Medium
        }
    }

    MouseArea {
        id: btnMouse
        anchors.fill: parent
        enabled: root.enabled && !root.busy
        hoverEnabled: enabled
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
