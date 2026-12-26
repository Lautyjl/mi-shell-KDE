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

        // Panel izquierdo: Lista vertical escaneable
        ColumnLayout {
            Layout.preferredWidth: Math.round(root.width * Theme.launcherListWidthRatio)
            Layout.fillHeight: true
            spacing: Math.round(Theme.spacingXs * Config.uiScale)

            RowLayout {
                visible: root.hiddenCount > 0
                Layout.fillWidth: true
                Layout.leftMargin: Math.round(Theme.spacingXs * Config.uiScale)
                Layout.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                Text {
                    Layout.fillWidth: true
                    text: root.model.length === 1 ? "1 aplicación" : `${root.model.length} aplicaciones`
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Rectangle {
                    implicitHeight: Math.round(20 * Config.uiScale)
                    implicitWidth: Math.round(listHiddenRow.implicitWidth + Math.round(12 * Config.uiScale))
                    radius: Theme.radiusPill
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
                        radius: Theme.radiusPill
                        color: Theme.surfaceAccent
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        spacing: Math.round(Theme.spacingMd * Config.uiScale)

                        Item {
                            implicitWidth: Math.round(Theme.launcherListIconSize * Config.uiScale)
                            implicitHeight: Math.round(Theme.launcherListIconSize * Config.uiScale)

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
                            spacing: Math.round(1 * Config.uiScale)

                            Text {
                                Layout.fillWidth: true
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
            Layout.fillHeight: true
            Layout.topMargin: Math.round(Theme.spacingSm * Config.uiScale)
            Layout.bottomMargin: Math.round(Theme.spacingSm * Config.uiScale)
            implicitWidth: Theme.borderWidth
            color: Theme.launcherDivider
        }

        // Panel derecho: Detalle de la app seleccionada + acciones directas
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.currentApp !== null
            radius: Theme.radiusLg
            color: Theme.launcherDetailBg
            border.width: Theme.borderWidth
            border.color: Theme.launcherDivider

            ColumnLayout {
                anchors.centerIn: parent
                width: Math.max(Math.round(180 * Config.uiScale), parent.width - Math.round(Theme.spacingLg * 3 * Config.uiScale))
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                // Placa suave con ícono grande
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: Math.round(Theme.launcherDetailPlateSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.launcherDetailPlateSize * Config.uiScale)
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
                    horizontalAlignment: Text.AlignHCenter
                    text: (root.currentApp && root.currentApp.name) ? String(root.currentApp.name) : ""
                    renderType: Text.NativeRendering
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round((Theme.fontSizeTitle + 4) * Config.uiScale)
                    font.weight: Font.DemiBold
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                // Badges de categoría y formato
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Rectangle {
                        visible: Boolean(root.currentApp && root.currentApp.primaryCategory && root.currentApp.primaryCategory.length > 0)
                        implicitHeight: Math.round(22 * Config.uiScale)
                        implicitWidth: Math.round(detCatText.implicitWidth + Math.round(14 * Config.uiScale))
                        radius: Theme.radiusPill
                        color: Theme.launcherChipBg
                        border.width: Theme.borderWidth
                        border.color: Theme.launcherChipBorder

                        Text {
                            id: detCatText
                            anchors.centerIn: parent
                            text: (root.currentApp && root.currentApp.primaryCategory) ? String(root.currentApp.primaryCategory) : ""
                            renderType: Text.NativeRendering
                            color: Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        }
                    }

                    Rectangle {
                        visible: Boolean(root.currentApp && root.currentApp.isFlatpak)
                        implicitHeight: Math.round(22 * Config.uiScale)
                        implicitWidth: Math.round(detFlatpakText.implicitWidth + Math.round(14 * Config.uiScale))
                        radius: Theme.radiusPill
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
                        visible: Boolean(root.currentApp && root.currentApp.isAppImage)
                        implicitHeight: Math.round(22 * Config.uiScale)
                        implicitWidth: Math.round(detAiText.implicitWidth + Math.round(14 * Config.uiScale))
                        radius: Theme.radiusPill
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
                        visible: root.currentIsHidden
                        implicitHeight: Math.round(22 * Config.uiScale)
                        implicitWidth: Math.round(detHiddenText.implicitWidth + Math.round(14 * Config.uiScale))
                        radius: Theme.radiusPill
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

                // Descripción completa
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: (root.currentApp && root.currentApp.subtitle && root.currentApp.subtitle.length > 0)
                        ? String(root.currentApp.subtitle)
                        : "Aplicación del sistema"
                    renderType: Text.NativeRendering
                    color: Theme.textSecondary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }

                // Botones de acción directos: Abrir + Fijar/Desfijar
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    // Abrir (color acento)
                    Rectangle {
                        implicitHeight: Math.round(Theme.launcherDetailButtonHeight * Config.uiScale)
                        implicitWidth: Math.round(openBtnRow.implicitWidth + Math.round(28 * Config.uiScale))
                        radius: Theme.radiusPill
                        color: openBtnMouse.containsMouse
                            ? Theme.accentSoft
                            : Theme.surfaceAccent

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            id: openBtnRow
                            anchors.centerIn: parent
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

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
                        implicitHeight: Math.round(Theme.launcherDetailButtonHeight * Config.uiScale)
                        implicitWidth: Math.round(pinBtnRow.implicitWidth + Math.round(22 * Config.uiScale))
                        radius: Theme.radiusPill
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
                            id: pinBtnRow
                            anchors.centerIn: parent
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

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

                // Acción secundaria discreta: Ocultar / Mostrar
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitHeight: Math.round(26 * Config.uiScale)
                    implicitWidth: Math.round(hideBtnRow.implicitWidth + Math.round(16 * Config.uiScale))
                    radius: Theme.radiusPill
                    color: hideBtnMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent

                    RowLayout {
                        id: hideBtnRow
                        anchors.centerIn: parent
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        LauncherGlyph {
                            name: root.currentIsHidden ? "eye" : "eye_off"
                            size: Math.round(11 * Config.uiScale)
                            strokeColor: hideBtnMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                        }

                        Text {
                            text: root.currentIsHidden ? "Mostrar en la lista" : "Ocultar aplicación"
                            renderType: Text.NativeRendering
                            color: hideBtnMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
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
