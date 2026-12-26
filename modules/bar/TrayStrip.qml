import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import "../../config"
import "../../theme"

Rectangle {
    id: root

    property var hostWindow: null
    property bool menuOpen: false
    property var activeTrayItem: null

    signal menuRequested(var trayItem, Item anchor)
    signal itemActivated()

    readonly property var trayItems: SystemTray.items.values || []
    readonly property bool hasItems: root.trayItems.length > 0

    function tooltipFor(item) {
        if (!item)
            return "";
        const title = String(item.tooltipTitle || "").trim();
        const desc = String(item.tooltipDescription || "").trim();
        if (title.length > 0 && desc.length > 0 && desc !== title)
            return title + "\n" + desc;
        if (title.length > 0)
            return title;
        if (desc.length > 0)
            return desc;
        const fallbackTitle = String(item.title || "").trim();
        if (fallbackTitle.length > 0)
            return fallbackTitle;
        return String(item.id || "").trim();
    }

    function initialFor(item) {
        const label = root.tooltipFor(item);
        return label.length > 0 ? label.charAt(0).toUpperCase() : "•";
    }

    visible: Config.barShowTray && root.hasItems
    implicitHeight: Math.round(Theme.pillHeight * Config.uiScale)
    implicitWidth: Math.round(trayRow.implicitWidth + Math.round(Theme.spacingXs * 2 * Config.uiScale))
    radius: Theme.radiusPill
    color: Theme.pillBackground
    border.width: Theme.borderWidth
    border.color: Theme.borderSubtle

    RowLayout {
        id: trayRow
        anchors.centerIn: parent
        spacing: Math.round(2 * Config.uiScale)

        Repeater {
            model: root.trayItems

            Item {
                id: traySlot
                required property var modelData

                readonly property int btnSize: Math.round(Theme.trayButtonSize * Config.uiScale)
                readonly property int iconSize: Math.round(Theme.trayIconSize * Config.uiScale)
                readonly property bool isPassive: Boolean(traySlot.modelData && traySlot.modelData.status === Status.Passive)
                readonly property bool needsAttention: Boolean(traySlot.modelData && traySlot.modelData.status === Status.NeedsAttention)
                readonly property bool isMenuTarget: root.menuOpen && root.activeTrayItem === traySlot.modelData
                readonly property string iconSource: (traySlot.modelData && traySlot.modelData.icon) ? String(traySlot.modelData.icon) : ""
                readonly property string tipText: root.tooltipFor(traySlot.modelData)

                implicitWidth: traySlot.btnSize
                implicitHeight: traySlot.btnSize
                width: traySlot.btnSize
                height: traySlot.btnSize

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radiusPill
                    color: traySlot.isMenuTarget
                        ? Theme.surfaceActive
                        : (trayMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)
                    border.width: (traySlot.needsAttention || traySlot.isMenuTarget) ? Theme.borderWidth : 0
                    border.color: traySlot.needsAttention ? Theme.accentBorder : Theme.borderStrong

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Item {
                        anchors.centerIn: parent
                        width: traySlot.iconSize
                        height: traySlot.iconSize
                        opacity: (traySlot.isPassive && !trayMouse.containsMouse && !traySlot.isMenuTarget)
                            ? Theme.mutedOpacity
                            : 1.0
                        scale: trayMouse.pressed ? 0.90 : 1.0

                        Behavior on scale {
                            NumberAnimation {
                                duration: Theme.animFast
                                easing.type: Easing.OutCubic
                            }
                        }

                        IconImage {
                            anchors.fill: parent
                            visible: traySlot.iconSource.length > 0
                            source: traySlot.iconSource
                            asynchronous: true
                            mipmap: true
                            backer.cache: true
                        }

                        Rectangle {
                            anchors.fill: parent
                            visible: traySlot.iconSource.length === 0
                            radius: Theme.radiusPill
                            color: Theme.badgeBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.borderSubtle

                            Text {
                                anchors.centerIn: parent
                                text: root.initialFor(traySlot.modelData)
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    MouseArea {
                        id: trayMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor

                        onClicked: function(mouse) {
                            const item = traySlot.modelData;
                            if (!item)
                                return;

                            if (mouse.button === Qt.RightButton) {
                                if (item.hasMenu && item.menu)
                                    root.menuRequested(item, traySlot);
                            } else if (mouse.button === Qt.MiddleButton) {
                                root.itemActivated();
                                item.secondaryActivate();
                            } else {
                                if (item.onlyMenu && item.hasMenu && item.menu) {
                                    root.menuRequested(item, traySlot);
                                } else {
                                    root.itemActivated();
                                    item.activate();
                                }
                            }
                        }

                        onWheel: function(wheel) {
                            const item = traySlot.modelData;
                            if (!item)
                                return;
                            if (wheel.angleDelta.y !== 0) {
                                item.scroll(wheel.angleDelta.y, false);
                                wheel.accepted = true;
                            } else if (wheel.angleDelta.x !== 0) {
                                item.scroll(wheel.angleDelta.x, true);
                                wheel.accepted = true;
                            }
                        }
                    }
                }

                PopupWindow {
                    visible: root.hostWindow !== null
                        && root.hostWindow.screen !== null
                        && trayMouse.containsMouse
                        && !root.menuOpen
                        && traySlot.tipText.length > 0
                    color: Theme.transparent
                    implicitWidth: Math.round(Math.min(
                        Math.round(280 * Config.uiScale),
                        trayTipText.implicitWidth + Math.round(16 * Config.uiScale)
                    ))
                    implicitHeight: Math.round(trayTipText.implicitHeight + Math.round(10 * Config.uiScale))

                    anchor.window: root.hostWindow
                    anchor.item: traySlot
                    anchor.edges: Config.barPosition === "bottom" ? Edges.Top : Edges.Bottom
                    anchor.gravity: Config.barPosition === "bottom" ? Edges.Top : Edges.Bottom
                    anchor.adjustment: PopupAdjustment.Slide
                    anchor.margins.top: Config.barPosition === "bottom" ? 0 : Math.round(Theme.spacingSm * Config.uiScale)
                    anchor.margins.bottom: Config.barPosition === "bottom" ? Math.round(Theme.spacingSm * Config.uiScale) : 0

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radiusSm
                        color: Theme.popupBackground
                        border.width: Theme.borderWidth
                        border.color: Theme.borderStrong

                        Text {
                            id: trayTipText
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, Math.round(264 * Config.uiScale))
                            text: traySlot.tipText
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }
        }
    }
}
