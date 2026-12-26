import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../config"
import "../../services"
import "../../theme"

Item {
    id: root

    property var model: []
    property string searchQuery: ""
    property int selectedIndex: 0
    property int focusedPinnedIndex: -1

    signal indexHovered(int index)
    signal itemActivated(var item)
    signal pinToggled(string appId)
    signal focusSearchRequested()

    readonly property int columns: width < Math.round(Theme.launcherFullscreenAppWideThreshold * Config.uiScale)
        ? Theme.launcherFullscreenAppColumnsCompact
        : Theme.launcherFullscreenAppColumns

    // Apps fijadas disponibles (en el orden guardado en Config.pinnedApps)
    readonly property var pinnedItems: {
        if (root.searchQuery.length > 0)
            return [];
        const pinnedIds = Config.pinnedApps || [];
        if (pinnedIds.length === 0 || AppsService.count === 0)
            return [];
        const out = [];
        for (let i = 0; i < pinnedIds.length; i++) {
            const found = AppsService.findById(pinnedIds[i]);
            if (found)
                out.push(found);
        }
        return out;
    }

    readonly property bool showPinnedBand: root.searchQuery.length === 0 && root.pinnedItems.length > 0

    readonly property var currentApp: {
        if (root.showPinnedBand && root.focusedPinnedIndex >= 0 && root.focusedPinnedIndex < root.pinnedItems.length)
            return root.pinnedItems[root.focusedPinnedIndex];
        if (!root.model || root.model.length === 0)
            return null;
        const idx = Math.max(0, Math.min(root.model.length - 1, root.selectedIndex));
        return root.model[idx];
    }

    onSearchQueryChanged: root.focusedPinnedIndex = -1
    onPinnedItemsChanged: {
        if (root.pinnedItems.length === 0)
            root.focusedPinnedIndex = -1;
        else if (root.focusedPinnedIndex >= root.pinnedItems.length)
            root.focusedPinnedIndex = root.pinnedItems.length - 1;
    }

    function resetScroll() {
        root.focusedPinnedIndex = -1;
        appGrid.positionViewAtBeginning();
        pinnedFlick.contentX = 0;
    }

    function positionAtIndex(idx) {
        if (idx >= 0 && idx < appGrid.count)
            appGrid.positionViewAtIndex(idx, GridView.Contain);
    }

    function moveVertical(step) {
        const len = root.model ? root.model.length : 0;
        if (root.showPinnedBand && root.focusedPinnedIndex >= 0) {
            if (step > 0 && len > 0) {
                const target = Math.min(len - 1, Math.min(root.columns - 1, root.focusedPinnedIndex));
                root.focusedPinnedIndex = -1;
                root.indexHovered(target);
                appGrid.positionViewAtIndex(target, GridView.Contain);
            }
            return;
        }
        if (len === 0)
            return;
        if (step < 0 && root.selectedIndex < root.columns && root.showPinnedBand) {
            const pIdx = Math.min(root.pinnedItems.length - 1, root.selectedIndex);
            root.focusedPinnedIndex = Math.max(0, pIdx);
            return;
        }
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + step * root.columns));
        root.indexHovered(next);
        appGrid.positionViewAtIndex(next, GridView.Contain);
    }

    function moveHorizontal(step) {
        if (root.showPinnedBand && root.focusedPinnedIndex >= 0) {
            const pLen = root.pinnedItems.length;
            const nextP = Math.max(0, Math.min(pLen - 1, root.focusedPinnedIndex + step));
            root.focusedPinnedIndex = nextP;
            return;
        }
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + step));
        root.indexHovered(next);
        appGrid.positionViewAtIndex(next, GridView.Contain);
    }

    function movePage(dir) {
        if (root.focusedPinnedIndex >= 0) {
            if (dir > 0)
                root.moveVertical(1);
            return;
        }
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + dir * root.columns * 3));
        root.indexHovered(next);
        appGrid.positionViewAtIndex(next, GridView.Contain);
    }

    function currentItem() {
        return root.currentApp;
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Math.round(Theme.spacingMd * Config.uiScale)

        // Banda compacta superior de Fijadas (solo sin búsqueda activa)
        ColumnLayout {
            visible: root.showPinnedBand
            Layout.fillWidth: true
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                LauncherGlyph {
                    name: "pin"
                    filled: true
                    size: Math.round(11 * Config.uiScale)
                    strokeColor: Theme.surfaceAccent
                }

                Text {
                    text: "Fijadas"
                    renderType: Text.NativeRendering
                    color: Theme.textSecondary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    implicitHeight: Theme.borderWidth
                    color: Theme.launcherFullscreenSeparator
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.round((Theme.launcherFullscreenPinnedCellHeight + Theme.spacingSm * 2) * Config.uiScale)
                radius: Theme.radiusLg
                color: Theme.launcherFullscreenPinnedBg
                border.width: Theme.borderWidth
                border.color: Theme.glassBorderSubtle

                Flickable {
                    id: pinnedFlick
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                    contentWidth: pinnedRow.implicitWidth
                    contentHeight: height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    RowLayout {
                        id: pinnedRow
                        height: parent.height
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        Repeater {
                            model: root.pinnedItems

                            Item {
                                id: pinnedSlot
                                required property var modelData
                                required property int index
                                readonly property bool isFocused: root.focusedPinnedIndex === pinnedSlot.index
                                readonly property bool isHovered: pinnedMouse.containsMouse

                                implicitWidth: Math.round(Theme.launcherFullscreenPinnedCellWidth * Config.uiScale)
                                implicitHeight: Math.round(Theme.launcherFullscreenPinnedCellHeight * Config.uiScale)

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.launcherFullscreenAppCardRadius
                                    scale: (Theme.animationsEnabled && (pinnedSlot.isFocused || pinnedSlot.isHovered))
                                        ? Theme.launcherFullscreenAppCardHoverScale
                                        : 1.0
                                    color: pinnedSlot.isFocused
                                        ? Theme.launcherFullscreenTileSelectedBg
                                        : (pinnedSlot.isHovered ? Theme.launcherFullscreenTileHoverBg : Theme.transparent)
                                    border.width: Theme.borderWidth
                                    border.color: pinnedSlot.isFocused
                                        ? Theme.surfaceAccent
                                        : (pinnedSlot.isHovered ? Theme.accentBorder : Theme.transparent)

                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: Theme.launcherFullscreenAppCardAnimMs
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                    Behavior on color {
                                        ColorAnimation { duration: Theme.launcherFullscreenAppCardAnimMs }
                                    }
                                    Behavior on border.color {
                                        ColorAnimation { duration: Theme.launcherFullscreenAppCardAnimMs }
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                        anchors.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                        anchors.topMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                        anchors.bottomMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        Rectangle {
                                            Layout.alignment: Qt.AlignHCenter
                                            implicitWidth: Math.round(Theme.launcherFullscreenPinnedPlateSize * Config.uiScale)
                                            implicitHeight: Math.round(Theme.launcherFullscreenPinnedPlateSize * Config.uiScale)
                                            radius: Theme.radiusMd
                                            color: Theme.launcherFullscreenIconPlateBg
                                            border.width: Theme.borderWidth
                                            border.color: pinnedSlot.isFocused ? Theme.accentBorder : Theme.launcherFullscreenIconPlateBorder

                                            IconImage {
                                                anchors.centerIn: parent
                                                width: Math.round(Theme.launcherFullscreenPinnedIconSize * Config.uiScale)
                                                height: Math.round(Theme.launcherFullscreenPinnedIconSize * Config.uiScale)
                                                visible: pinnedSlot.modelData.iconSource.length > 0
                                                source: pinnedSlot.modelData.iconSource
                                                asynchronous: true
                                                mipmap: true
                                                backer.cache: true
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                visible: pinnedSlot.modelData.iconSource.length === 0
                                                text: pinnedSlot.modelData.initial
                                                renderType: Text.NativeRendering
                                                color: pinnedSlot.isFocused ? Theme.surfaceAccent : Theme.textSecondary
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Math.round(Theme.fontSizeTitle * Config.uiScale)
                                                font.weight: Font.DemiBold
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: pinnedSlot.modelData.name
                                            renderType: Text.NativeRendering
                                            color: pinnedSlot.isFocused ? Theme.textPrimary : Theme.textSecondary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            font.weight: pinnedSlot.isFocused ? Font.DemiBold : Font.Medium
                                            maximumLineCount: 1
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        id: pinnedMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: root.focusedPinnedIndex = pinnedSlot.index
                                        onClicked: function(mouse) {
                                            if (mouse.button === Qt.RightButton) {
                                                root.pinToggled(pinnedSlot.modelData.id);
                                                root.focusSearchRequested();
                                                return;
                                            }
                                            root.itemActivated(pinnedSlot.modelData);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Etiqueta discreta de sección principal (cuando hay Fijadas arriba)
        RowLayout {
            visible: root.showPinnedBand && root.model.length > 0
            Layout.fillWidth: true
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            Text {
                text: "Todas las aplicaciones"
                renderType: Text.NativeRendering
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                font.weight: Font.Medium
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.launcherFullscreenSeparator
            }
        }

        // Grilla principal virtualizada de 6 (o 5) columnas — cero saturación
        GridView {
            id: appGrid
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: Math.floor(Math.max(1, width) / Math.max(1, root.columns))
            cellHeight: Math.round(Theme.launcherFullscreenAppCellHeight * Config.uiScale)
            cacheBuffer: cellHeight * 3
            model: root.model

            delegate: Item {
                id: appSlot
                required property var modelData
                required property int index

                readonly property bool isSelected: root.focusedPinnedIndex < 0 && appSlot.index === root.selectedIndex
                readonly property bool isHovered: appMouse.containsMouse
                readonly property bool isPinned: Boolean(appSlot.modelData && appSlot.modelData.id && Config.isPinned(appSlot.modelData.id))
                readonly property int gap: Math.round(Theme.launcherFullscreenAppCardGap * Config.uiScale)

                width: appGrid.cellWidth
                height: appGrid.cellHeight

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: Math.round(appSlot.gap / 2)
                    radius: Theme.launcherFullscreenAppCardRadius
                    scale: (Theme.animationsEnabled && (appSlot.isSelected || appSlot.isHovered))
                        ? Theme.launcherFullscreenAppCardHoverScale
                        : 1.0
                    z: (appSlot.isSelected || appSlot.isHovered) ? 2 : 0
                    color: appSlot.isSelected
                        ? Theme.launcherFullscreenTileSelectedBg
                        : (appSlot.isHovered ? Theme.launcherFullscreenTileHoverBg : Theme.transparent)
                    border.width: Theme.borderWidth
                    border.color: appSlot.isSelected
                        ? Theme.surfaceAccent
                        : (appSlot.isHovered ? Theme.accentBorder : Theme.transparent)

                    Behavior on scale {
                        NumberAnimation {
                            duration: Theme.launcherFullscreenAppCardAnimMs
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on color {
                        ColorAnimation { duration: Theme.launcherFullscreenAppCardAnimMs }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: Theme.launcherFullscreenAppCardAnimMs }
                    }

                    // Punto sutil de fijada en esquina superior derecha
                    Rectangle {
                        visible: appSlot.isPinned
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                        width: Math.round(6 * Config.uiScale)
                        height: Math.round(6 * Config.uiScale)
                        radius: Theme.radiusPill
                        color: Theme.surfaceAccent
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        anchors.topMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        anchors.bottomMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        // Placa sutil redondeada con ícono grande de 56 px
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: Math.round(Theme.launcherFullscreenAppPlateSize * Config.uiScale)
                            implicitHeight: Math.round(Theme.launcherFullscreenAppPlateSize * Config.uiScale)
                            radius: Theme.launcherFullscreenAppPlateRadius
                            color: Theme.launcherFullscreenIconPlateBg
                            border.width: Theme.borderWidth
                            border.color: appSlot.isSelected
                                ? Theme.accentBorder
                                : Theme.launcherFullscreenIconPlateBorder

                            IconImage {
                                anchors.centerIn: parent
                                width: Math.round(Theme.launcherFullscreenAppIconSize * Config.uiScale)
                                height: Math.round(Theme.launcherFullscreenAppIconSize * Config.uiScale)
                                visible: Boolean(appSlot.modelData && appSlot.modelData.iconSource && appSlot.modelData.iconSource.length > 0)
                                source: (appSlot.modelData && appSlot.modelData.iconSource) ? String(appSlot.modelData.iconSource) : ""
                                asynchronous: true
                                mipmap: true
                                backer.cache: true
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !appSlot.modelData || !appSlot.modelData.iconSource || appSlot.modelData.iconSource.length === 0
                                text: (appSlot.modelData && appSlot.modelData.initial) ? String(appSlot.modelData.initial) : ""
                                renderType: Text.NativeRendering
                                color: appSlot.isSelected ? Theme.surfaceAccent : Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.sessionFullscreenTitleSize * Config.uiScale)
                                font.weight: Font.DemiBold
                            }
                        }

                        // Únicamente el nombre de la app (máx. 2 líneas centradas)
                        Text {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignTop
                            text: (appSlot.modelData && appSlot.modelData.name) ? String(appSlot.modelData.name) : ""
                            renderType: Text.NativeRendering
                            color: (appSlot.isSelected || appSlot.isHovered) ? Theme.textPrimary : Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                            font.weight: appSlot.isSelected ? Font.DemiBold : Font.Medium
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: appMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onPositionChanged: {
                            if (root.focusedPinnedIndex !== -1)
                                root.focusedPinnedIndex = -1;
                            if (root.selectedIndex !== appSlot.index)
                                root.indexHovered(appSlot.index);
                        }
                        onClicked: function(mouse) {
                            if (mouse.button === Qt.RightButton) {
                                root.pinToggled(appSlot.modelData.id);
                                root.focusSearchRequested();
                                return;
                            }
                            root.itemActivated(appSlot.modelData);
                        }
                    }
                }
            }
        }
    }
}
