import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../theme"

Item {
    id: root

    property var model: []
    property int selectedIndex: 0
    property bool fullscreen: false

    signal indexHovered(int index)
    signal itemActivated(var item)

    readonly property int columns: {
        const avail = Math.max(1, emojiGrid.width);
        if (root.fullscreen) {
            const minCell = Math.round(Theme.launcherFullscreenEmojiCellSize * Config.uiScale);
            return Math.max(
                Theme.launcherFullscreenEmojiColumnsMin,
                Math.min(Theme.launcherFullscreenEmojiColumnsMax, Math.floor(avail / minCell))
            );
        }
        const minCell = Math.round(Theme.launcherEmojiCellSize * Config.uiScale);
        return Math.max(6, Math.floor(avail / minCell));
    }

    readonly property var selectedEmojiItem: {
        if (!root.model || root.model.length === 0)
            return null;
        const idx = Math.max(0, Math.min(root.model.length - 1, root.selectedIndex));
        return root.model[idx];
    }

    readonly property int previewHeight: Math.round(
        (root.fullscreen ? Theme.launcherFullscreenEmojiPreviewHeight : Theme.launcherEmojiPreviewHeight) * Config.uiScale
    )

    function resetScroll() {
        emojiGrid.positionViewAtBeginning();
    }

    function positionAtIndex(idx) {
        if (idx >= 0 && idx < emojiGrid.count)
            emojiGrid.positionViewAtIndex(idx, GridView.Contain);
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
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + dir * root.columns * 3));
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
        cellHeight: Math.round(
            (root.fullscreen ? Theme.launcherFullscreenEmojiCellSize : Theme.launcherEmojiCellSize) * Config.uiScale
        )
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
                anchors.margins: Math.round((root.fullscreen ? 3 : 2) * Config.uiScale)
                radius: root.fullscreen ? Theme.radiusLg : Theme.radiusMd
                scale: (root.fullscreen && Theme.animationsEnabled && (emojiCell.isSelected || emojiCell.isHovered))
                    ? Theme.launcherFullscreenAppCardHoverScale
                    : 1.0
                color: emojiCell.isSelected
                    ? Theme.accentSubtle
                    : (emojiCell.isHovered ? Theme.launcherRowHoverBg : Theme.transparent)
                border.width: emojiCell.isSelected ? Theme.borderWidth : 0
                border.color: emojiCell.isSelected ? Theme.surfaceAccent : Theme.transparent

                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.launcherFullscreenAppCardAnimMs
                        easing.type: Easing.OutCubic
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: (emojiCell.modelData && emojiCell.modelData.e) ? String(emojiCell.modelData.e) : ""
                    font.pixelSize: Math.round(
                        (root.fullscreen ? Theme.launcherFullscreenEmojiFontSize : Theme.launcherEmojiFontSize) * Config.uiScale
                    )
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
        radius: root.fullscreen ? Theme.radiusLg : Theme.radiusMd
        color: root.fullscreen ? Theme.launcherFullscreenDetailBarBg : Theme.glassCardBackground
        border.width: Theme.borderWidth
        border.color: Theme.glassBorderSubtle

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Math.round((root.fullscreen ? Theme.spacingLg : Theme.spacingMd) * Config.uiScale)
            anchors.rightMargin: Math.round((root.fullscreen ? Theme.spacingLg : Theme.spacingMd) * Config.uiScale)
            spacing: Math.round(Theme.spacingMd * Config.uiScale)

            Text {
                text: (root.selectedEmojiItem && root.selectedEmojiItem.e) ? String(root.selectedEmojiItem.e) : ""
                font.pixelSize: Math.round((root.fullscreen ? (Theme.fontSizeTitle + 12) : (Theme.fontSizeTitle + 4)) * Config.uiScale)
                renderType: Text.NativeRendering
            }

            Text {
                Layout.fillWidth: true
                text: (root.selectedEmojiItem && root.selectedEmojiItem.n) ? String(root.selectedEmojiItem.n) : ""
                renderType: Text.NativeRendering
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: Math.round((root.fullscreen ? Theme.fontSizeMd : Theme.fontSizeSm) * Config.uiScale)
                font.weight: root.fullscreen ? Font.DemiBold : Font.Medium
                elide: Text.ElideRight
            }

            Rectangle {
                implicitHeight: Math.round((root.fullscreen ? 24 : 20) * Config.uiScale)
                implicitWidth: Math.round(wlCopyBadge.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                radius: Theme.radiusPill
                color: Theme.launcherKeycapBg
                border.width: root.fullscreen ? Theme.borderWidth : 0
                border.color: Theme.glassBorderSubtle

                Text {
                    id: wlCopyBadge
                    anchors.centerIn: parent
                    text: root.fullscreen ? "Enter · wl-copy" : "wl-copy"
                    renderType: Text.NativeRendering
                    color: Theme.textSecondary
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }
            }
        }
    }
}
