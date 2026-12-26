import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"

PanelWindow {
    id: root

    property var barWindow: null
    property Item anchorItem: null
    property var taskItem: null
    property bool open: false

    property real cardX: 0

    readonly property bool isBottom: Config.barPosition === "bottom"
    readonly property int cardWidth: Math.round(Theme.taskContextMenuWidth * Config.uiScale)
    readonly property int edgePad: Math.round(Theme.barMarginHorizontal * Config.uiScale)
    readonly property int cardGap: Math.round(Theme.popupGap * Config.uiScale)
    readonly property bool canLaunchNew: Boolean(root.taskItem && root.taskItem.app)
    readonly property bool canTogglePin: Boolean(root.taskItem && root.taskItem.appId && root.taskItem.appId.length > 0)
    readonly property bool isPinnedNow: root.canTogglePin ? Config.isPinned(root.taskItem.appId) : false
    readonly property int pinnedIndex: root.isPinnedNow ? Config.pinnedIndex(root.taskItem.appId) : -1
    readonly property bool canMoveLeft: root.isPinnedNow && root.pinnedIndex > 0
    readonly property bool canMoveRight: root.isPinnedNow && root.pinnedIndex >= 0 && root.pinnedIndex < (Config.pinnedApps.length - 1)
    readonly property bool isRunning: Boolean(root.taskItem && root.taskItem.isRunning)

    signal closeRequested()

    readonly property var effectiveScreen: root.barWindow ? root.barWindow.screen : null

    screen: root.effectiveScreen
    visible: root.effectiveScreen !== null && root.open && root.taskItem !== null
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
    WlrLayershell.namespace: "mi-shell-task-menu"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onEffectiveScreenChanged: {
        if (!root.effectiveScreen && root.open)
            root.closeRequested();
    }

    onOpenChanged: {
        if (root.open) {
            Qt.callLater(function() {
                root.updateCardPosition();
                card.forceActiveFocus();
            });
        }
    }

    onAnchorItemChanged: {
        if (root.open)
            Qt.callLater(root.updateCardPosition);
    }

    onWidthChanged: {
        if (root.open)
            root.updateCardPosition();
    }

    function updateCardPosition() {
        if (!root.barWindow || !root.barWindow.contentItem || !root.anchorItem || root.width <= 0)
            return;
        const pos = root.anchorItem.mapToItem(root.barWindow.contentItem, 0, 0);
        const rawX = pos.x + Math.round((root.anchorItem.width - root.cardWidth) / 2);
        const maxX = Math.max(root.edgePad, root.width - root.cardWidth - root.edgePad);
        root.cardX = Math.max(root.edgePad, Math.min(maxX, Math.round(rawX)));
    }

    // Cierre al hacer clic afuera
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.closeRequested()
    }

    Rectangle {
        id: card
        x: Math.round(root.cardX)
        y: Math.round(root.isBottom
            ? Math.max(root.edgePad, root.height - height - root.cardGap)
            : root.cardGap)
        width: root.cardWidth
        height: Math.round(Math.min(
            menuLayout.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2,
            Math.max(Math.round(80 * Config.uiScale), root.height - root.cardGap - root.edgePad)
        ))
        radius: Theme.radiusMd
        color: Theme.glassSurface
        border.width: Theme.borderWidth
        border.color: Theme.glassBorderStrong
        focus: true
        clip: true

        Keys.onEscapePressed: root.closeRequested()

        // Evita que los clics dentro de la tarjeta disparen click-away
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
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

        ColumnLayout {
            id: menuLayout
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
            spacing: Math.round(Theme.spacingXs * Config.uiScale)

            // Cabecera con nombre de la app
            Text {
                Layout.fillWidth: true
                Layout.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                Layout.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                Layout.topMargin: Math.round(2 * Config.uiScale)
                Layout.bottomMargin: Math.round(2 * Config.uiScale)
                text: root.taskItem ? root.taskItem.name : ""
                renderType: Text.NativeRendering
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.divider
            }

            // Opción: Nueva ventana
            Rectangle {
                visible: root.canLaunchNew
                Layout.fillWidth: true
                implicitHeight: Math.round(Theme.taskContextMenuRowHeight * Config.uiScale)
                radius: Theme.radiusSm
                color: newWinMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    IconGlyph {
                        name: "plus"
                        size: Math.round((Theme.iconSize - 1) * Config.uiScale)
                        strokeColor: Theme.textPrimary
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Nueva ventana"
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    }
                }

                MouseArea {
                    id: newWinMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const app = root.taskItem ? root.taskItem.app : null;
                        root.closeRequested();
                        if (app)
                            AppsService.launch(app);
                    }
                }
            }

            // Opción: Anclar / Desanclar de la barra
            Rectangle {
                visible: root.canTogglePin
                Layout.fillWidth: true
                implicitHeight: Math.round(Theme.taskContextMenuRowHeight * Config.uiScale)
                radius: Theme.radiusSm
                color: pinMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    IconGlyph {
                        name: "pin"
                        size: Math.round((Theme.iconSize - 1) * Config.uiScale)
                        strokeColor: root.isPinnedNow ? Theme.textPrimary : Theme.textSecondary
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.isPinnedNow ? "Desanclar de la barra" : "Anclar a la barra"
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    }
                }

                MouseArea {
                    id: pinMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const appId = root.taskItem ? root.taskItem.appId : "";
                        root.closeRequested();
                        if (appId.length > 0)
                            Config.togglePinApp(appId);
                    }
                }
            }

            // Opciones: Reordenar app anclada (izquierda / derecha)
            Rectangle {
                visible: root.isPinnedNow
                Layout.fillWidth: true
                implicitHeight: Math.round(Theme.taskContextMenuRowHeight * Config.uiScale)
                radius: Theme.radiusSm
                opacity: root.canMoveLeft ? 1.0 : Theme.mutedOpacity
                color: (root.canMoveLeft && moveLeftMouse.containsMouse) ? Theme.glassCardHoverBackground : Theme.transparent

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    IconGlyph {
                        name: "chevron_left"
                        size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                        strokeColor: root.canMoveLeft ? Theme.textSecondary : Theme.textMuted
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Mover a la izquierda"
                        renderType: Text.NativeRendering
                        color: root.canMoveLeft ? Theme.textPrimary : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    }
                }

                MouseArea {
                    id: moveLeftMouse
                    anchors.fill: parent
                    enabled: root.canMoveLeft
                    hoverEnabled: enabled
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        const idx = root.pinnedIndex;
                        root.closeRequested();
                        if (idx > 0)
                            Config.movePinnedApp(idx, idx - 1);
                    }
                }
            }

            Rectangle {
                visible: root.isPinnedNow
                Layout.fillWidth: true
                implicitHeight: Math.round(Theme.taskContextMenuRowHeight * Config.uiScale)
                radius: Theme.radiusSm
                opacity: root.canMoveRight ? 1.0 : Theme.mutedOpacity
                color: (root.canMoveRight && moveRightMouse.containsMouse) ? Theme.glassCardHoverBackground : Theme.transparent

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    IconGlyph {
                        name: "chevron_right"
                        size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                        strokeColor: root.canMoveRight ? Theme.textSecondary : Theme.textMuted
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Mover a la derecha"
                        renderType: Text.NativeRendering
                        color: root.canMoveRight ? Theme.textPrimary : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    }
                }

                MouseArea {
                    id: moveRightMouse
                    anchors.fill: parent
                    enabled: root.canMoveRight
                    hoverEnabled: enabled
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        const idx = root.pinnedIndex;
                        root.closeRequested();
                        if (idx >= 0 && idx < Config.pinnedApps.length - 1)
                            Config.movePinnedApp(idx, idx + 1);
                    }
                }
            }

            // Separador antes de cerrar ventana
            Rectangle {
                visible: root.isRunning
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.divider
            }

            // Opción: Cerrar ventana (solo si está abierta)
            Rectangle {
                visible: root.isRunning
                Layout.fillWidth: true
                implicitHeight: Math.round(Theme.taskContextMenuRowHeight * Config.uiScale)
                radius: Theme.radiusSm
                color: closeWinMouse.containsMouse ? Theme.dangerSurface : Theme.transparent

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    IconGlyph {
                        name: "close"
                        size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                        strokeColor: closeWinMouse.containsMouse ? Theme.danger : Theme.textSecondary
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Cerrar ventana"
                        renderType: Text.NativeRendering
                        color: closeWinMouse.containsMouse ? Theme.danger : Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    }
                }

                MouseArea {
                    id: closeWinMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const item = root.taskItem;
                        root.closeRequested();
                        if (item)
                            WindowService.closeTaskWindow(item);
                    }
                }
            }
        }
    }
}
