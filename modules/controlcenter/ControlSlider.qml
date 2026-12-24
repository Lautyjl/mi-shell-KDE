import QtQuick
import "../../config"
import "../../theme"

Item {
    id: root

    property real value: 0.0
    property bool muted: false

    signal valueEdited(real newValue)

    readonly property real clampedValue: Math.max(0, Math.min(1, root.value))
    readonly property int trackH: Math.round(Theme.controlCenterSliderHeight * Config.uiScale)
    readonly property int thumbSize: Math.round(Theme.controlCenterThumbSize * Config.uiScale)
    readonly property int fillWidth: Math.round(track.width * root.clampedValue)

    implicitHeight: Math.round(Theme.controlCenterSliderHitHeight * Config.uiScale)
    implicitWidth: Math.round(140 * Config.uiScale)
    opacity: root.enabled ? 1.0 : Theme.mutedOpacity

    Rectangle {
        id: track
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: root.trackH
        radius: Theme.radiusPill
        color: Theme.surfaceHover

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.max(0, Math.min(parent.width, root.fillWidth))
            radius: Theme.radiusPill
            color: root.muted ? Theme.textMuted : Theme.surfaceAccent
        }
    }

    Rectangle {
        width: root.thumbSize
        height: root.thumbSize
        radius: Theme.radiusPill
        color: root.muted ? Theme.textSecondary : Theme.surfaceAccent
        border.width: Theme.borderWidth
        border.color: Theme.borderStrong
        x: Math.round(Math.max(0, Math.min(track.width - width, root.fillWidth - width / 2)))
        anchors.verticalCenter: track.verticalCenter
        scale: sliderMouse.pressed ? 1.12 : (sliderMouse.containsMouse ? 1.06 : 1.0)

        Behavior on scale {
            NumberAnimation {
                duration: Theme.animFast
                easing.type: Easing.OutCubic
            }
        }
    }

    MouseArea {
        id: sliderMouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: enabled
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

        function emitAt(mx) {
            const frac = Math.max(0, Math.min(1, mx / Math.max(1, width)));
            root.valueEdited(frac);
        }

        onPressed: function(mouse) { emitAt(mouse.x); }
        onPositionChanged: function(mouse) {
            if (pressed)
                emitAt(mouse.x);
        }
        onWheel: function(wheel) {
            if (wheel.angleDelta.y !== 0) {
                const step = wheel.angleDelta.y > 0 ? Config.volumeStep : -Config.volumeStep;
                root.valueEdited(Math.max(0, Math.min(1, root.clampedValue + step)));
                wheel.accepted = true;
            }
        }
    }
}
