import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../config"
import "../../services"
import "../../theme"

Rectangle {
    id: root

    required property var notificationData

    readonly property bool isCritical: root.notificationData.urgency === "critical"
    readonly property bool isLow: root.notificationData.urgency === "low"
    readonly property int entryId: Number(root.notificationData.entryId || -1)
    readonly property int baseTimeoutMs: Number(root.notificationData.timeoutMs || 0)
    readonly property bool autoExpire: root.baseTimeoutMs > 0
    readonly property bool hasActions: Array.isArray(root.notificationData.actions) && root.notificationData.actions.length > 0
    readonly property real progress: NotificationService.popupProgress(root.entryId)
    readonly property bool isPaused: hoverHandler.hovered || NotificationService.popupIsHovered(root.entryId)

    property int _lastEntryId: -1
    property bool _wasHovered: false
    property real enterProgress: 0.0

    Component.onCompleted: {
        root._lastEntryId = root.entryId;
        root.enterProgress = 1.0;
        if (hoverHandler.hovered) {
            root._wasHovered = true;
            NotificationService.setPopupHovered(root.entryId, true);
        }
    }

    Component.onDestruction: {
        if (root._wasHovered && root._lastEntryId >= 0)
            NotificationService.setPopupHovered(root._lastEntryId, false);
    }

    onEntryIdChanged: {
        if (root._wasHovered && root._lastEntryId >= 0 && root._lastEntryId !== root.entryId)
            NotificationService.setPopupHovered(root._lastEntryId, false);
        root._lastEntryId = root.entryId;
        root._wasHovered = hoverHandler.hovered;
        if (hoverHandler.hovered)
            NotificationService.setPopupHovered(root.entryId, true);
    }

    Behavior on enterProgress {
        NumberAnimation {
            duration: Theme.animNormal
            easing.type: Easing.OutCubic
        }
    }

    HoverHandler {
        id: hoverHandler
        onHoveredChanged: {
            root._wasHovered = hoverHandler.hovered;
            NotificationService.setPopupHovered(root.entryId, hoverHandler.hovered);
        }
    }

    implicitWidth: Math.round(Theme.notifWidth * Config.uiScale)
    implicitHeight: Math.round(contentCol.implicitHeight + Math.round(Theme.spacingMd * Config.uiScale) * 2 + (root.autoExpire ? Math.round(Theme.notifProgressHeight * Config.uiScale) : 0))
    radius: Theme.radiusMd
    color: hoverHandler.hovered ? Theme.glassCardHoverBackground : Theme.glassSurface
    border.width: Theme.borderWidth
    border.color: root.isCritical
        ? Theme.dangerBorder
        : (hoverHandler.hovered ? Theme.glassBorderStrong : Theme.glassBorderSubtle)
    clip: true
    opacity: root.enterProgress
    transform: Translate {
        x: Theme.animationsEnabled
            ? Math.round((1.0 - root.enterProgress) * Theme.animSlideOffset * 2 * Config.uiScale)
            : 0
    }

    Behavior on color {
        ColorAnimation { duration: Theme.animFast }
    }

    // Franja lateral sutil únicamente en urgencia crítica
    Rectangle {
        visible: root.isCritical
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Math.round(Theme.notifUrgencyBarWidth * Config.uiScale)
        color: Theme.danger
    }

    // Clic en el cuerpo de la notificación para descartarla
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: NotificationService.dismissPopup(root.notificationData.entryId)
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Math.round(Theme.spacingMd * Config.uiScale)
        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale) + (root.isCritical ? Math.round(Theme.notifUrgencyBarWidth * Config.uiScale) : 0)
        spacing: Math.round(Theme.spacingSm * Config.uiScale)

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(Theme.spacingMd * Config.uiScale)

            // Icono de la aplicación o inicial
            Item {
                Layout.alignment: Qt.AlignTop
                implicitWidth: Math.round(Theme.notifIconSize * Config.uiScale)
                implicitHeight: Math.round(Theme.notifIconSize * Config.uiScale)

                IconImage {
                    anchors.fill: parent
                    visible: root.notificationData.iconSource.length > 0
                    source: root.notificationData.iconSource
                    asynchronous: true
                    mipmap: true
                    backer.cache: true
                }

                Rectangle {
                    anchors.fill: parent
                    visible: root.notificationData.iconSource.length === 0
                    radius: Theme.radiusSm
                    color: root.isCritical ? Theme.dangerSurface : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: root.isCritical ? Theme.dangerBorder : Theme.glassBorderSubtle

                    Text {
                        anchors.centerIn: parent
                        text: root.notificationData.initial || "N"
                        renderType: Text.NativeRendering
                        color: root.isCritical ? Theme.danger : Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                        font.weight: Font.DemiBold
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(2 * Config.uiScale)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                    Text {
                        Layout.fillWidth: true
                        text: root.notificationData.appName
                        renderType: Text.NativeRendering
                        color: root.isCritical ? Theme.danger : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Text {
                        text: root.notificationData.timeText
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }

                    Rectangle {
                        implicitWidth: Math.round(18 * Config.uiScale)
                        implicitHeight: Math.round(18 * Config.uiScale)
                        radius: Theme.radiusSm
                        color: closeMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                        NotificationGlyph {
                            anchors.centerIn: parent
                            name: "close"
                            size: Math.round(10 * Config.uiScale)
                            strokeColor: closeMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                        }

                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NotificationService.dismissPopup(root.notificationData.entryId)
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.notificationData.summary
                    renderType: Text.NativeRendering
                    color: root.isLow ? Theme.textSecondary : Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                Text {
                    visible: root.notificationData.body.length > 0
                    Layout.fillWidth: true
                    text: root.notificationData.body
                    renderType: Text.NativeRendering
                    color: Theme.textSecondary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                    maximumLineCount: 3
                }
            }
        }

        // Botones de acción reales cuando la notificación los provee
        Flow {
            visible: root.hasActions
            Layout.fillWidth: true
            spacing: Math.round(Theme.spacingXs * Config.uiScale)

            Repeater {
                model: root.notificationData.actions

                Rectangle {
                    id: actionBtn
                    required property var modelData
                    implicitHeight: Math.round(Theme.notifActionHeight * Config.uiScale)
                    implicitWidth: Math.round(actionLabel.implicitWidth + Math.round(18 * Config.uiScale))
                    radius: Theme.radiusSm
                    color: actionMouse.containsMouse ? Theme.glassCardActiveBackground : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: actionMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Text {
                        id: actionLabel
                        anchors.centerIn: parent
                        text: actionBtn.modelData.text
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: actionMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: NotificationService.invokeAction(
                            root.notificationData.entryId,
                            actionBtn.modelData.identifier
                        )
                    }
                }
            }
        }
    }

    // Barra discreta de tiempo restante (se congela al pasar el mouse por encima)
    Rectangle {
        visible: root.autoExpire
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.round(Theme.notifProgressHeight * Config.uiScale)
        color: Theme.glassTrackBackground

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.round(parent.width * root.progress)
            color: root.isCritical ? Theme.danger : Theme.surfaceAccent
            opacity: root.isPaused ? Theme.mutedOpacity : 0.72
        }
    }
}
