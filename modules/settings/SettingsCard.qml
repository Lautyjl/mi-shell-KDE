import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../theme"

ColumnLayout {
    id: root

    property string title: ""
    property string badgeText: ""
    default property alias content: innerCol.data

    Layout.fillWidth: true
    spacing: Math.round(Theme.spacingSm * Config.uiScale)

    RowLayout {
        visible: root.title.length > 0 || root.badgeText.length > 0
        Layout.fillWidth: true
        Layout.leftMargin: Math.round(Theme.spacingXs * Config.uiScale)
        Layout.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
        spacing: Math.round(Theme.spacingSm * Config.uiScale)

        Text {
            visible: root.title.length > 0
            Layout.fillWidth: true
            text: root.title.toUpperCase()
            renderType: Text.NativeRendering
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
            font.weight: Font.DemiBold
            font.letterSpacing: 0.7
            elide: Text.ElideRight
        }

        Text {
            visible: root.badgeText.length > 0
            text: root.badgeText
            renderType: Text.NativeRendering
            color: Theme.textSecondary
            font.family: Theme.monoFamily
            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        implicitHeight: Math.round(innerCol.implicitHeight + Theme.borderWidth * 2)
        radius: Theme.radiusMd
        color: Theme.settingsSectionBg
        border.width: Theme.borderWidth
        border.color: Theme.settingsCardBorder
        clip: true

        // Brillo interior superior muy fino para dar relieve a cada tarjeta
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: Theme.borderWidth
            anchors.left: parent.left
            anchors.leftMargin: parent.radius
            anchors.right: parent.right
            anchors.rightMargin: parent.radius
            height: Theme.borderWidth
            color: Theme.settingsCardInnerTop
        }

        ColumnLayout {
            id: innerCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: Theme.borderWidth
            spacing: 0
        }
    }
}
