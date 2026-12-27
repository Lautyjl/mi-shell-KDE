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
    readonly property bool isPaused: hoverHandler.hovered
    readonly property string progressKey: [
        root.entryId,
        root.baseTimeoutMs,
        String(root.notificationData.timestamp || 0),
        String(root.notificationData.summary || ""),
        String(root.notificationData.body || "")
    ].join("|")

    property int _lastEntryId: -1
    property bool _wasHovered: false
    property bool _progressPendingStart: false
    property real enterProgress: 0.0

    function _syncProgressAnimation() {
        progressAnim.stop();
        root._progressPendingStart = false;
        if (!root.autoExpire || root.baseTimeoutMs <= 0) {
            progressScale.xScale = 0.0;
            return;
        }
        const remaining = NotificationService.popupRemainingMs(root.entryId);
        const startRatio = Math.max(0.0, Math.min(1.0, remaining / root.baseTimeoutMs));
        progressScale.xScale = startRatio;
        if (remaining > 0) {
            progressAnim.from = startRatio;
            progressAnim.to = 0.0;
            progressAnim.duration = Math.max(1, remaining);
            if (root.isPaused)
                root._progressPendingStart = true;
            else
                progressAnim.start();
        }
    }

    Component.onCompleted: {
        root._lastEntryId = root.entryId;
        root.enterProgress = 1.0;
        if (hoverHandler.hovered) {
            root._wasHovered = true;
            NotificationService.setPopupHovered(root.entryId, true);
        }
        root._syncProgressAnimation();
    }

    Component.onDestruction: {
        progressAnim.stop();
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

    onProgressKeyChanged: {
        root._syncProgressAnimation();
    }

    onIsPausedChanged: {
        if (root.isPaused) {
            if (progressAnim.running && !progressAnim.paused)
                progressAnim.pause();
        } else if (root._progressPendingStart && root.autoExpire) {
            root._progressPendingStart = false;
            progressAnim.start();
        } else if (progressAnim.paused) {
            progressAnim.resume();
        }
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

    Behavior on border.color {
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
        z: 1
    }

    // Clic en toda la tarjeta para activar la notificación (default + foco KWin)
    MouseArea {
        anchors.fill: parent
        z: 0
        cursorShape: Qt.PointingHandCursor
        onClicked: NotificationService.activateNotification(root.notificationData.entryId)
    }

    ColumnLayout {
        id: contentCol
        z: 2
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Math.round(Theme.spacingMd * Config.uiScale)
        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale) + (root.isCritical ? Math.round(Theme.notifUrgencyBarWidth * Config.uiScale) : 0)
        spacing: Math.round(Theme.spacingSm * Config.uiScale)

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.minimumWidth: 0
            spacing: Math.round(Theme.spacingMd * Config.uiScale)

            // Icono de la aplicación o inicial
            Item {
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: Math.round(Theme.notifIconSize * Config.uiScale)
                Layout.preferredHeight: Math.round(Theme.notifIconSize * Config.uiScale)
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
                Layout.minimumWidth: 0
                spacing: Math.round(2 * Config.uiScale)

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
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
                        readonly property int closeBtnSize: Math.round(18 * Config.uiScale)
                        z: 10
                        Layout.fillHeight: false
                        Layout.preferredWidth: closeBtnSize
                        Layout.preferredHeight: closeBtnSize
                        Layout.maximumHeight: closeBtnSize
                        implicitWidth: closeBtnSize
                        implicitHeight: closeBtnSize
                        radius: Theme.radiusSm
                        color: closeMouse.containsMouse ? Theme.glassCardActiveBackground : Theme.transparent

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
                    Layout.minimumWidth: 0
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
                    Layout.minimumWidth: 0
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

        // Botones de acción reales cuando la notificación los provee (excluye "default")
        Flow {
            visible: root.hasActions
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.minimumWidth: 0
            spacing: Math.round(Theme.spacingXs * Config.uiScale)
            clip: true

            Repeater {
                model: root.notificationData.actions

                Rectangle {
                    id: actionBtn
                    required property var modelData
                    readonly property int actionH: Math.round(Theme.notifActionHeight * Config.uiScale)
                    height: actionH
                    width: Math.min(
                        Math.round(contentCol.width),
                        Math.round(actionLabel.implicitWidth + Math.round(18 * Config.uiScale))
                    )
                    implicitHeight: actionH
                    implicitWidth: width
                    radius: Theme.radiusSm
                    color: actionMouse.containsMouse ? Theme.glassCardActiveBackground : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: actionMouse.containsMouse ? Theme.accentBorder : Theme.glassBorderSubtle
                    clip: true

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Text {
                        id: actionLabel
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, Math.max(0, parent.width - Math.round(12 * Config.uiScale)))
                        horizontalAlignment: Text.AlignHCenter
                        text: actionBtn.modelData.text
                        renderType: Text.NativeRendering
                        color: actionMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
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
            id: progressFill
            anchors.fill: parent
            color: root.isCritical ? Theme.danger : Theme.surfaceAccent
            opacity: root.isPaused ? Theme.mutedOpacity : 0.72
            transform: Scale {
                id: progressScale
                origin.x: 0
                origin.y: 0
                xScale: 1.0
            }

            NumberAnimation {
                id: progressAnim
                target: progressScale
                property: "xScale"
                from: 1.0
                to: 0.0
                duration: Math.max(1, root.baseTimeoutMs)
                easing.type: Easing.Linear
            }
        }
    }
}
