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
    property string categoryId: "all"
    property int selectedIndex: 0
    property int focusedTopIndex: -1
    property bool showHiddenApps: false

    signal indexHovered(int index)
    signal itemActivated(var item)
    signal contextMenuRequested(var item, real localX, real localY)
    signal toggleShowHiddenRequested()

    readonly property int columns: Theme.launcherGridColumns

    // Apps fijadas (hasta 5 en una sola fila limpia); si no hay fijadas, muestra Recientes
    readonly property var pinnedItems: {
        const pinnedIds = Config.pinnedApps || [];
        if (pinnedIds.length === 0 || AppsService.count === 0)
            return [];
        const out = [];
        for (let i = 0; i < pinnedIds.length && out.length < root.columns; i++) {
            const found = AppsService.findById(pinnedIds[i]);
            if (found && !Config.isHiddenApp(found.id))
                out.push(found);
        }
        return out;
    }

    readonly property var recentItems: {
        if (root.pinnedItems.length > 0)
            return [];
        const recentIds = Config.recentApps || [];
        if (recentIds.length === 0 || AppsService.count === 0)
            return [];
        const out = [];
        for (let i = 0; i < recentIds.length && out.length < root.columns; i++) {
            const found = AppsService.findById(recentIds[i]);
            if (found && !Config.isHiddenApp(found.id))
                out.push(found);
        }
        return out;
    }

    readonly property var topBandItems: root.pinnedItems.length > 0 ? root.pinnedItems : root.recentItems
    readonly property bool topBandIsPinned: root.pinnedItems.length > 0
    readonly property bool showTopBand: root.searchQuery.length === 0 && root.categoryId === "all" && root.topBandItems.length > 0
    readonly property int hiddenCount: (Config.hiddenApps || []).length

    // Mapa de letras iniciales (A–Z) presentes en el modelo actual para el índice lateral
    readonly property var availableLetters: {
        const map = ({});
        const list = root.model || [];
        for (let i = 0; i < list.length; i++) {
            const letter = root._initialLetter(list[i]);
            if (letter.length > 0 && map[letter] === undefined)
                map[letter] = i;
        }
        return map;
    }

    readonly property string activeLetter: {
        const list = root.model || [];
        if (root.focusedTopIndex >= 0 || list.length === 0)
            return "";
        const idx = Math.max(0, Math.min(list.length - 1, root.selectedIndex));
        return root._initialLetter(list[idx]);
    }

    readonly property var currentApp: {
        if (root.showTopBand && root.focusedTopIndex >= 0 && root.focusedTopIndex < root.topBandItems.length)
            return root.topBandItems[root.focusedTopIndex];
        if (!root.model || root.model.length === 0)
            return null;
        const idx = Math.max(0, Math.min(root.model.length - 1, root.selectedIndex));
        return root.model[idx];
    }

    function _initialLetter(app) {
        if (!app || !app.nameNorm || app.nameNorm.length === 0)
            return "";
        const ch = app.nameNorm.charAt(0).toUpperCase();
        if (ch >= "A" && ch <= "Z")
            return ch;
        return "";
    }

    function scrollToLetter(letter) {
        const key = String(letter || "").toUpperCase();
        const idx = root.availableLetters[key];
        if (idx === undefined)
            return false;
        root.focusedTopIndex = -1;
        root.indexHovered(idx);
        appGrid.positionViewAtIndex(idx, GridView.Beginning);
        return true;
    }

    onSearchQueryChanged: root.focusedTopIndex = -1
    onCategoryIdChanged: root.focusedTopIndex = -1
    onTopBandItemsChanged: {
        if (root.topBandItems.length === 0)
            root.focusedTopIndex = -1;
        else if (root.focusedTopIndex >= root.topBandItems.length)
            root.focusedTopIndex = root.topBandItems.length - 1;
    }

    function resetScroll() {
        root.focusedTopIndex = -1;
        appGrid.positionViewAtBeginning();
    }

    function moveVertical(step) {
        const len = root.model ? root.model.length : 0;
        if (root.showTopBand && root.focusedTopIndex >= 0) {
            if (step > 0 && len > 0) {
                const target = Math.min(len - 1, Math.min(root.columns - 1, root.focusedTopIndex));
                root.focusedTopIndex = -1;
                root.indexHovered(target);
                appGrid.positionViewAtIndex(target, GridView.Contain);
            }
            return;
        }
        if (len === 0)
            return;
        if (step < 0 && root.selectedIndex < root.columns && root.showTopBand) {
            const pIdx = Math.min(root.topBandItems.length - 1, root.selectedIndex);
            root.focusedTopIndex = Math.max(0, pIdx);
            return;
        }
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + step * root.columns));
        root.indexHovered(next);
        appGrid.positionViewAtIndex(next, GridView.Contain);
    }

    function moveHorizontal(step) {
        if (root.showTopBand && root.focusedTopIndex >= 0) {
            const pLen = root.topBandItems.length;
            const nextP = Math.max(0, Math.min(pLen - 1, root.focusedTopIndex + step));
            root.focusedTopIndex = nextP;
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
        if (root.focusedTopIndex >= 0) {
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
        spacing: Math.round(Theme.spacingSm * Config.uiScale)

        // Banda superior limpia (Fijadas o Recientes): 1 sola fila de hasta 5 ítems sin marco pesado
        ColumnLayout {
            visible: root.showTopBand
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.minimumWidth: 0
            spacing: Math.round(Theme.spacingXs * Config.uiScale)

            RowLayout {
                readonly property int bandHeaderH: Math.round(18 * Config.uiScale)
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumWidth: 0
                Layout.preferredHeight: bandHeaderH
                Layout.maximumHeight: bandHeaderH
                Layout.leftMargin: Math.round(Theme.spacingXs * Config.uiScale)
                Layout.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                LauncherGlyph {
                    name: root.topBandIsPinned ? "pin" : "clock"
                    filled: root.topBandIsPinned
                    size: Math.round(11 * Config.uiScale)
                    strokeColor: Theme.surfaceAccent
                }

                Text {
                    text: root.topBandIsPinned ? "Fijadas" : "Recientes"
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
                    color: Theme.launcherDivider
                }
            }

            RowLayout {
                readonly property int pinnedH: Math.round(Theme.launcherPinnedRowHeight * Config.uiScale)
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumWidth: 0
                Layout.preferredHeight: pinnedH
                Layout.maximumHeight: pinnedH
                spacing: Math.round(Theme.launcherGridCardGap * Config.uiScale)

                Repeater {
                    model: root.topBandItems

                    Item {
                        id: topSlot
                        required property var modelData
                        required property int index
                        readonly property bool isFocused: root.focusedTopIndex === topSlot.index
                        readonly property bool isHovered: topMouse.containsMouse
                        readonly property int slotH: Math.round(Theme.launcherPinnedRowHeight * Config.uiScale)

                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 0
                        Layout.preferredHeight: slotH
                        Layout.maximumHeight: slotH
                        implicitHeight: slotH

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.launcherGridCardRadius
                            scale: (Theme.animationsEnabled && (topSlot.isFocused || topSlot.isHovered))
                                ? Theme.launcherTileHoverScale
                                : 1.0
                            color: topSlot.isFocused
                                ? Theme.launcherTileSelectedBg
                                : (topSlot.isHovered ? Theme.launcherTileHoverBg : Theme.transparent)
                            border.width: Theme.borderWidth
                            border.color: topSlot.isFocused
                                ? Theme.launcherTileSelectedBorder
                                : Theme.transparent

                            Behavior on scale {
                                NumberAnimation {
                                    duration: Theme.launcherTileAnimMs
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Behavior on color {
                                ColorAnimation { duration: Theme.launcherTileAnimMs }
                            }
                            Behavior on border.color {
                                ColorAnimation { duration: Theme.launcherTileAnimMs }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                anchors.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                anchors.topMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                anchors.bottomMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    implicitWidth: Math.round(Theme.launcherPinnedIconSize * Config.uiScale)
                                    implicitHeight: Math.round(Theme.launcherPinnedIconSize * Config.uiScale)

                                    IconImage {
                                        anchors.fill: parent
                                        visible: Boolean(topSlot.modelData && topSlot.modelData.iconSource && topSlot.modelData.iconSource.length > 0)
                                        source: (topSlot.modelData && topSlot.modelData.iconSource) ? String(topSlot.modelData.iconSource) : ""
                                        asynchronous: true
                                        mipmap: true
                                        backer.cache: true
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Theme.radiusMd
                                        visible: !topSlot.modelData || !topSlot.modelData.iconSource || topSlot.modelData.iconSource.length === 0
                                        color: Theme.launcherIconPlateBg
                                        border.width: Theme.borderWidth
                                        border.color: Theme.launcherIconPlateBorder

                                        Text {
                                            anchors.centerIn: parent
                                            text: (topSlot.modelData && topSlot.modelData.initial) ? String(topSlot.modelData.initial) : ""
                                            renderType: Text.NativeRendering
                                            color: topSlot.isFocused ? Theme.surfaceAccent : Theme.textSecondary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeLg * Config.uiScale)
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: (topSlot.modelData && topSlot.modelData.name) ? String(topSlot.modelData.name) : ""
                                    renderType: Text.NativeRendering
                                    color: (topSlot.isFocused || topSlot.isHovered) ? Theme.textPrimary : Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: topSlot.isFocused ? Font.DemiBold : Font.Medium
                                    maximumLineCount: 1
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: topMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.focusedTopIndex = topSlot.index
                                onClicked: function(mouse) {
                                    if (mouse.button === Qt.RightButton) {
                                        const pt = topMouse.mapToItem(root, mouse.x, mouse.y);
                                        root.contextMenuRequested(topSlot.modelData, pt.x, pt.y);
                                        return;
                                    }
                                    root.itemActivated(topSlot.modelData);
                                }
                            }
                        }
                    }
                }

                // Relleno invisible si hay menos de 5 fijadas/recientes para mantener 5 columnas alineadas
                Repeater {
                    model: Math.max(0, root.columns - root.topBandItems.length)
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        implicitHeight: Math.round(Theme.launcherPinnedRowHeight * Config.uiScale)
                    }
                }
            }
        }

        // Encabezado discreto "Todas las aplicaciones" (+ enlace sutil si hay apps ocultas)
        RowLayout {
            readonly property int headerH: Math.round(Theme.launcherSectionHeaderHeight * Config.uiScale)
            visible: root.model.length > 0 || root.hiddenCount > 0
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.minimumWidth: 0
            Layout.preferredHeight: headerH
            Layout.maximumHeight: headerH
            Layout.leftMargin: Math.round(Theme.spacingXs * Config.uiScale)
            Layout.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            Text {
                text: root.categoryId === "all" && root.searchQuery.length === 0
                    ? "Todas las aplicaciones"
                    : (root.model.length === 1 ? "1 aplicación" : `${root.model.length} aplicaciones`)
                renderType: Text.NativeRendering
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                font.weight: Font.Medium
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.launcherDivider
            }

            Rectangle {
                readonly property int pillH: Math.round(20 * Config.uiScale)
                visible: root.hiddenCount > 0
                Layout.fillWidth: false
                Layout.fillHeight: false
                Layout.preferredHeight: pillH
                Layout.maximumHeight: pillH
                implicitHeight: pillH
                implicitWidth: Math.round(hiddenToggleRow.implicitWidth + Math.round(12 * Config.uiScale))
                radius: Math.round(height / 2)
                color: root.showHiddenApps
                    ? Theme.launcherTileSelectedBg
                    : (hiddenToggleMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent)
                border.width: root.showHiddenApps ? Theme.borderWidth : 0
                border.color: Theme.launcherTileSelectedBorder

                RowLayout {
                    id: hiddenToggleRow
                    anchors.centerIn: parent
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                    LauncherGlyph {
                        name: root.showHiddenApps ? "eye" : "eye_off"
                        size: Math.round(10 * Config.uiScale)
                        strokeColor: root.showHiddenApps ? Theme.surfaceAccent : Theme.textMuted
                    }

                    Text {
                        text: root.showHiddenApps
                            ? "Ocultar ocultas"
                            : `${root.hiddenCount} oculta${root.hiddenCount === 1 ? "" : "s"}`
                        renderType: Text.NativeRendering
                        color: root.showHiddenApps ? Theme.surfaceAccent : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }
                }

                MouseArea {
                    id: hiddenToggleMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleShowHiddenRequested()
                }
            }
        }

        // Grilla principal virtualizada de 5 columnas — íconos limpios sin caja en reposo
        GridView {
            id: appGrid
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: Math.max(1, Math.floor(Math.max(1, width) / Math.max(1, root.columns)))
            cellHeight: Math.max(1, Math.round(Theme.launcherGridCellHeight * Config.uiScale))
            cacheBuffer: cellHeight * 3
            model: root.model

            delegate: Item {
                id: appSlot
                required property var modelData
                required property int index

                readonly property bool isSelected: root.focusedTopIndex < 0 && appSlot.index === root.selectedIndex
                readonly property bool isHovered: appMouse.containsMouse
                readonly property bool isPinned: Boolean(appSlot.modelData && appSlot.modelData.id && Config.isPinned(appSlot.modelData.id))
                readonly property bool isHidden: Boolean(appSlot.modelData && appSlot.modelData.id && Config.isHiddenApp(appSlot.modelData.id))
                readonly property int gap: Math.round(Theme.launcherGridCardGap * Config.uiScale)

                width: appGrid.cellWidth
                height: appGrid.cellHeight

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: Math.round(appSlot.gap / 2)
                    radius: Theme.launcherGridCardRadius
                    opacity: appSlot.isHidden ? Theme.mutedOpacity : 1.0
                    scale: (Theme.animationsEnabled && (appSlot.isSelected || appSlot.isHovered))
                        ? Theme.launcherTileHoverScale
                        : 1.0
                    z: (appSlot.isSelected || appSlot.isHovered) ? 2 : 0
                    color: appSlot.isSelected
                        ? Theme.launcherTileSelectedBg
                        : (appSlot.isHovered ? Theme.launcherTileHoverBg : Theme.transparent)
                    border.width: Theme.borderWidth
                    border.color: appSlot.isSelected
                        ? Theme.launcherTileSelectedBorder
                        : Theme.transparent

                    Behavior on scale {
                        NumberAnimation {
                            duration: Theme.launcherTileAnimMs
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on color {
                        ColorAnimation { duration: Theme.launcherTileAnimMs }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: Theme.launcherTileAnimMs }
                    }

                    // Punto sutil de app fijada
                    Rectangle {
                        visible: appSlot.isPinned
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                        width: Math.round(5 * Config.uiScale)
                        height: Math.round(5 * Config.uiScale)
                        radius: Theme.radiusPill
                        color: Theme.surfaceAccent
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingXs * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                        anchors.topMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        anchors.bottomMargin: Math.round(Theme.spacingXs * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        // Ícono grande directo (sin recuadro en reposo)
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: Math.round(Theme.launcherGridIconSize * Config.uiScale)
                            implicitHeight: Math.round(Theme.launcherGridIconSize * Config.uiScale)

                            IconImage {
                                anchors.fill: parent
                                visible: Boolean(appSlot.modelData && appSlot.modelData.iconSource && appSlot.modelData.iconSource.length > 0)
                                source: (appSlot.modelData && appSlot.modelData.iconSource) ? String(appSlot.modelData.iconSource) : ""
                                asynchronous: true
                                mipmap: true
                                backer.cache: true
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusMd
                                visible: !appSlot.modelData || !appSlot.modelData.iconSource || appSlot.modelData.iconSource.length === 0
                                color: Theme.launcherIconPlateBg
                                border.width: Theme.borderWidth
                                border.color: Theme.launcherIconPlateBorder

                                Text {
                                    anchors.centerIn: parent
                                    text: (appSlot.modelData && appSlot.modelData.initial) ? String(appSlot.modelData.initial) : ""
                                    renderType: Text.NativeRendering
                                    color: appSlot.isSelected ? Theme.surfaceAccent : Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeTitle * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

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
                            font.weight: appSlot.isSelected ? Font.DemiBold : Font.Normal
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
                            if (root.focusedTopIndex !== -1)
                                root.focusedTopIndex = -1;
                            if (root.selectedIndex !== appSlot.index)
                                root.indexHovered(appSlot.index);
                        }
                        onClicked: function(mouse) {
                            if (mouse.button === Qt.RightButton) {
                                const pt = appMouse.mapToItem(root, mouse.x, mouse.y);
                                root.contextMenuRequested(appSlot.modelData, pt.x, pt.y);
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
