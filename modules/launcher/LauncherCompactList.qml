import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../config"
import "../../services"
import "../../theme"

Item {
    id: root

    property var model: []
    property string activeTab: "apps"
    property int selectedIndex: 0

    signal indexHovered(int index)
    signal itemActivated(var item)
    signal pinToggled(string appId)
    signal clipboardRemoved(int clipIndex)
    signal focusSearchRequested()

    function resetScroll() {
        listView.positionViewAtBeginning();
    }

    function positionAtIndex(idx) {
        if (idx >= 0 && idx < listView.count)
            listView.positionViewAtIndex(idx, ListView.Contain);
    }

    function moveSelection(delta) {
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + delta));
        root.indexHovered(next);
        listView.positionViewAtIndex(next, ListView.Contain);
    }

    function currentItem() {
        const list = root.model;
        if (!list || list.length === 0)
            return null;
        const idx = Math.max(0, Math.min(list.length - 1, root.selectedIndex));
        return list[idx];
    }

    ListView {
        id: listView
        anchors.fill: parent
        clip: true
        spacing: root.activeTab === "clipboard"
            ? Math.round(Theme.spacingSm * Config.uiScale)
            : Math.round(Theme.spacingXs * Config.uiScale)
        model: root.model
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: Math.round(Theme.launcherClipboardItemHeight * Config.uiScale * 6)

        delegate: Rectangle {
            id: rowItem
            required property var modelData
            required property int index

            readonly property bool isSelected: index === root.selectedIndex
            readonly property bool isApp: root.activeTab === "apps"
            readonly property bool isPinned: rowItem.isApp && rowItem.modelData && rowItem.modelData.id ? Config.isPinned(rowItem.modelData.id) : false

            width: listView.width
            height: Math.round((rowItem.isApp ? Theme.launcherItemHeight : Theme.launcherClipboardItemHeight) * Config.uiScale)
            radius: Theme.radiusMd
            color: {
                if (rowItem.isSelected)
                    return Theme.accentSubtle;
                if (rowMouse.containsMouse)
                    return Theme.launcherRowHoverBg;
                return rowItem.isApp ? Theme.transparent : Theme.glassCardBackground;
            }
            border.width: Theme.borderWidth
            border.color: {
                if (rowItem.isSelected)
                    return Theme.accentBorder;
                return rowItem.isApp ? Theme.transparent : Theme.glassBorderSubtle;
            }

            Behavior on color {
                ColorAnimation { duration: Theme.animFast }
            }
            Behavior on border.color {
                ColorAnimation { duration: Theme.animFast }
            }

            // Indicador vertical de acento (coherente con Settings.qml)
            Rectangle {
                visible: rowItem.isSelected
                anchors.left: parent.left
                anchors.leftMargin: Math.round(4 * Config.uiScale)
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(Theme.launcherIndicatorWidth * Config.uiScale)
                height: Math.round(Theme.launcherIndicatorHeight * Config.uiScale)
                radius: Theme.radiusPill
                color: Theme.surfaceAccent
            }

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: {
                    if (root.selectedIndex !== rowItem.index)
                        root.indexHovered(rowItem.index);
                }
                onClicked: function(mouse) {
                    if (mouse.button === Qt.RightButton && rowItem.isApp) {
                        root.pinToggled(rowItem.modelData.id);
                        root.focusSearchRequested();
                        return;
                    }
                    root.itemActivated(rowItem.modelData);
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(Theme.spacingLg * Config.uiScale)
                anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                // Icono de app / índice de portapapeles
                Rectangle {
                    implicitWidth: Math.round(Theme.launcherIconSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.launcherIconSize * Config.uiScale)
                    radius: Theme.radiusSm
                    color: rowItem.isApp && rowItem.modelData && rowItem.modelData.iconSource && rowItem.modelData.iconSource.length > 0
                        ? Theme.transparent
                        : (rowItem.isSelected ? Theme.glassOverlayBackground : Theme.badgeBackground)
                    border.width: rowItem.isApp && rowItem.modelData && rowItem.modelData.iconSource && rowItem.modelData.iconSource.length > 0
                        ? 0
                        : Theme.borderWidth
                    border.color: rowItem.isSelected ? Theme.accentBorder : Theme.glassBorderSubtle

                    IconImage {
                        anchors.fill: parent
                        visible: rowItem.isApp && rowItem.modelData && rowItem.modelData.iconSource && rowItem.modelData.iconSource.length > 0
                        source: (rowItem.isApp && rowItem.modelData && rowItem.modelData.iconSource) ? rowItem.modelData.iconSource : ""
                        asynchronous: true
                        mipmap: true
                        backer.cache: true
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !rowItem.isApp || !rowItem.modelData || !rowItem.modelData.iconSource || rowItem.modelData.iconSource.length === 0
                        text: rowItem.isApp
                            ? ((rowItem.modelData && rowItem.modelData.initial) ? rowItem.modelData.initial : "")
                            : String(rowItem.index + 1)
                        renderType: Text.NativeRendering
                        color: rowItem.isSelected ? Theme.surfaceAccent : Theme.textSecondary
                        font.family: rowItem.isApp ? Theme.fontFamily : Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        font.weight: Font.DemiBold
                    }
                }

                // Texto principal y descripción secundaria
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(2 * Config.uiScale)

                    Text {
                        Layout.fillWidth: true
                        text: {
                            if (!rowItem.modelData)
                                return "";
                            return rowItem.isApp
                                ? (rowItem.modelData.name || "")
                                : (rowItem.modelData.preview || "");
                        }
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: rowItem.isApp ? Theme.fontFamily : Theme.monoFamily
                        font.pixelSize: Math.round((rowItem.isApp ? Theme.fontSizeMd : Theme.fontSizeSm) * Config.uiScale)
                        font.weight: rowItem.isSelected ? Font.DemiBold : Font.Medium
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: rowItem.isApp
                            ? Boolean(rowItem.modelData && rowItem.modelData.subtitle && rowItem.modelData.subtitle.length > 0)
                            : true
                        text: {
                            if (!rowItem.modelData)
                                return "";
                            if (rowItem.isApp)
                                return rowItem.modelData.subtitle || "";
                            const lines = rowItem.modelData.lineCount || 0;
                            const chars = rowItem.modelData.charCount || 0;
                            return lines > 1
                                ? `${lines} líneas · ${chars} caracteres`
                                : `${chars} caracteres`;
                        }
                        renderType: Text.NativeRendering
                        color: rowItem.isSelected ? Theme.textSecondary : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        maximumLineCount: 1
                        elide: Text.ElideRight
                    }
                }

                // Etiqueta Flatpak discreta
                Rectangle {
                    visible: rowItem.isApp && Boolean(rowItem.modelData && rowItem.modelData.isFlatpak)
                    implicitWidth: Math.round(flatpakLabel.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                    implicitHeight: Math.round(20 * Config.uiScale)
                    radius: Theme.radiusPill
                    color: Theme.launcherKeycapBg
                    border.width: Theme.borderWidth
                    border.color: Theme.glassBorderSubtle

                    Text {
                        id: flatpakLabel
                        anchors.centerIn: parent
                        text: "Flatpak"
                        renderType: Text.NativeRendering
                        color: Theme.textSecondary
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }
                }

                // Botón rápido Eliminar del portapapeles
                Rectangle {
                    visible: !rowItem.isApp && (rowItem.isSelected || rowMouse.containsMouse || removeClipMouse.containsMouse)
                    implicitWidth: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                    radius: Theme.radiusSm
                    color: removeClipMouse.containsMouse ? Theme.dangerSurface : Theme.transparent
                    border.width: removeClipMouse.containsMouse ? Theme.borderWidth : 0
                    border.color: Theme.dangerBorder

                    LauncherGlyph {
                        anchors.centerIn: parent
                        name: "close"
                        size: Math.round((Theme.iconSize - 3) * Config.uiScale)
                        strokeColor: removeClipMouse.containsMouse ? Theme.danger : Theme.textMuted
                    }

                    MouseArea {
                        id: removeClipMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.clipboardRemoved(rowItem.modelData.index);
                            root.focusSearchRequested();
                        }
                    }
                }

                // Botón rápido Anclar / Desanclar app
                Rectangle {
                    visible: rowItem.isApp && (rowItem.isPinned || rowItem.isSelected || rowMouse.containsMouse || pinMouse.containsMouse)
                    implicitWidth: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                    radius: Theme.radiusSm
                    color: pinMouse.containsMouse
                        ? Theme.surfaceHover
                        : (rowItem.isPinned ? Theme.glassOverlayBackground : Theme.transparent)
                    border.width: (pinMouse.containsMouse || rowItem.isPinned) ? Theme.borderWidth : 0
                    border.color: rowItem.isPinned ? Theme.accentBorder : Theme.glassBorderSubtle

                    LauncherGlyph {
                        anchors.centerIn: parent
                        name: "pin"
                        filled: rowItem.isPinned
                        size: Math.round((Theme.iconSize - 1) * Config.uiScale)
                        strokeColor: rowItem.isPinned
                            ? Theme.surfaceAccent
                            : (pinMouse.containsMouse ? Theme.textPrimary : Theme.textMuted)
                    }

                    MouseArea {
                        id: pinMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.pinToggled(rowItem.modelData.id);
                            root.focusSearchRequested();
                        }
                    }
                }
            }
        }
    }
}
