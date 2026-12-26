import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../config"
import "../../theme"

Item {
    id: root

    property var model: []
    property int selectedIndex: 0
    property bool showHiddenApps: false

    signal indexHovered(int index)
    signal itemActivated(var item)
    signal pinToggled(string appId)
    signal hideToggled(string appId)
    signal contextMenuRequested(var item, real localX, real localY)
    signal toggleShowHiddenRequested()

    readonly property int hiddenCount: (Config.hiddenApps || []).length
    readonly property int detailPadding: Math.round(Theme.launcherDetailPadding * Config.uiScale)
    readonly property int detailButtonHeight: Math.round(Theme.launcherDetailButtonHeight * Config.uiScale)

    readonly property var currentApp: {
        if (!root.model || root.model.length === 0)
            return null;
        const idx = Math.max(0, Math.min(root.model.length - 1, root.selectedIndex));
        return root.model[idx];
    }

    readonly property bool currentIsPinned: Boolean(root.currentApp && root.currentApp.id && Config.isPinned(root.currentApp.id))
    readonly property bool currentIsHidden: Boolean(root.currentApp && root.currentApp.id && Config.isHiddenApp(root.currentApp.id))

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
        spacing: Math.round(Theme.spacingMd * Config.uiScale)

        // Panel izquierdo: Lista vertical escaneable con ancho flexible acotado
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            clip: true
            spacing: Math.round(Theme.spacingXs * Config.uiScale)

            RowLayout {
                visible: root.hiddenCount > 0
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
                    text: root.model.length === 1 ? "1 aplicación" : `${root.model.length} aplicaciones`
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    elide: Text.ElideRight
                }

                Rectangle {
                    readonly property int pillH: Math.round(20 * Config.uiScale)
                    Layout.fillWidth: false
                    Layout.fillHeight: false
                    Layout.preferredHeight: pillH
                    Layout.maximumHeight: pillH
                    Layout.preferredWidth: Math.round(listHiddenRow.implicitWidth + Math.round(12 * Config.uiScale))
                    implicitHeight: pillH
                    implicitWidth: Math.round(listHiddenRow.implicitWidth + Math.round(12 * Config.uiScale))
                    radius: Math.round(height / 2)
                    color: root.showHiddenApps
                        ? Theme.launcherTileSelectedBg
                        : (listHiddenMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent)
                    border.width: root.showHiddenApps ? Theme.borderWidth : 0
                    border.color: Theme.launcherTileSelectedBorder

                    RowLayout {
                        id: listHiddenRow
                        anchors.centerIn: parent
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        LauncherGlyph {
                            name: root.showHiddenApps ? "eye" : "eye_off"
                            size: Math.round(10 * Config.uiScale)
                            strokeColor: root.showHiddenApps ? Theme.surfaceAccent : Theme.textMuted
                        }

                        Text {
                            text: root.showHiddenApps ? "Ocultar ocultas" : `${root.hiddenCount} oculta${root.hiddenCount === 1 ? "" : "s"}`
                            renderType: Text.NativeRendering
                            color: root.showHiddenApps ? Theme.surfaceAccent : Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        }
                    }

                    MouseArea {
                        id: listHiddenMouse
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
                cacheBuffer: Math.round(Theme.launcherListRowHeight * Config.uiScale * 6)
                model: root.model

                delegate: Rectangle {
                    id: rowItem
                    required property var modelData
                    required property int index

                    readonly property bool isSelected: rowItem.index === root.selectedIndex
                    readonly property bool isPinned: Boolean(rowItem.modelData && rowItem.modelData.id && Config.isPinned(rowItem.modelData.id))
                    readonly property bool isHidden: Boolean(rowItem.modelData && rowItem.modelData.id && Config.isHiddenApp(rowItem.modelData.id))

                    width: listView.width
                    height: Math.round(Theme.launcherListRowHeight * Config.uiScale)
                    radius: Theme.radiusMd
                    clip: true
                    opacity: rowItem.isHidden ? Theme.mutedOpacity : 1.0
                    color: rowItem.isSelected
                        ? Theme.launcherTileSelectedBg
                        : (rowMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent)
                    border.width: Theme.borderWidth
                    border.color: rowItem.isSelected ? Theme.launcherTileSelectedBorder : Theme.transparent

                    Behavior on color {
                        ColorAnimation { duration: Theme.launcherTileAnimMs }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: Theme.launcherTileAnimMs }
                    }

                    // Indicador vertical de acento
                    Rectangle {
                        visible: rowItem.isSelected
                        anchors.left: parent.left
                        anchors.leftMargin: Math.round(4 * Config.uiScale)
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.round(Theme.launcherIndicatorWidth * Config.uiScale)
                        height: Math.round(Theme.launcherIndicatorHeight * Config.uiScale)
                        radius: Math.round(width / 2)
                        color: Theme.surfaceAccent
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        spacing: Math.round(Theme.spacingMd * Config.uiScale)

                        Item {
                            readonly property int iconBoxSize: Math.round(Theme.launcherListIconSize * Config.uiScale)
                            Layout.fillWidth: false
                            Layout.fillHeight: false
                            Layout.preferredWidth: iconBoxSize
                            Layout.preferredHeight: iconBoxSize
                            implicitWidth: iconBoxSize
                            implicitHeight: iconBoxSize

                            IconImage {
                                anchors.fill: parent
                                visible: Boolean(rowItem.modelData && rowItem.modelData.iconSource && rowItem.modelData.iconSource.length > 0)
                                source: (rowItem.modelData && rowItem.modelData.iconSource) ? String(rowItem.modelData.iconSource) : ""
                                asynchronous: true
                                mipmap: true
                                backer.cache: true
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusSm
                                visible: !rowItem.modelData || !rowItem.modelData.iconSource || rowItem.modelData.iconSource.length === 0
                                color: Theme.launcherIconPlateBg
                                border.width: Theme.borderWidth
                                border.color: Theme.launcherIconPlateBorder

                                Text {
                                    anchors.centerIn: parent
                                    text: (rowItem.modelData && rowItem.modelData.initial) ? String(rowItem.modelData.initial) : ""
                                    renderType: Text.NativeRendering
                                    color: rowItem.isSelected ? Theme.surfaceAccent : Theme.textSecondary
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
                                text: (rowItem.modelData && rowItem.modelData.name) ? String(rowItem.modelData.name) : ""
                                renderType: Text.NativeRendering
                                color: rowItem.isSelected ? Theme.textPrimary : Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                font.weight: rowItem.isSelected ? Font.DemiBold : Font.Medium
                                maximumLineCount: 1
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                visible: text.length > 0
                                text: (rowItem.modelData && rowItem.modelData.primaryCategory) ? String(rowItem.modelData.primaryCategory) : ""
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                maximumLineCount: 1
                                elide: Text.ElideRight
                            }
                        }

                        LauncherGlyph {
                            visible: rowItem.isPinned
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
                            if (root.selectedIndex !== rowItem.index)
                                root.indexHovered(rowItem.index);
                        }
                        onClicked: function(mouse) {
                            if (mouse.button === Qt.RightButton) {
                                const pt = rowMouse.mapToItem(root, mouse.x, mouse.y);
                                root.contextMenuRequested(rowItem.modelData, pt.x, pt.y);
                                return;
                            }
                            root.itemActivated(rowItem.modelData);
                        }
                    }
                }
            }
        }

        // Divisor vertical fino
        Rectangle {
            Layout.fillWidth: false
            Layout.fillHeight: true
            Layout.preferredWidth: Theme.borderWidth
            Layout.minimumWidth: Theme.borderWidth
            Layout.maximumWidth: Theme.borderWidth
            Layout.topMargin: Math.round(Theme.spacingSm * Config.uiScale)
            Layout.bottomMargin: Math.round(Theme.spacingSm * Config.uiScale)
            implicitWidth: Theme.borderWidth
            color: Theme.launcherDivider
        }

        // Panel derecho: Ancho fijo protegido para detalle y acciones
        Rectangle {
            id: detailPanel
            visible: root.currentApp !== null
            Layout.preferredWidth: Math.round(Theme.launcherDetailPanelWidth * Config.uiScale)
            Layout.minimumWidth: Math.round(Theme.launcherDetailPanelMinWidth * Config.uiScale)
            Layout.maximumWidth: Math.round(Theme.launcherDetailPanelMaxWidth * Config.uiScale)
            Layout.fillWidth: false
            Layout.fillHeight: true
            clip: true
            radius: Theme.radiusLg
            color: Theme.launcherDetailBg
            border.width: Theme.borderWidth
            border.color: Theme.launcherDivider

            Item {
                anchors.fill: parent
                anchors.margins: root.detailPadding
                clip: true

                ColumnLayout {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    spacing: Math.round(Theme.spacingMd * Config.uiScale)

                    // Placa suave con ícono grande
                    Rectangle {
                        readonly property int plateSize: Math.round(Theme.launcherDetailPlateSize * Config.uiScale)
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillWidth: false
                        Layout.fillHeight: false
                        Layout.preferredWidth: plateSize
                        Layout.preferredHeight: plateSize
                        implicitWidth: plateSize
                        implicitHeight: plateSize
                        radius: Theme.launcherDetailPlateRadius
                        color: Theme.launcherIconPlateBg
                        border.width: Theme.borderWidth
                        border.color: Theme.launcherIconPlateBorder

                        IconImage {
                            anchors.centerIn: parent
                            width: Math.round(Theme.launcherDetailIconSize * Config.uiScale)
                            height: Math.round(Theme.launcherDetailIconSize * Config.uiScale)
                            visible: Boolean(root.currentApp && root.currentApp.iconSource && root.currentApp.iconSource.length > 0)
                            source: (root.currentApp && root.currentApp.iconSource) ? String(root.currentApp.iconSource) : ""
                            asynchronous: true
                            mipmap: true
                            backer.cache: true
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !root.currentApp || !root.currentApp.iconSource || root.currentApp.iconSource.length === 0
                            text: (root.currentApp && root.currentApp.initial) ? String(root.currentApp.initial) : ""
                            renderType: Text.NativeRendering
                            color: Theme.surfaceAccent
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round((Theme.fontSizeTitle + 16) * Config.uiScale)
                            font.weight: Font.DemiBold
                        }
                    }

                    // Nombre de la aplicación
                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        horizontalAlignment: Text.AlignHCenter
                        text: (root.currentApp && root.currentApp.name) ? String(root.currentApp.name) : ""
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round((Theme.fontSizeTitle + 3) * Config.uiScale)
                        font.weight: Font.DemiBold
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    // Badges de categoría y formato (auto-wrap si hay varios)
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        implicitHeight: badgesFlow.implicitHeight
                        Layout.preferredHeight: badgesFlow.implicitHeight

                        Flow {
                            id: badgesFlow
                            width: parent.width
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)
                            layoutDirection: Qt.LeftToRight

                            Rectangle {
                                readonly property int badgeH: Math.round(22 * Config.uiScale)
                                visible: Boolean(root.currentApp && root.currentApp.primaryCategory && root.currentApp.primaryCategory.length > 0)
                                height: badgeH
                                width: Math.min(parent.parent.width, Math.round(detCatText.implicitWidth + Math.round(14 * Config.uiScale)))
                                radius: Math.round(height / 2)
                                color: Theme.launcherChipBg
                                border.width: Theme.borderWidth
                                border.color: Theme.launcherChipBorder

                                Text {
                                    id: detCatText
                                    anchors.centerIn: parent
                                    width: Math.min(parent.width - Math.round(10 * Config.uiScale), implicitWidth)
                                    horizontalAlignment: Text.AlignHCenter
                                    text: (root.currentApp && root.currentApp.primaryCategory) ? String(root.currentApp.primaryCategory) : ""
                                    renderType: Text.NativeRendering
                                    color: Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                readonly property int badgeH: Math.round(22 * Config.uiScale)
                                visible: Boolean(root.currentApp && root.currentApp.isFlatpak)
                                height: badgeH
                                width: Math.round(detFlatpakText.implicitWidth + Math.round(14 * Config.uiScale))
                                radius: Math.round(height / 2)
                                color: Theme.accentSubtle
                                border.width: Theme.borderWidth
                                border.color: Theme.accentBorder

                                Text {
                                    id: detFlatpakText
                                    anchors.centerIn: parent
                                    text: "Flatpak"
                                    renderType: Text.NativeRendering
                                    color: Theme.surfaceAccent
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }
                            }

                            Rectangle {
                                readonly property int badgeH: Math.round(22 * Config.uiScale)
                                visible: Boolean(root.currentApp && root.currentApp.isAppImage)
                                height: badgeH
                                width: Math.round(detAiText.implicitWidth + Math.round(14 * Config.uiScale))
                                radius: Math.round(height / 2)
                                color: Theme.launcherChipBg
                                border.width: Theme.borderWidth
                                border.color: Theme.launcherChipBorder

                                Text {
                                    id: detAiText
                                    anchors.centerIn: parent
                                    text: "AppImage"
                                    renderType: Text.NativeRendering
                                    color: Theme.textSecondary
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                }
                            }

                            Rectangle {
                                readonly property int badgeH: Math.round(22 * Config.uiScale)
                                visible: root.currentIsHidden
                                height: badgeH
                                width: Math.round(detHiddenText.implicitWidth + Math.round(14 * Config.uiScale))
                                radius: Math.round(height / 2)
                                color: Theme.dangerSurface
                                border.width: Theme.borderWidth
                                border.color: Theme.dangerBorder

                                Text {
                                    id: detHiddenText
                                    anchors.centerIn: parent
                                    text: "Oculta"
                                    renderType: Text.NativeRendering
                                    color: Theme.danger
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }
                            }
                        }
                    }

                    // Descripción completa
                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        horizontalAlignment: Text.AlignHCenter
                        text: (root.currentApp && root.currentApp.subtitle && root.currentApp.subtitle.length > 0)
                            ? String(root.currentApp.subtitle)
                            : "Aplicación del sistema"
                        renderType: Text.NativeRendering
                        color: Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        wrapMode: Text.WordWrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                    }

                    // Botones de acción principales (Abrir + Fijar/Desfijar)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: root.detailButtonHeight
                        Layout.maximumHeight: root.detailButtonHeight
                        Layout.topMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        // Abrir (color acento)
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.minimumWidth: 0
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: root.detailButtonHeight
                            Layout.maximumHeight: root.detailButtonHeight
                            implicitHeight: root.detailButtonHeight
                            radius: Math.round(height / 2)
                            color: openBtnMouse.containsMouse
                                ? Theme.accentSoft
                                : Theme.surfaceAccent

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                LauncherGlyph {
                                    name: "launch"
                                    filled: true
                                    size: Math.round(11 * Config.uiScale)
                                    strokeColor: Theme.textInverse
                                }

                                Text {
                                    text: "Abrir"
                                    renderType: Text.NativeRendering
                                    color: Theme.textInverse
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: openBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.itemActivated(root.currentApp)
                            }
                        }

                        // Fijar / Desfijar
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.minimumWidth: 0
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: root.detailButtonHeight
                            Layout.maximumHeight: root.detailButtonHeight
                            implicitHeight: root.detailButtonHeight
                            radius: Math.round(height / 2)
                            color: pinBtnMouse.containsMouse
                                ? Theme.launcherTileHoverBg
                                : (root.currentIsPinned ? Theme.launcherTileSelectedBg : Theme.launcherChipBg)
                            border.width: Theme.borderWidth
                            border.color: root.currentIsPinned
                                ? Theme.launcherTileSelectedBorder
                                : Theme.launcherChipBorder

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                LauncherGlyph {
                                    name: "pin"
                                    filled: root.currentIsPinned
                                    size: Math.round(12 * Config.uiScale)
                                    strokeColor: root.currentIsPinned ? Theme.surfaceAccent : Theme.textSecondary
                                }

                                Text {
                                    text: root.currentIsPinned ? "Desfijar" : "Fijar"
                                    renderType: Text.NativeRendering
                                    color: root.currentIsPinned ? Theme.surfaceAccent : Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: pinBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.currentApp)
                                        root.pinToggled(root.currentApp.id);
                                }
                            }
                        }
                    }

                    // Acción secundaria: Ocultar / Mostrar
                    Rectangle {
                        readonly property int hideBtnH: Math.round(28 * Config.uiScale)
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: hideBtnH
                        Layout.maximumHeight: hideBtnH
                        implicitHeight: hideBtnH
                        radius: Math.round(height / 2)
                        color: hideBtnMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                            LauncherGlyph {
                                name: root.currentIsHidden ? "eye" : "eye_off"
                                size: Math.round(11 * Config.uiScale)
                                strokeColor: hideBtnMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                            }

                            Text {
                                text: root.currentIsHidden ? "Mostrar" : "Ocultar"
                                renderType: Text.NativeRendering
                                color: hideBtnMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: hideBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.currentApp)
                                    root.hideToggled(root.currentApp.id);
                            }
                        }
                    }
                }
            }
        }
    }
}
