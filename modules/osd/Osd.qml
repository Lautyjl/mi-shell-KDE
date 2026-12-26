import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"
import "../controlcenter"

PanelWindow {
    id: root

    property var targetScreen: null
    property var barWindow: null

    readonly property bool isVisibleState: Config.enableOsd && !Config.enableDynamicIsland && OsdService.active
    property real openProgress: root.isVisibleState ? 1.0 : 0.0

    Behavior on openProgress {
        NumberAnimation {
            duration: root.isVisibleState ? Theme.animNormal : Theme.animFast
            easing.type: Easing.OutCubic
        }
    }

    readonly property int cardWidth: Math.round(Theme.osdWidth * Config.uiScale)
    readonly property int cardHeight: Math.round(Theme.osdHeight * Config.uiScale)
    readonly property int bottomOffset: {
        const base = Math.round(Theme.osdBottomMargin * Config.uiScale);
        if (Config.barPosition === "bottom" && root.barWindow)
            return root.barWindow.popupEdgeOffset + Math.round(Theme.spacingLg * Config.uiScale);
        return base;
    }

    readonly property var effectiveScreen: root.targetScreen ? root.targetScreen : (root.barWindow ? root.barWindow.screen : null)

    screen: root.effectiveScreen
    visible: root.effectiveScreen !== null && (root.isVisibleState || root.openProgress > 0.001)
    color: Theme.transparent
    exclusionMode: ExclusionMode.Ignore

    anchors {
        bottom: true
    }

    margins {
        bottom: root.bottomOffset
    }

    implicitWidth: root.cardWidth
    implicitHeight: root.cardHeight + Math.round(Theme.animSlideOffset * Config.uiScale)

    // Totalmente transparente al mouse y sin robar foco de teclado
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mi-shell-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        id: card
        width: root.cardWidth
        height: root.cardHeight
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        radius: Theme.radiusLg
        color: Theme.glassSurface
        border.width: Theme.borderWidth
        border.color: Theme.glassBorderStrong
        opacity: root.openProgress
        scale: Theme.animationsEnabled ? (0.95 + 0.05 * root.openProgress) : 1.0
        transform: Translate {
            y: Theme.animationsEnabled
                ? Math.round((1.0 - root.openProgress) * Theme.animSlideOffset * Config.uiScale)
                : 0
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

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Math.round(Theme.spacingLg * Config.uiScale)
            anchors.rightMargin: Math.round(Theme.spacingLg * Config.uiScale)
            spacing: Math.round(Theme.spacingMd * Config.uiScale)

            Rectangle {
                implicitWidth: Math.round(Theme.controlCenterIconBadgeSize * Config.uiScale)
                implicitHeight: Math.round(Theme.controlCenterIconBadgeSize * Config.uiScale)
                radius: Theme.radiusPill
                color: OsdService.muted ? Theme.glassCardBackground : Theme.accentSubtle
                border.width: Theme.borderWidth
                border.color: OsdService.muted ? Theme.glassBorderSubtle : Theme.accentBorder

                ControlGlyph {
                    anchors.centerIn: parent
                    name: OsdService.iconName
                    size: Math.round(Theme.osdIconSize * Config.uiScale)
                    strokeColor: OsdService.muted ? Theme.textMuted : Theme.surfaceAccent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Text {
                        Layout.fillWidth: true
                        text: OsdService.label
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Text {
                        text: OsdService.valueText
                        renderType: Text.NativeRendering
                        color: OsdService.muted ? Theme.textMuted : Theme.textSecondary
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        font.weight: Font.DemiBold
                    }
                }

                Rectangle {
                    id: track
                    Layout.fillWidth: true
                    implicitHeight: Math.round(Theme.osdBarHeight * Config.uiScale)
                    radius: Theme.radiusPill
                    color: Theme.glassTrackBackground
                    clip: true

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.round(track.width * Math.max(0.0, Math.min(1.0, OsdService.value)))
                        radius: Theme.radiusPill
                        color: OsdService.muted ? Theme.textMuted : Theme.surfaceAccent

                        Behavior on width {
                            NumberAnimation {
                                duration: Theme.animFast
                                easing.type: Easing.OutCubic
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
}
