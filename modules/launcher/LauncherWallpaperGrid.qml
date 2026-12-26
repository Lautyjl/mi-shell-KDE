import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"
import "../../theme"

Item {
    id: root

    property var model: []
    property int selectedIndex: 0
    property bool fullscreen: false

    signal indexHovered(int index)
    signal itemActivated(var item)

    readonly property int columns: root.fullscreen
        ? Theme.launcherFullscreenWallpaperColumns
        : Math.max(2, Theme.launcherWallpaperGridColumns)

    readonly property int cardGap: Math.round(
        (root.fullscreen ? Theme.launcherFullscreenWallpaperCardSpacing : Theme.launcherWallpaperCardSpacing) * Config.uiScale
    )
    readonly property int cardFooterHeight: Math.round(
        (root.fullscreen ? Theme.launcherFullscreenWallpaperCardFooterHeight : Theme.launcherWallpaperCardFooterHeight) * Config.uiScale
    )
    readonly property int previewHeight: Math.round(
        (root.fullscreen ? Theme.launcherFullscreenWallpaperPreviewHeight : Theme.launcherWallpaperPreviewHeight) * Config.uiScale
    )

    readonly property var selectedWallpaperItem: {
        if (!root.model || root.model.length === 0)
            return null;
        const idx = Math.max(0, Math.min(root.model.length - 1, root.selectedIndex));
        return root.model[idx];
    }

    function resetScroll() {
        wallpaperGrid.positionViewAtBeginning();
    }

    function positionAtIndex(idx) {
        if (idx >= 0 && idx < wallpaperGrid.count)
            wallpaperGrid.positionViewAtIndex(idx, GridView.Contain);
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

    GridView {
        id: wallpaperGrid
        anchors.fill: parent
        anchors.bottomMargin: root.selectedWallpaperItem
            ? (root.previewHeight + Math.round(Theme.spacingSm * Config.uiScale))
            : 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: Math.floor(Math.max(1, width) / Math.max(1, root.columns))
        cellHeight: {
            const cw = Math.max(Math.round(100 * Config.uiScale), cellWidth - root.cardGap);
            const thumbH = Math.round(cw * 9 / 16);
            return thumbH + root.cardFooterHeight + root.cardGap;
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
                radius: root.fullscreen ? Theme.radiusLg : Theme.radiusMd
                clip: true
                scale: (root.fullscreen && Theme.animationsEnabled && (wallSlot.isSelected || wallSlot.isHovered))
                    ? 1.03
                    : 1.0
                z: (wallSlot.isSelected || wallSlot.isHovered) ? 2 : 0
                color: Theme.glassCardBackground
                border.width: (wallSlot.isActive || wallSlot.isSelected)
                    ? Math.round(2 * Config.uiScale)
                    : Theme.borderWidth
                border.color: {
                    if (wallSlot.isActive)
                        return Theme.surfaceAccent;
                    if (wallSlot.isSelected || wallSlot.isHovered)
                        return Theme.accentBorder;
                    return Theme.glassBorderSubtle;
                }

                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.launcherFullscreenAppCardAnimMs
                        easing.type: Easing.OutCubic
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    // Miniatura 16:9 con carga asíncrona
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        Rectangle {
                            anchors.fill: parent
                            color: Theme.glassOverlayBackground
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
                            border.color: Theme.glassBorderSubtle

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

                    // Pie de tarjeta con nombre
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: root.cardFooterHeight
                        color: (wallSlot.isSelected || wallSlot.isHovered)
                            ? Theme.glassCardHoverBackground
                            : Theme.glassCardBackground

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            verticalAlignment: Text.AlignVCenter
                            text: (wallSlot.modelData && wallSlot.modelData.name) ? String(wallSlot.modelData.name) : ""
                            renderType: Text.NativeRendering
                            color: (wallSlot.isActive || wallSlot.isSelected) ? Theme.textPrimary : Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round((root.fullscreen ? Theme.fontSizeSm : Theme.fontSizeXs) * Config.uiScale)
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

    // Vista previa inferior del fondo seleccionado
    Rectangle {
        visible: root.selectedWallpaperItem !== null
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
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            LauncherGlyph {
                name: "wallpaper"
                size: Math.round(Theme.iconSize * Config.uiScale)
                strokeColor: (root.selectedWallpaperItem && root.selectedWallpaperItem.isActive)
                    ? Theme.surfaceAccent
                    : Theme.textSecondary
            }

            Text {
                Layout.fillWidth: true
                text: root.selectedWallpaperItem ? root.selectedWallpaperItem.name : ""
                renderType: Text.NativeRendering
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: Math.round((root.fullscreen ? Theme.fontSizeMd : Theme.fontSizeSm) * Config.uiScale)
                font.weight: Font.Medium
                elide: Text.ElideRight
            }

            Text {
                visible: root.selectedWallpaperItem !== null
                text: (root.selectedWallpaperItem && root.selectedWallpaperItem.type === "video")
                    ? "Video"
                    : "Imagen"
                renderType: Text.NativeRendering
                color: Theme.textMuted
                font.family: Theme.monoFamily
                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
            }

            Rectangle {
                implicitHeight: Math.round((root.fullscreen ? 24 : 20) * Config.uiScale)
                implicitWidth: Math.round(wpStatusText.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                radius: Theme.radiusPill
                color: (root.selectedWallpaperItem && root.selectedWallpaperItem.isActive)
                    ? Theme.accentSubtle
                    : Theme.launcherKeycapBg
                border.width: (root.selectedWallpaperItem && root.selectedWallpaperItem.isActive)
                    ? Theme.borderWidth
                    : 0
                border.color: Theme.accentBorder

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
