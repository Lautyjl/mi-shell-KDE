import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"

PanelWindow {
    id: root

    property var targetScreen: null
    property var barWindow: null

    readonly property bool isBarTop: Config.barPosition !== "bottom"
    readonly property int edgeGap: Math.round(Theme.notifEdgeGap * Config.uiScale)
    readonly property int topOffset: {
        if (root.isBarTop && root.barWindow)
            return root.barWindow.popupEdgeOffset + root.edgeGap;
        return root.edgeGap;
    }

    readonly property var effectiveScreen: root.targetScreen ? root.targetScreen : (root.barWindow ? root.barWindow.screen : null)

    screen: root.effectiveScreen
    visible: root.effectiveScreen !== null && Config.enableNotifications && NotificationService.popups.length > 0 && !NotificationService.historyOpen
    color: Theme.transparent
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        right: true
    }

    margins {
        top: root.topOffset
        right: root.edgeGap
    }

    implicitWidth: Math.round(Theme.notifWidth * Config.uiScale)
    implicitHeight: Math.max(1, Math.round(toastColumn.implicitHeight))

    mask: Region {
        item: toastColumn
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mi-shell-notifications"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Column {
        id: toastColumn
        width: Math.round(Theme.notifWidth * Config.uiScale)
        spacing: Math.round(Theme.notifStackSpacing * Config.uiScale)

        Repeater {
            model: NotificationService.popups

            NotificationToast {
                required property var modelData
                width: toastColumn.width
                notificationData: modelData
            }
        }
    }
}
