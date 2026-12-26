import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../theme"

Item {
    id: root

    property var model: []
    property int selectedIndex: 0

    signal indexHovered(int index)
    signal itemActivated(var item)
    signal clipboardRemoved(int clipIndex)
    signal focusSearchRequested()

    readonly property int columns: Theme.launcherClipboardColumns

    function resetScroll() {
        clipGrid.positionViewAtBeginning();
    }

    function moveVertical(step) {
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + step * root.columns));
        root.indexHovered(next);
        clipGrid.positionViewAtIndex(next, GridView.Contain);
    }

    function moveHorizontal(step) {
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + step));
        root.indexHovered(next);
        clipGrid.positionViewAtIndex(next, GridView.Contain);
    }

    function movePage(dir) {
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + dir * root.columns * 3));
        root.indexHovered(next);
        clipGrid.positionViewAtIndex(next, GridView.Contain);
    }

    function currentItem() {
        const list = root.model;
        if (!list || list.length === 0)
            return null;
        const idx = Math.max(0, Math.min(list.length - 1, root.selectedIndex));
        return list[idx];
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        GridView {
            id: clipGrid
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: Math.max(1, Math.floor(Math.max(1, width) / Math.max(1, root.columns)))
            cellHeight: Math.max(1, Math.round(Theme.launcherClipboardCellHeight * Config.uiScale))
            cacheBuffer: cellHeight * 4
            model: root.model

        delegate: Item {
            id: clipSlot
            required property var modelData
            required property int index

            readonly property bool isSelected: clipSlot.index === root.selectedIndex
            readonly property bool isHovered: clipMouse.containsMouse
            readonly property int gap: Math.round(Theme.launcherClipboardCardGap * Config.uiScale)

            width: clipGrid.cellWidth
            height: clipGrid.cellHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: Math.round(clipSlot.gap / 2)
                radius: Theme.radiusLg
                color: clipSlot.isSelected
                    ? Theme.launcherTileSelectedBg
                    : (clipSlot.isHovered ? Theme.launcherTileHoverBg : Theme.launcherDetailBg)
                border.width: Theme.borderWidth
                border.color: clipSlot.isSelected
                    ? Theme.launcherTileSelectedBorder
                    : (clipSlot.isHovered ? Theme.launcherChipBorder : Theme.launcherDivider)

                Behavior on color {
                    ColorAnimation { duration: Theme.launcherTileAnimMs }
                }
                Behavior on border.color {
                    ColorAnimation { duration: Theme.launcherTileAnimMs }
                }

                Rectangle {
                    visible: clipSlot.isSelected
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.borderWidth
                    anchors.top: parent.top
                    anchors.topMargin: Math.round(Theme.spacingLg * Config.uiScale)
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Math.round(Theme.spacingLg * Config.uiScale)
                    width: Math.round(Theme.launcherIndicatorWidth * Config.uiScale)
                    radius: Theme.radiusPill
                    color: Theme.surfaceAccent
                }

                MouseArea {
                    id: clipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: {
                        if (root.selectedIndex !== clipSlot.index)
                            root.indexHovered(clipSlot.index);
                    }
                    onClicked: root.itemActivated(clipSlot.modelData)
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale + Theme.spacingXs * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                    anchors.topMargin: Math.round(Theme.spacingSm * Config.uiScale + Theme.spacingXs * Config.uiScale)
                    anchors.bottomMargin: Math.round(Theme.spacingSm * Config.uiScale + Theme.spacingXs * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    RowLayout {
                        readonly property int cardHeaderH: Math.round(28 * Config.uiScale)
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: cardHeaderH
                        Layout.maximumHeight: cardHeaderH
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        Rectangle {
                            readonly property int pillH: Math.round(20 * Config.uiScale)
                            Layout.fillWidth: false
                            Layout.fillHeight: false
                            Layout.preferredHeight: pillH
                            Layout.maximumHeight: pillH
                            implicitHeight: pillH
                            implicitWidth: Math.round(idxLabel.implicitWidth + Math.round(12 * Config.uiScale))
                            radius: Math.round(height / 2)
                            color: clipSlot.isSelected ? Theme.accentSubtle : Theme.launcherKeycapBg
                            border.width: Theme.borderWidth
                            border.color: clipSlot.isSelected ? Theme.accentBorder : Theme.launcherDivider

                            Text {
                                id: idxLabel
                                anchors.centerIn: parent
                                text: `#${clipSlot.index + 1}`
                                renderType: Text.NativeRendering
                                color: clipSlot.isSelected ? Theme.surfaceAccent : Theme.textSecondary
                                font.family: Theme.monoFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                font.weight: Font.DemiBold
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: {
                                const lines = clipSlot.modelData.lineCount;
                                const chars = clipSlot.modelData.charCount;
                                return lines > 1
                                    ? `${lines} líneas · ${chars} caracteres`
                                    : `${chars} caracteres`;
                            }
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            visible: clipSlot.isSelected || clipSlot.isHovered || removeMouse.containsMouse
                            implicitWidth: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                            implicitHeight: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                            radius: Theme.radiusSm
                            color: removeMouse.containsMouse ? Theme.dangerSurface : Theme.transparent
                            border.width: removeMouse.containsMouse ? Theme.borderWidth : 0
                            border.color: Theme.dangerBorder

                            LauncherGlyph {
                                anchors.centerIn: parent
                                name: "close"
                                size: Math.round((Theme.iconSize - 3) * Config.uiScale)
                                strokeColor: removeMouse.containsMouse ? Theme.danger : Theme.textMuted
                            }

                            MouseArea {
                                id: removeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.clipboardRemoved(clipSlot.modelData.index);
                                    root.focusSearchRequested();
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: 0
                        verticalAlignment: Text.AlignTop
                        text: (clipSlot.modelData && clipSlot.modelData.text) ? String(clipSlot.modelData.text) : ""
                        renderType: Text.NativeRendering
                        color: clipSlot.isSelected ? Theme.textPrimary : Theme.textSecondary
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
    }
}
