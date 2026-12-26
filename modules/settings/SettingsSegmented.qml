import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../theme"

Rectangle {
    id: root

    property var model: []
    property var currentValue: ""
    property bool monoFont: false
    property bool fillWidth: false

    signal optionSelected(var value)

    readonly property int pad: Math.round(Theme.settingsSegmentPadding * Config.uiScale)

    Layout.fillWidth: root.fillWidth
    implicitHeight: Math.round(Theme.settingsSegmentHeight * Config.uiScale) + root.pad * 2
    implicitWidth: Math.round(segRow.implicitWidth + root.pad * 2)
    radius: Theme.radiusPill
    color: Theme.settingsSegmentTrackBg
    border.width: Theme.borderWidth
    border.color: Theme.glassBorderSubtle

    RowLayout {
        id: segRow
        anchors.fill: parent
        anchors.margins: root.pad
        spacing: Math.round(2 * Config.uiScale)

        Repeater {
            model: root.model

            Rectangle {
                id: segBtn
                required property var modelData
                readonly property bool selected: {
                    if (typeof root.currentValue === "number" && typeof segBtn.modelData.value === "number")
                        return Math.abs(root.currentValue - segBtn.modelData.value) < 0.015;
                    return root.currentValue === segBtn.modelData.value;
                }

                Layout.fillWidth: root.fillWidth
                Layout.fillHeight: true
                implicitWidth: Math.round(segLabel.implicitWidth + Math.round(20 * Config.uiScale))
                implicitHeight: Math.round(Theme.settingsSegmentHeight * Config.uiScale)
                radius: Theme.radiusPill
                color: segBtn.selected
                    ? Theme.surfaceAccent
                    : (segMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)

                Behavior on color {
                    ColorAnimation { duration: Theme.animFast }
                }

                Text {
                    id: segLabel
                    anchors.centerIn: parent
                    text: segBtn.modelData.label
                    renderType: Text.NativeRendering
                    color: segBtn.selected ? Theme.textInverse : (segMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                    font.family: root.monoFont ? Theme.monoFamily : Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    font.weight: segBtn.selected ? Font.DemiBold : Font.Normal
                }

                MouseArea {
                    id: segMouse
                    anchors.fill: parent
                    enabled: root.enabled
                    hoverEnabled: enabled
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.optionSelected(segBtn.modelData.value)
                }
            }
        }
    }
}
