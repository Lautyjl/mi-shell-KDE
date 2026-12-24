import QtQuick
import "../../config"
import "../../services"
import "../../theme"

Item {
    id: root

    // Modo compacto para la cápsula de la barra (5 barras) o completo para MusicPopup (16 barras)
    property bool compact: false
    property color barColor: Theme.surfaceAccent
    property color idleColor: Theme.borderStrong
    property bool centered: true

    readonly property var sourceLevels: root.compact
        ? AudioVisualizerService.miniLevels
        : AudioVisualizerService.levels
    readonly property int count: root.compact
        ? AudioVisualizerService.miniBarCount
        : AudioVisualizerService.barCount
    readonly property int barWidth: Math.round((root.compact ? Theme.vizMiniBarWidth : Theme.vizBarWidth) * Config.uiScale)
    readonly property int barGap: Math.round((root.compact ? Theme.vizMiniBarGap : Theme.vizBarGap) * Config.uiScale)
    readonly property int vizHeight: Math.round((root.compact ? Theme.vizMiniHeight : Theme.vizPopupHeight) * Config.uiScale)
    readonly property int minBarHeight: Math.round((root.compact ? 2 : 3) * Config.uiScale)

    implicitWidth: root.count * root.barWidth + Math.max(0, root.count - 1) * root.barGap
    implicitHeight: root.vizHeight

    Row {
        id: barsRow
        anchors.fill: parent
        spacing: root.barGap

        Repeater {
            model: root.count

            Item {
                id: slot
                required property int index

                readonly property real level: {
                    const arr = root.sourceLevels;
                    if (!arr || slot.index >= arr.length)
                        return 0.0;
                    const v = Number(arr[slot.index]);
                    return Number.isFinite(v) ? Math.max(0.0, Math.min(1.0, v)) : 0.0;
                }
                readonly property int targetHeight: Math.round(Math.max(
                    root.minBarHeight,
                    Math.min(root.vizHeight, slot.level * root.vizHeight)
                ))

                width: root.barWidth
                height: root.vizHeight

                Rectangle {
                    width: root.barWidth
                    height: slot.targetHeight
                    anchors.verticalCenter: root.centered ? parent.verticalCenter : undefined
                    anchors.bottom: root.centered ? undefined : parent.bottom
                    radius: Theme.radiusPill
                    color: (MediaService.isPlaying && AudioVisualizerService.active)
                        ? root.barColor
                        : root.idleColor
                    opacity: (MediaService.isPlaying && AudioVisualizerService.active)
                        ? (0.45 + 0.55 * slot.level)
                        : Theme.mutedOpacity

                    Behavior on height {
                        enabled: Theme.animationsEnabled
                        NumberAnimation {
                            duration: Theme.animFast > 0 ? Math.min(60, Theme.animFast) : 0
                            easing.type: Easing.OutQuad
                        }
                    }

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }
                }
            }
        }
    }
}
