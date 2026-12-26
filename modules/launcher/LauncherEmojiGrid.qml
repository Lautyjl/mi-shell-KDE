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

    readonly property int columns: {
        const avail = Math.max(1, emojiGrid.width);
        const minCell = Math.round(Theme.launcherEmojiCellSize * Config.uiScale);
        return Math.max(
            Theme.launcherEmojiColumnsMin,
            Math.min(Theme.launcherEmojiColumnsMax, Math.floor(avail / minCell))
        );
    }

    readonly property var selectedEmojiItem: {
        if (!root.model || root.model.length === 0)
            return null;
        const idx = Math.max(0, Math.min(root.model.length - 1, root.selectedIndex));
        return root.model[idx];
    }

    readonly property int previewHeight: Math.round(Theme.launcherEmojiPreviewHeight * Config.uiScale)

    function resetScroll() {
        emojiGrid.positionViewAtBeginning();
    }

    function moveVertical(step) {
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + step * root.columns));
        root.indexHovered(next);
        emojiGrid.positionViewAtIndex(next, GridView.Contain);
    }

    function moveHorizontal(step) {
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + step));
        root.indexHovered(next);
        emojiGrid.positionViewAtIndex(next, GridView.Contain);
    }

    function movePage(dir) {
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + dir * root.columns * 4));
        root.indexHovered(next);
        emojiGrid.positionViewAtIndex(next, GridView.Contain);
    }

    GridView {
        id: emojiGrid
        anchors.fill: parent
        anchors.bottomMargin: root.selectedEmojiItem
            ? (root.previewHeight + Math.round(Theme.spacingSm * Config.uiScale))
            : 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: Math.floor(Math.max(1, width) / Math.max(1, root.columns))
        cellHeight: Math.round(Theme.launcherEmojiCellSize * Config.uiScale)
        cacheBuffer: cellHeight * 4
        model: root.model

        delegate: Item {
            id: emojiCell
            required property var modelData
            required property int index
            readonly property bool isSelected: index === root.selectedIndex
            readonly property bool isHovered: emojiCellMouse.containsMouse

            width: emojiGrid.cellWidth
            height: emojiGrid.cellHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: Math.round(2 * Config.uiScale)
                radius: Theme.radiusMd
                scale: (Theme.animationsEnabled && (emojiCell.isSelected || emojiCell.isHovered))
                    ? Theme.launcherTileHoverScale
                    : 1.0
                color: emojiCell.isSelected
                    ? Theme.launcherTileSelectedBg
                    : (emojiCell.isHovered ? Theme.launcherTileHoverBg : Theme.transparent)
                border.width: emojiCell.isSelected ? Theme.borderWidth : 0
                border.color: emojiCell.isSelected ? Theme.launcherTileSelectedBorder : Theme.transparent

                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.launcherTileAnimMs
                        easing.type: Easing.OutCubic
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: (emojiCell.modelData && emojiCell.modelData.e) ? String(emojiCell.modelData.e) : ""
                    font.pixelSize: Math.round(Theme.launcherEmojiFontSize * Config.uiScale)
                    renderType: Text.NativeRendering
                }

                MouseArea {
                    id: emojiCellMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: {
                        if (root.selectedIndex !== emojiCell.index)
                            root.indexHovered(emojiCell.index);
                    }
                    onClicked: root.itemActivated(emojiCell.modelData)
                }
            }
        }
    }

    // Vista previa inferior del emoji seleccionado
    Rectangle {
        visible: root.selectedEmojiItem !== null
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: root.previewHeight
        radius: Theme.radiusMd
        color: Theme.launcherDetailBg
        border.width: Theme.borderWidth
        border.color: Theme.launcherDivider

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
            spacing: Math.round(Theme.spacingMd * Config.uiScale)

            Text {
                text: (root.selectedEmojiItem && root.selectedEmojiItem.e) ? String(root.selectedEmojiItem.e) : ""
                font.pixelSize: Math.round((Theme.fontSizeTitle + 8) * Config.uiScale)
                renderType: Text.NativeRendering
            }

            Text {
                Layout.fillWidth: true
                text: (root.selectedEmojiItem && root.selectedEmojiItem.n) ? String(root.selectedEmojiItem.n) : ""
                renderType: Text.NativeRendering
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            Rectangle {
                implicitHeight: Math.round(22 * Config.uiScale)
                implicitWidth: Math.round(wlCopyBadge.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                radius: Theme.radiusPill
                color: Theme.launcherKeycapBg
                border.width: Theme.borderWidth
                border.color: Theme.launcherDivider

                Text {
                    id: wlCopyBadge
                    anchors.centerIn: parent
                    text: "Enter · copiar"
                    renderType: Text.NativeRendering
                    color: Theme.textSecondary
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }
            }
        }
    }
}
