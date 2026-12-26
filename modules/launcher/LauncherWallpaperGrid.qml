import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"
import "../../theme"

Item {
    id: root

    property var model: []
    property int selectedIndex: 0

    signal indexHovered(int index)
    signal itemActivated(var item)

    readonly property int columns: Theme.launcherWallpaperGridColumns
    readonly property int cardGap: Math.round(Theme.launcherWallpaperCardSpacing * Config.uiScale)
    readonly property int cardFooterHeight: Math.round(Theme.launcherWallpaperCardFooterHeight * Config.uiScale)
    readonly property int previewHeight: Math.round(Theme.launcherWallpaperPreviewHeight * Config.uiScale)

    readonly property var selectedWallpaperItem: {
        if (!root.model || root.model.length === 0)
            return null;
        const idx = Math.max(0, Math.min(root.model.length - 1, root.selectedIndex));
        return root.model[idx];
    }

    function resetScroll() {
        wallpaperGrid.positionViewAtBeginning();
    }

    function moveVertical(step) {
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + step * root.columns));
        root.indexHovered(next);
        wallpaperGrid.positionViewAtIndex(next, GridView.Contain);
    }

    function moveHorizontal(step) {
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + step));
        root.indexHovered(next);
        wallpaperGrid.positionViewAtIndex(next, GridView.Contain);
    }

    function movePage(dir) {
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + dir * root.columns * 2));
        root.indexHovered(next);
        wallpaperGrid.positionViewAtIndex(next, GridView.Contain);
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Math.round(Theme.spacingSm * Config.uiScale)

        GridView {
            id: wallpaperGrid
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: Math.max(1, Math.floor(Math.max(1, width) / Math.max(1, root.columns)))
            cellHeight: {
                const cw = Math.max(Math.round(120 * Config.uiScale), cellWidth - root.cardGap);
                const thumbH = Math.round(cw * 9 / 16);
                return Math.max(1, thumbH + root.cardFooterHeight + root.cardGap);
            }
            cacheBuffer: cellHeight * 2
            model: root.model

        delegate: Item {
            id: wallSlot
            required property var modelData
            required property int index
            readonly property bool isSelected: index === root.selectedIndex
            readonly property bool isHovered: wallMouse.containsMouse
            readonly property bool isActive: Boolean(modelData.isActive)
            readonly property bool isApplying: WallpaperPickerService.applying && WallpaperPickerService.applyingPath === modelData.path

            width: wallpaperGrid.cellWidth
            height: wallpaperGrid.cellHeight

            Rectangle {
                id: wallCard
                anchors.fill: parent
                anchors.margins: Math.round(root.cardGap / 2)
                radius: Theme.radiusMd
                clip: true
                scale: (Theme.animationsEnabled && (wallSlot.isSelected || wallSlot.isHovered))
                    ? 1.02
                    : 1.0
                z: (wallSlot.isSelected || wallSlot.isHovered) ? 2 : 0
                color: Theme.launcherDetailBg
                border.width: (wallSlot.isActive || wallSlot.isSelected)
                    ? Math.round(2 * Config.uiScale)
                    : Theme.borderWidth
                border.color: {
                    if (wallSlot.isActive)
                        return Theme.surfaceAccent;
                    if (wallSlot.isSelected || wallSlot.isHovered)
                        return Theme.accentBorder;
                    return Theme.launcherDivider;
                }

                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.launcherTileAnimMs
                        easing.type: Easing.OutCubic
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        Rectangle {
                            anchors.fill: parent
                            color: Theme.launcherRailBg
                        }

                        Image {
                            id: thumbImg
                            anchors.fill: parent
                            readonly property string thumbSrc: (wallSlot.modelData && wallSlot.modelData.thumbUrl) ? String(wallSlot.modelData.thumbUrl) : ""
                            visible: thumbSrc.length > 0 && thumbImg.status !== Image.Error
                            source: thumbSrc
                            asynchronous: true
                            cache: true
                            fillMode: Image.PreserveAspectCrop
                            sourceSize.width: Math.round(Theme.wallpaperThumbWidth * Config.uiScale)
                            sourceSize.height: Math.round(Theme.wallpaperThumbHeight * Config.uiScale)
                        }

                        LauncherGlyph {
                            anchors.centerIn: parent
                            visible: thumbImg.thumbSrc.length === 0 || thumbImg.status === Image.Error
                            name: "wallpaper"
                            size: Math.round(24 * Config.uiScale)
                            strokeColor: Theme.textMuted
                        }

                        // Badge VIDEO / IMG
                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.margins: Math.round(Theme.spacingXs * Config.uiScale)
                            implicitHeight: Math.round(Theme.launcherWallpaperBadgeHeight * Config.uiScale)
                            implicitWidth: Math.round(typeBadgeText.implicitWidth + Math.round(10 * Config.uiScale))
                            radius: Theme.radiusSm
                            color: Theme.wallpaperBadgeBg
                            border.width: Theme.borderWidth
                            border.color: Theme.launcherDivider

                            Text {
                                id: typeBadgeText
                                anchors.centerIn: parent
                                text: wallSlot.modelData.type === "video" ? "VIDEO" : "IMG"
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.monoFamily
                                font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                font.weight: Font.DemiBold
                            }
                        }

                        // Badge Activo / Aplicando
                        Rectangle {
                            visible: wallSlot.isActive || wallSlot.isApplying
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: Math.round(Theme.spacingXs * Config.uiScale)
                            implicitHeight: Math.round(Theme.launcherWallpaperBadgeHeight * Config.uiScale)
                            implicitWidth: Math.round(activeBadgeRow.implicitWidth + Math.round(10 * Config.uiScale))
                            radius: Theme.radiusSm
                            color: wallSlot.isApplying ? Theme.wallpaperBadgeBg : Theme.surfaceAccent
                            border.width: wallSlot.isApplying ? Theme.borderWidth : 0
                            border.color: Theme.accentBorder

                            RowLayout {
                                id: activeBadgeRow
                                anchors.centerIn: parent
                                spacing: Math.round(3 * Config.uiScale)

                                LauncherGlyph {
                                    visible: !wallSlot.isApplying
                                    name: "check"
                                    size: Math.round(9 * Config.uiScale)
                                    strokeColor: Theme.textInverse
                                }

                                Text {
                                    text: wallSlot.isApplying ? "Aplicando..." : "Activo"
                                    renderType: Text.NativeRendering
                                    color: wallSlot.isApplying ? Theme.textPrimary : Theme.textInverse
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: root.cardFooterHeight
                        color: (wallSlot.isSelected || wallSlot.isHovered)
                            ? Theme.launcherTileHoverBg
                            : Theme.launcherDetailBg

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            verticalAlignment: Text.AlignVCenter
                            text: (wallSlot.modelData && wallSlot.modelData.name) ? String(wallSlot.modelData.name) : ""
                            renderType: Text.NativeRendering
                            color: (wallSlot.isActive || wallSlot.isSelected) ? Theme.textPrimary : Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: (wallSlot.isActive || wallSlot.isSelected) ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                        }
                    }
                }

                MouseArea {
                    id: wallMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: {
                        if (root.selectedIndex !== wallSlot.index)
                            root.indexHovered(wallSlot.index);
                    }
                    onClicked: root.itemActivated(wallSlot.modelData)
                }
            }
        }
    }

        // Vista previa inferior del fondo seleccionado (alto fijo)
        Rectangle {
            visible: root.selectedWallpaperItem !== null
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.minimumWidth: 0
            Layout.preferredHeight: root.previewHeight
            Layout.minimumHeight: root.previewHeight
            Layout.maximumHeight: root.previewHeight
            implicitHeight: root.previewHeight
            clip: true
            radius: Theme.radiusMd
            color: Theme.launcherDetailBg
            border.width: Theme.borderWidth
            border.color: Theme.launcherDivider

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                LauncherGlyph {
                    Layout.fillWidth: false
                    Layout.fillHeight: false
                    name: "wallpaper"
                    size: Math.round(Theme.iconSize * Config.uiScale)
                    strokeColor: (root.selectedWallpaperItem && root.selectedWallpaperItem.isActive)
                        ? Theme.surfaceAccent
                        : Theme.textSecondary
                }

                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.selectedWallpaperItem ? root.selectedWallpaperItem.name : ""
                    renderType: Text.NativeRendering
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }

                Text {
                    visible: root.selectedWallpaperItem !== null
                    Layout.fillWidth: false
                    text: (root.selectedWallpaperItem && root.selectedWallpaperItem.type === "video")
                        ? "Video"
                        : "Imagen"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Rectangle {
                    readonly property int pillH: Math.round(22 * Config.uiScale)
                    Layout.fillWidth: false
                    Layout.fillHeight: false
                    Layout.preferredHeight: pillH
                    Layout.maximumHeight: pillH
                    implicitHeight: pillH
                    implicitWidth: Math.round(wpStatusText.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                    radius: Math.round(height / 2)
                    color: (root.selectedWallpaperItem && root.selectedWallpaperItem.isActive)
                        ? Theme.accentSubtle
                        : Theme.launcherKeycapBg
                    border.width: Theme.borderWidth
                    border.color: (root.selectedWallpaperItem && root.selectedWallpaperItem.isActive)
                        ? Theme.accentBorder
                        : Theme.launcherDivider

                    Text {
                        id: wpStatusText
                        anchors.centerIn: parent
                        text: (root.selectedWallpaperItem && root.selectedWallpaperItem.isActive)
                            ? "Activo"
                            : "Enter aplicar"
                        renderType: Text.NativeRendering
                        color: (root.selectedWallpaperItem && root.selectedWallpaperItem.isActive)
                            ? Theme.surfaceAccent
                            : Theme.textSecondary
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        font.weight: (root.selectedWallpaperItem && root.selectedWallpaperItem.isActive)
                            ? Font.DemiBold
                            : Font.Normal
                    }
                }
            }
        }
    }
}
