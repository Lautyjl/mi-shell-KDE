import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../../config"
import "../../services"
import "../../theme"

PanelWindow {
    id: root

    property var targetScreen: null
    property var barWindow: null
    property bool open: NotificationService.historyOpen
    property real openProgress: root.open ? 1.0 : 0.0

    Behavior on openProgress {
        NumberAnimation {
            duration: root.open ? Theme.animNormal : Theme.animFast
            easing.type: Easing.OutCubic
        }
    }

    readonly property bool isBottom: Config.barPosition === "bottom"
    readonly property int cardWidth: Math.round(Theme.notifHistoryWidth * Config.uiScale)
    readonly property int edgePad: Math.round(Theme.barMarginHorizontal * Config.uiScale)
    readonly property int cardGap: Math.round(Theme.popupGap * Config.uiScale)
    readonly property int maxCardHeight: Math.min(
        Math.round(Theme.notifHistoryMaxHeight * Config.uiScale),
        Math.max(Math.round(240 * Config.uiScale), root.height - root.cardGap - root.edgePad)
    )

    signal closeRequested()

    readonly property var effectiveScreen: root.targetScreen ? root.targetScreen : (root.barWindow ? root.barWindow.screen : null)

    screen: root.effectiveScreen
    visible: root.effectiveScreen !== null && (root.open || root.openProgress > 0.001)
    color: Theme.transparent
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    margins {
        top: root.isBottom ? 0 : (root.barWindow ? root.barWindow.popupEdgeOffset : 0)
        bottom: root.isBottom ? (root.barWindow ? root.barWindow.popupEdgeOffset : 0) : 0
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mi-shell-notifications-history"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onEffectiveScreenChanged: {
        if (!root.effectiveScreen && root.open)
            root.closeRequested();
    }

    onOpenChanged: {
        if (root.open) {
            NotificationService.refreshDaemonStatus();
            Qt.callLater(function() {
                card.forceActiveFocus();
            });
        }
    }

    // Cierre al hacer clic afuera
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.closeRequested()
    }

    Rectangle {
        id: card
        x: Math.round(Math.max(root.edgePad, root.width - width - root.edgePad))
        y: Math.round(root.isBottom
            ? Math.max(root.edgePad, root.height - height - root.cardGap)
            : root.cardGap)
        width: root.cardWidth
        height: Math.round(Math.min(
            Math.max(Math.round(180 * Config.uiScale), mainCol.implicitHeight + Math.round(Theme.popupPadding * Config.uiScale) * 2),
            root.maxCardHeight
        ))
        radius: Theme.radiusLg
        color: Theme.glassSurface
        border.width: Theme.borderWidth
        border.color: Theme.glassBorderStrong
        focus: true
        clip: true
        opacity: root.openProgress
        scale: Theme.animationsEnabled ? (0.97 + 0.03 * root.openProgress) : 1.0
        transform: Translate {
            y: Theme.animationsEnabled
                ? Math.round((1.0 - root.openProgress) * (root.isBottom ? 1 : -1) * Theme.animSlideOffset * Config.uiScale)
                : 0
        }

        Keys.onEscapePressed: root.closeRequested()

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(Theme.popupPadding * Config.uiScale)
            spacing: Math.round(Theme.spacingMd * Config.uiScale)

            // Cabecera
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                NotificationGlyph {
                    name: Config.doNotDisturb ? "bell_off" : "bell"
                    size: Math.round((Theme.iconSize + 1) * Config.uiScale)
                    strokeColor: Config.doNotDisturb ? Theme.textMuted : Theme.textPrimary
                }

                Text {
                    Layout.fillWidth: true
                    text: "Notificaciones"
                    renderType: Text.NativeRendering
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeTitle * Config.uiScale)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                // Toggle rápido de No molestar
                Rectangle {
                    implicitHeight: Math.round(24 * Config.uiScale)
                    implicitWidth: Math.round(dndLabel.implicitWidth + Math.round(14 * Config.uiScale))
                    radius: Theme.radiusPill
                    color: Config.doNotDisturb ? Theme.surfaceAccent : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: Config.doNotDisturb ? Theme.surfaceAccent : Theme.glassBorderSubtle

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Text {
                        id: dndLabel
                        anchors.centerIn: parent
                        text: Config.doNotDisturb ? "No molestar" : "Silenciar"
                        renderType: Text.NativeRendering
                        color: Config.doNotDisturb ? Theme.textInverse : Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Config.toggleDoNotDisturb()
                    }
                }

                // Limpiar historial
                Rectangle {
                    id: clearBtn
                    readonly property bool canClear: NotificationService.history.length > 0
                    implicitHeight: Math.round(24 * Config.uiScale)
                    implicitWidth: Math.round(clearRow.implicitWidth + Math.round(12 * Config.uiScale))
                    radius: Theme.radiusSm
                    opacity: clearBtn.canClear ? 1.0 : Theme.mutedOpacity
                    color: (clearBtn.canClear && clearMouse.containsMouse) ? Theme.dangerSurface : Theme.transparent
                    border.width: Theme.borderWidth
                    border.color: (clearBtn.canClear && clearMouse.containsMouse) ? Theme.dangerBorder : Theme.borderSubtle

                    RowLayout {
                        id: clearRow
                        anchors.centerIn: parent
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        NotificationGlyph {
                            name: "trash"
                            size: Math.round(11 * Config.uiScale)
                            strokeColor: (clearBtn.canClear && clearMouse.containsMouse) ? Theme.danger : Theme.textSecondary
                        }

                        Text {
                            text: "Limpiar todo"
                            renderType: Text.NativeRendering
                            color: (clearBtn.canClear && clearMouse.containsMouse) ? Theme.danger : Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        enabled: clearBtn.canClear
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: NotificationService.clearHistory()
                    }
                }

                // Cerrar
                Rectangle {
                    implicitWidth: Math.round(24 * Config.uiScale)
                    implicitHeight: Math.round(24 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: closeHistMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                    NotificationGlyph {
                        anchors.centerIn: parent
                        name: "close"
                        size: Math.round(11 * Config.uiScale)
                        strokeColor: closeHistMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                    }

                    MouseArea {
                        id: closeHistMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.closeRequested()
                    }
                }
            }

            // Aviso discreto si el bus D-Bus está tomado por otro servicio (ej. plasmashell)
            Rectangle {
                visible: !NotificationService.daemonActive && NotificationService.conflictOwner.length > 0
                Layout.fillWidth: true
                implicitHeight: Math.round(conflictRow.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                radius: Theme.radiusSm
                color: Theme.dangerSurface
                border.width: Theme.borderWidth
                border.color: Theme.dangerBorder

                RowLayout {
                    id: conflictRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: `Bus en uso por ${NotificationService.conflictOwner}. Cedé las notificaciones desde Plasma para recibirlas aquí.`
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }

                    Rectangle {
                        implicitWidth: Math.round(24 * Config.uiScale)
                        implicitHeight: Math.round(24 * Config.uiScale)
                        radius: Theme.radiusSm
                        color: retryMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground

                        NotificationGlyph {
                            anchors.centerIn: parent
                            name: "refresh"
                            size: Math.round(11 * Config.uiScale)
                            strokeColor: Theme.textPrimary
                        }

                        MouseArea {
                            id: retryMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NotificationService.refreshDaemonStatus()
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.divider
            }

            // Lista de historial o estado vacío
            ListView {
                id: historyList
                Layout.fillWidth: true
                implicitHeight: Math.round(Math.min(
                    Math.max(Math.round(96 * Config.uiScale), contentHeight),
                    Math.round(Theme.notifHistoryMaxHeight * Config.uiScale) - Math.round(130 * Config.uiScale)
                ))
                clip: true
                spacing: Math.round(Theme.spacingSm * Config.uiScale)
                boundsBehavior: Flickable.StopAtBounds
                model: NotificationService.history

                delegate: Rectangle {
                    id: histRow
                    required property var modelData
                    readonly property bool isCritical: histRow.modelData.urgency === "critical"

                    width: historyList.width
                    height: Math.round(rowContent.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                    radius: Theme.radiusMd
                    color: rowHover.hovered ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: histRow.isCritical ? Theme.dangerBorder : Theme.glassBorderSubtle

                    HoverHandler {
                        id: rowHover
                    }

                    RowLayout {
                        id: rowContent
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        Item {
                            Layout.alignment: Qt.AlignTop
                            implicitWidth: Math.round((Theme.notifIconSize - 4) * Config.uiScale)
                            implicitHeight: Math.round((Theme.notifIconSize - 4) * Config.uiScale)

                            IconImage {
                                anchors.fill: parent
                                visible: histRow.modelData.iconSource.length > 0
                                source: histRow.modelData.iconSource
                                asynchronous: true
                                mipmap: true
                                backer.cache: true
                            }

                            Rectangle {
                                anchors.fill: parent
                                visible: histRow.modelData.iconSource.length === 0
                                radius: Theme.radiusSm
                                color: histRow.isCritical ? Theme.dangerSurface : Theme.surface
                                border.width: Theme.borderWidth
                                border.color: histRow.isCritical ? Theme.dangerBorder : Theme.glassBorderSubtle

                                Text {
                                    anchors.centerIn: parent
                                    text: histRow.modelData.initial || "N"
                                    renderType: Text.NativeRendering
                                    color: histRow.isCritical ? Theme.danger : Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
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
                                    text: histRow.modelData.appName
                                    renderType: Text.NativeRendering
                                    color: histRow.isCritical ? Theme.danger : Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: histRow.modelData.timeText
                                    renderType: Text.NativeRendering
                                    color: Theme.textMuted
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                }

                                Rectangle {
                                    implicitWidth: Math.round(18 * Config.uiScale)
                                    implicitHeight: Math.round(18 * Config.uiScale)
                                    radius: Theme.radiusSm
                                    opacity: (rowHover.hovered || delItemMouse.containsMouse) ? 1.0 : 0.0
                                    color: delItemMouse.containsMouse ? Theme.glassCardActiveBackground : Theme.transparent

                                    NotificationGlyph {
                                        anchors.centerIn: parent
                                        name: "close"
                                        size: Math.round(9 * Config.uiScale)
                                        strokeColor: delItemMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                                    }

                                    MouseArea {
                                        id: delItemMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: NotificationService.removeHistoryItem(histRow.modelData.entryId)
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: histRow.modelData.summary
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: histRow.modelData.body.length > 0
                                Layout.fillWidth: true
                                text: histRow.modelData.body
                                renderType: Text.NativeRendering
                                color: Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                wrapMode: Text.Wrap
                                elide: Text.ElideRight
                                maximumLineCount: 2
                            }
                        }
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    visible: NotificationService.history.length === 0
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    NotificationGlyph {
                        Layout.alignment: Qt.AlignHCenter
                        name: Config.doNotDisturb ? "bell_off" : "bell"
                        size: Math.round(22 * Config.uiScale)
                        strokeColor: Theme.textMuted
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Config.doNotDisturb
                            ? "No molestar activo · Sin avisos guardados"
                            : "Sin notificaciones"
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    }
                }
            }
        }
    }
}
