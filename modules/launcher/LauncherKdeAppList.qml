pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../config"
import "../../services"
import "../../theme"

Item {
    id: root

    property var model: []
    property int selectedIndex: 0
    property string categoryId: "all"
    property string kdeSection: "all"
    property string searchQuery: ""
    property bool showHiddenApps: false

    signal indexHovered(int index)
    signal itemActivated(var item)
    signal categorySelected(string catId)
    signal contextMenuRequested(var item, real localX, real localY)
    signal toggleShowHiddenRequested()

    readonly property bool showSidebar: root.searchQuery.length === 0 && root.kdeSection === "all"
    readonly property int sidebarWidth: Math.round(Theme.launcherKdeSidebarWidth * Config.uiScale)
    readonly property int hiddenCount: (Config.hiddenApps || []).length

    readonly property var currentApp: {
        if (!root.model || root.model.length === 0)
            return null;
        const idx = Math.max(0, Math.min(root.model.length - 1, root.selectedIndex));
        return root.model[idx];
    }

    function resetScroll() {
        listView.positionViewAtBeginning();
    }

    function moveVertical(step) {
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + step));
        root.indexHovered(next);
        listView.positionViewAtIndex(next, ListView.Contain);
    }

    function movePage(dir) {
        const len = root.model ? root.model.length : 0;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + dir * 7));
        root.indexHovered(next);
        listView.positionViewAtIndex(next, ListView.Contain);
    }

    function currentItem() {
        return root.currentApp;
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // Panel lateral de categorías estilo Kickoff (solo en Aplicaciones sin búsqueda)
        Rectangle {
            visible: root.showSidebar
            Layout.preferredWidth: root.sidebarWidth
            Layout.minimumWidth: root.sidebarWidth
            Layout.maximumWidth: root.sidebarWidth
            Layout.fillWidth: false
            Layout.fillHeight: true
            clip: true
            color: Theme.launcherKdeSidebarBg

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Theme.borderWidth
                color: Theme.launcherDivider
            }

            Flickable {
                anchors.fill: parent
                anchors.topMargin: Math.round(Theme.spacingSm * Config.uiScale)
                anchors.bottomMargin: Math.round(Theme.spacingSm * Config.uiScale)
                anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                contentWidth: width
                contentHeight: catCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: catCol
                    width: parent.width
                    spacing: Math.round(2 * Config.uiScale)

                    Repeater {
                        model: AppsService.availableCategories

                        Rectangle {
                            id: catRow
                            required property var modelData
                            readonly property bool isActive: root.categoryId === modelData.id

                            width: catCol.width
                            height: Math.round(Theme.launcherKdeCategoryRowHeight * Config.uiScale)
                            radius: Theme.radiusSm
                            color: catRow.isActive
                                ? Theme.launcherTileSelectedBg
                                : (catMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent)
                            border.width: Theme.borderWidth
                            border.color: catRow.isActive ? Theme.launcherTileSelectedBorder : Theme.transparent

                            Behavior on color {
                                ColorAnimation { duration: Theme.launcherTileAnimMs }
                            }

                            Rectangle {
                                visible: catRow.isActive
                                anchors.left: parent.left
                                anchors.leftMargin: Math.round(3 * Config.uiScale)
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.round(Theme.launcherIndicatorWidth * Config.uiScale)
                                height: Math.round(16 * Config.uiScale)
                                radius: Math.round(width / 2)
                                color: Theme.surfaceAccent
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale + Theme.spacingXs * Config.uiScale)
                                anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                LauncherGlyph {
                                    Layout.fillWidth: false
                                    Layout.fillHeight: false
                                    name: catRow.modelData.icon
                                    size: Math.round(Theme.iconSize * Config.uiScale)
                                    strokeColor: catRow.isActive
                                        ? Theme.surfaceAccent
                                        : (catMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: catRow.modelData.label
                                    renderType: Text.NativeRendering
                                    color: catRow.isActive
                                        ? Theme.textPrimary
                                        : (catMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: catRow.isActive ? Font.DemiBold : Font.Normal
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: catMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.categorySelected(catRow.modelData.id)
                            }
                        }
                    }
                }
            }
        }

        // Lista principal scrolleable de aplicaciones
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 0
            clip: true

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                anchors.topMargin: Math.round(Theme.spacingSm * Config.uiScale)
                anchors.bottomMargin: Math.round(Theme.spacingSm * Config.uiScale)
                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                RowLayout {
                    visible: root.searchQuery.length > 0 || root.hiddenCount > 0
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: Math.round(Theme.launcherSectionHeaderHeight * Config.uiScale)
                    Layout.maximumHeight: Math.round(Theme.launcherSectionHeaderHeight * Config.uiScale)
                    Layout.leftMargin: Math.round(Theme.spacingXs * Config.uiScale)
                    Layout.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: {
                            const n = root.model ? root.model.length : 0;
                            if (root.searchQuery.length > 0)
                                return n === 1 ? "1 resultado" : `${n} resultados`;
                            return n === 1 ? "1 aplicación" : `${n} aplicaciones`;
                        }
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        readonly property int pillH: Math.round(20 * Config.uiScale)
                        visible: root.hiddenCount > 0
                        Layout.fillWidth: false
                        Layout.fillHeight: false
                        Layout.preferredHeight: pillH
                        Layout.maximumHeight: pillH
                        implicitHeight: pillH
                        implicitWidth: Math.round(hiddenRow.implicitWidth + Math.round(12 * Config.uiScale))
                        radius: Math.round(height / 2)
                        color: root.showHiddenApps
                            ? Theme.launcherTileSelectedBg
                            : (hiddenMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent)
                        border.width: root.showHiddenApps ? Theme.borderWidth : 0
                        border.color: Theme.launcherTileSelectedBorder

                        RowLayout {
                            id: hiddenRow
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
                            id: hiddenMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleShowHiddenRequested()
                        }
                    }
                }

                ListView {
                    id: listView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    Layout.minimumHeight: 0
                    clip: true
                    spacing: Math.round(2 * Config.uiScale)
                    boundsBehavior: Flickable.StopAtBounds
                    cacheBuffer: Math.round(Theme.launcherKdeAppRowHeight * Config.uiScale * 6)
                    model: root.model

                    delegate: Rectangle {
                        id: appRow
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: appRow.index === root.selectedIndex
                        readonly property bool isPinned: Boolean(appRow.modelData && appRow.modelData.id && Config.isPinned(appRow.modelData.id))
                        readonly property bool isHidden: Boolean(appRow.modelData && appRow.modelData.id && Config.isHiddenApp(appRow.modelData.id))
                        readonly property string rowSubtitle: {
                            if (!appRow.modelData)
                                return "";
                            const sub = appRow.modelData.subtitle ? String(appRow.modelData.subtitle).trim() : "";
                            if (sub.length > 0)
                                return sub;
                            return appRow.modelData.primaryCategory ? String(appRow.modelData.primaryCategory) : "";
                        }

                        width: listView.width
                        height: Math.round(Theme.launcherKdeAppRowHeight * Config.uiScale)
                        radius: Theme.radiusSm
                        clip: true
                        opacity: appRow.isHidden ? Theme.mutedOpacity : 1.0
                        color: appRow.isSelected
                            ? Theme.launcherTileSelectedBg
                            : (rowMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent)
                        border.width: Theme.borderWidth
                        border.color: appRow.isSelected ? Theme.launcherTileSelectedBorder : Theme.transparent

                        Behavior on color {
                            ColorAnimation { duration: Theme.launcherTileAnimMs }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: Theme.launcherTileAnimMs }
                        }

                        Rectangle {
                            visible: appRow.isSelected
                            anchors.left: parent.left
                            anchors.leftMargin: Math.round(3 * Config.uiScale)
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.round(Theme.launcherIndicatorWidth * Config.uiScale)
                            height: Math.round(18 * Config.uiScale)
                            radius: Math.round(width / 2)
                            color: Theme.surfaceAccent
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale + Theme.spacingXs * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale + Theme.spacingXs * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale + Theme.spacingXs * Config.uiScale)

                            Item {
                                readonly property int iconBox: Math.round(Theme.launcherKdeAppIconSize * Config.uiScale)
                                Layout.fillWidth: false
                                Layout.fillHeight: false
                                Layout.preferredWidth: iconBox
                                Layout.preferredHeight: iconBox
                                implicitWidth: iconBox
                                implicitHeight: iconBox

                                IconImage {
                                    anchors.fill: parent
                                    visible: Boolean(appRow.modelData && appRow.modelData.iconSource && appRow.modelData.iconSource.length > 0)
                                    source: (appRow.modelData && appRow.modelData.iconSource) ? String(appRow.modelData.iconSource) : ""
                                    asynchronous: true
                                    mipmap: true
                                    backer.cache: true
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.radiusSm
                                    visible: !appRow.modelData || !appRow.modelData.iconSource || appRow.modelData.iconSource.length === 0
                                    color: Theme.launcherIconPlateBg
                                    border.width: Theme.borderWidth
                                    border.color: Theme.launcherIconPlateBorder

                                    Text {
                                        anchors.centerIn: parent
                                        text: (appRow.modelData && appRow.modelData.initial) ? String(appRow.modelData.initial) : ""
                                        renderType: Text.NativeRendering
                                        color: appRow.isSelected ? Theme.surfaceAccent : Theme.textSecondary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: Math.round(1 * Config.uiScale)

                                Text {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: (appRow.modelData && appRow.modelData.name) ? String(appRow.modelData.name) : ""
                                    renderType: Text.NativeRendering
                                    color: appRow.isSelected ? Theme.textPrimary : Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                    font.weight: appRow.isSelected ? Font.DemiBold : Font.Medium
                                    maximumLineCount: 1
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    visible: appRow.rowSubtitle.length > 0
                                    text: appRow.rowSubtitle
                                    renderType: Text.NativeRendering
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    maximumLineCount: 1
                                    elide: Text.ElideRight
                                }
                            }

                            LauncherGlyph {
                                visible: appRow.isPinned
                                Layout.fillWidth: false
                                Layout.fillHeight: false
                                name: "pin"
                                filled: true
                                size: Math.round(11 * Config.uiScale)
                                strokeColor: Theme.surfaceAccent
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: {
                                if (root.selectedIndex !== appRow.index)
                                    root.indexHovered(appRow.index);
                            }
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.RightButton) {
                                    const pt = rowMouse.mapToItem(root, mouse.x, mouse.y);
                                    root.contextMenuRequested(appRow.modelData, pt.x, pt.y);
                                    return;
                                }
                                root.itemActivated(appRow.modelData);
                            }
                        }
                    }
                }
            }

            // Estado vacío contextual dentro de la lista derecha
            Text {
                anchors.centerIn: parent
                visible: !root.model || root.model.length === 0
                horizontalAlignment: Text.AlignHCenter
                renderType: Text.NativeRendering
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                text: {
                    if (root.searchQuery.length > 0)
                        return "No se encontraron aplicaciones.";
                    if (root.kdeSection === "pinned")
                        return "No hay aplicaciones fijadas.";
                    if (root.kdeSection === "recent")
                        return "Todavía no hay aplicaciones recientes.";
                    return "No se encontraron aplicaciones.";
                }
            }
        }
    }
}
