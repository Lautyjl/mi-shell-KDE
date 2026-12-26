import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"
import "../controlcenter"

PanelWindow {
    id: root

    property var targetScreen: null
    property bool open: false
    property real openProgress: root.open ? 1.0 : 0.0
    // "all" | "video" | "image"
    property string activeFilter: "all"
    property int selectedIndex: 0

    signal closeRequested()

    Behavior on openProgress {
        NumberAnimation {
            duration: root.open ? Theme.animNormal : Theme.animFast
            easing.type: Easing.OutCubic
        }
    }

    readonly property var _filterOrder: ["all", "video", "image"]
    readonly property var filteredItems: WallpaperPickerService.filter(root.activeFilter)
    readonly property int cardWidth: Math.min(
        Math.round(Theme.wallpaperPickerWidth * Config.uiScale),
        Math.max(Math.round(420 * Config.uiScale), root.width - Math.round(Theme.barMarginHorizontal * 4 * Config.uiScale))
    )
    readonly property int cardHeight: Math.min(
        Math.round(Theme.wallpaperPickerHeight * Config.uiScale),
        Math.max(Math.round(320 * Config.uiScale), root.height - Math.round(Theme.barMarginVertical * 8 * Config.uiScale))
    )
    readonly property int gridColumns: Math.max(2, Theme.wallpaperGridColumns)

    Timer {
        id: deferredScanTimer
        interval: 100
        repeat: false
        onTriggered: {
            if (root.open)
                WallpaperPickerService.refresh();
        }
    }

    function openPicker() {
        root.open = true;
    }

    function close() {
        root.closeRequested();
    }

    function cycleFilter(step) {
        const order = root._filterOrder;
        const cur = order.indexOf(root.activeFilter);
        const idx = cur >= 0 ? cur : 0;
        root.activeFilter = order[(idx + step + order.length) % order.length];
        root.selectedIndex = 0;
        wallGrid.positionViewAtBeginning();
    }

    function moveSelection(delta) {
        const len = root.filteredItems.length;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + delta));
        root.selectedIndex = next;
        wallGrid.positionViewAtIndex(next, GridView.Contain);
    }

    function applySelected() {
        const list = root.filteredItems;
        if (!list || list.length === 0)
            return;
        const idx = Math.max(0, Math.min(list.length - 1, root.selectedIndex));
        WallpaperPickerService.applyWallpaper(list[idx]);
    }

    onOpenChanged: {
        if (root.open) {
            root.selectedIndex = 0;
            // Difiriendo el escaneo mantenemos apertura instantánea sin trabar el primer frame
            deferredScanTimer.restart();
            Qt.callLater(function() {
                wallGrid.positionViewAtBeginning();
                card.forceActiveFocus();
            });
        } else {
            deferredScanTimer.stop();
        }
    }

    onFilteredItemsChanged: {
        if (root.filteredItems.length === 0)
            root.selectedIndex = 0;
        else if (root.selectedIndex >= root.filteredItems.length)
            root.selectedIndex = root.filteredItems.length - 1;
    }

    onTargetScreenChanged: {
        if (!root.targetScreen && root.open)
            root.closeRequested();
    }

    screen: root.targetScreen
    visible: root.targetScreen !== null && (root.open || root.openProgress > 0.001)
    color: Theme.transparent
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mi-shell-wallpaper-picker"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Fondo semitransparente para cerrar al hacer clic afuera
    Rectangle {
        anchors.fill: parent
        color: Theme.scrimBackground
        opacity: root.openProgress

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: root.closeRequested()
        }
    }

    Rectangle {
        id: card
        width: root.cardWidth
        height: root.cardHeight
        anchors.centerIn: parent
        radius: Theme.radiusLg
        color: Theme.glassSurface
        border.width: Theme.borderWidth
        border.color: Theme.glassBorderStrong
        focus: true
        clip: true
        opacity: root.openProgress
        scale: Theme.animationsEnabled ? (0.97 + 0.03 * root.openProgress) : 1.0
        transform: Translate {
            y: Theme.animationsEnabled
                ? Math.round((1.0 - root.openProgress) * Theme.animSlideOffset * Config.uiScale)
                : 0
        }

        Keys.onEscapePressed: function(event) {
            root.closeRequested();
            event.accepted = true;
        }
        Keys.onTabPressed: function(event) {
            root.cycleFilter(1);
            event.accepted = true;
        }
        Keys.onBacktabPressed: function(event) {
            root.cycleFilter(-1);
            event.accepted = true;
        }
        Keys.onLeftPressed: function(event) {
            root.moveSelection(-1);
            event.accepted = true;
        }
        Keys.onRightPressed: function(event) {
            root.moveSelection(1);
            event.accepted = true;
        }
        Keys.onUpPressed: function(event) {
            root.moveSelection(-root.gridColumns);
            event.accepted = true;
        }
        Keys.onDownPressed: function(event) {
            root.moveSelection(root.gridColumns);
            event.accepted = true;
        }
        Keys.onReturnPressed: function(event) {
            root.applySelected();
            event.accepted = true;
        }
        Keys.onEnterPressed: function(event) {
            root.applySelected();
            event.accepted = true;
        }

        // Evita que clics internos disparen click-away
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        // Brillo interior superior sutil
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: Theme.borderWidth
            anchors.left: parent.left
            anchors.leftMargin: parent.radius
            anchors.right: parent.right
            anchors.rightMargin: parent.radius
            height: Theme.borderWidth
            color: Theme.glassInnerHighlight
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.round(Theme.popupPadding * Config.uiScale)
            spacing: Math.round(Theme.spacingMd * Config.uiScale)

            // Cabecera: título + filtros + refrescar + cerrar
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                ControlGlyph {
                    name: "wallpaper"
                    size: Math.round((Theme.iconSize + 2) * Config.uiScale)
                    strokeColor: Theme.textPrimary
                }

                Text {
                    text: "Fondos"
                    renderType: Text.NativeRendering
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeTitle * Config.uiScale)
                    font.weight: Font.DemiBold
                }

                Item { Layout.preferredWidth: Math.round(Theme.spacingSm * Config.uiScale) }

                // Filtros rápidos: Todos / Videos / Imágenes
                Rectangle {
                    implicitHeight: Math.round(Theme.pillHeight * Config.uiScale)
                    implicitWidth: Math.round(filterRow.implicitWidth + Math.round(Theme.spacingXs * 2 * Config.uiScale))
                    radius: Theme.radiusPill
                    color: Theme.glassOverlayBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.glassBorderSubtle

                    RowLayout {
                        id: filterRow
                        anchors.centerIn: parent
                        spacing: Math.round(2 * Config.uiScale)

                        Repeater {
                            model: [
                                { id: "all", label: "Todos" },
                                { id: "video", label: "Videos" },
                                { id: "image", label: "Imágenes" }
                            ]

                            Rectangle {
                                id: filterBtn
                                required property var modelData
                                readonly property bool isActive: root.activeFilter === modelData.id
                                implicitHeight: Math.round((Theme.pillHeight - 6) * Config.uiScale)
                                implicitWidth: Math.round(filterText.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                                radius: Theme.radiusPill
                                color: filterBtn.isActive
                                    ? Theme.pillActiveBackground
                                    : (filterMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)

                                Text {
                                    id: filterText
                                    anchors.centerIn: parent
                                    text: filterBtn.modelData.label
                                    renderType: Text.NativeRendering
                                    color: filterBtn.isActive ? Theme.textPrimary : Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: filterBtn.isActive ? Font.DemiBold : Font.Normal
                                }

                                MouseArea {
                                    id: filterMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.activeFilter = filterBtn.modelData.id;
                                        root.selectedIndex = 0;
                                        wallGrid.positionViewAtBeginning();
                                        card.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: WallpaperPickerService.scanning
                        ? "Escaneando..."
                        : String(root.filteredItems.length)
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Rectangle {
                    implicitWidth: Math.round(26 * Config.uiScale)
                    implicitHeight: Math.round(26 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: refreshMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent
                    opacity: WallpaperPickerService.scanning ? Theme.mutedOpacity : 1.0

                    ControlGlyph {
                        anchors.centerIn: parent
                        name: "refresh"
                        size: Math.round(12 * Config.uiScale)
                        strokeColor: refreshMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                    }

                    MouseArea {
                        id: refreshMouse
                        anchors.fill: parent
                        enabled: !WallpaperPickerService.scanning
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: WallpaperPickerService.refresh()
                    }
                }

                Rectangle {
                    implicitWidth: Math.round(26 * Config.uiScale)
                    implicitHeight: Math.round(26 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: closeMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                    ControlGlyph {
                        anchors.centerIn: parent
                        name: "close"
                        size: Math.round(12 * Config.uiScale)
                        strokeColor: closeMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.closeRequested()
                    }
                }
            }

            // Aviso de error discreto si falla qdbus-qt6 o el escaneo
            Rectangle {
                visible: WallpaperPickerService.errorMessage.length > 0
                Layout.fillWidth: true
                implicitHeight: Math.round(errLabel.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                radius: Theme.radiusSm
                color: Theme.dangerSurface
                border.width: Theme.borderWidth
                border.color: Theme.dangerBorder

                Text {
                    id: errLabel
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                    text: WallpaperPickerService.errorMessage
                    renderType: Text.NativeRendering
                    color: Theme.danger
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }

            // Grilla de miniaturas 16:9
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                GridView {
                    id: wallGrid
                    anchors.fill: parent
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    cellWidth: Math.floor(Math.max(1, width) / root.gridColumns)
                    cellHeight: {
                        const gap = Math.round(Theme.wallpaperCardSpacing * Config.uiScale);
                        const cardW = Math.max(100, cellWidth - gap);
                        const thumbH = Math.round(cardW * 9 / 16);
                        const footerH = Math.round(Theme.wallpaperCardFooterHeight * Config.uiScale);
                        return thumbH + footerH + gap;
                    }
                    cacheBuffer: cellHeight * 2
                    model: root.filteredItems

                    delegate: Item {
                        id: wallSlot
                        required property var modelData
                        required property int index
                        readonly property bool isSelected: index === root.selectedIndex
                        readonly property bool isActive: Boolean(modelData.isActive)
                        readonly property bool isApplying: WallpaperPickerService.applying && WallpaperPickerService.applyingPath === modelData.path
                        readonly property int gap: Math.round(Theme.wallpaperCardSpacing * Config.uiScale)

                        width: wallGrid.cellWidth
                        height: wallGrid.cellHeight

                        Rectangle {
                            id: wallCard
                            anchors.fill: parent
                            anchors.margins: Math.round(wallSlot.gap / 2)
                            radius: Theme.radiusMd
                            clip: true
                            color: Theme.glassCardBackground
                            border.width: wallSlot.isActive || wallSlot.isSelected ? Math.round(2 * Config.uiScale) : Theme.borderWidth
                            border.color: {
                                if (wallSlot.isActive)
                                    return Theme.surfaceAccent;
                                if (wallSlot.isSelected || wallMouse.containsMouse)
                                    return Theme.glassBorderStrong;
                                return Theme.glassBorderSubtle;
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
                                        visible: wallSlot.modelData.thumbUrl.length > 0
                                        source: wallSlot.modelData.thumbUrl
                                        asynchronous: true
                                        cache: true
                                        fillMode: Image.PreserveAspectCrop
                                        sourceSize.width: Math.round(Theme.wallpaperThumbWidth * Config.uiScale)
                                        sourceSize.height: Math.round(Theme.wallpaperThumbHeight * Config.uiScale)
                                    }

                                    // Respaldo minimalista si ffmpeg/PIL no generó miniatura
                                    ControlGlyph {
                                        anchors.centerIn: parent
                                        visible: wallSlot.modelData.thumbUrl.length === 0 || thumbImg.status === Image.Error
                                        name: "wallpaper"
                                        size: Math.round(24 * Config.uiScale)
                                        strokeColor: Theme.textMuted
                                    }

                                    // Etiqueta tipo (VIDEO / IMG)
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.margins: Math.round(Theme.spacingXs * Config.uiScale)
                                        implicitHeight: Math.round(18 * Config.uiScale)
                                        implicitWidth: Math.round(typeLabel.implicitWidth + Math.round(10 * Config.uiScale))
                                        radius: Theme.radiusSm
                                        color: Theme.wallpaperBadgeBg
                                        border.width: Theme.borderWidth
                                        border.color: Theme.glassBorderSubtle

                                        Text {
                                            id: typeLabel
                                            anchors.centerIn: parent
                                            text: wallSlot.modelData.type === "video" ? "VIDEO" : "IMG"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.monoFamily
                                            font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                            font.weight: Font.DemiBold
                                        }
                                    }

                                    // Etiqueta Activo / Aplicando
                                    Rectangle {
                                        visible: wallSlot.isActive || wallSlot.isApplying
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: Math.round(Theme.spacingXs * Config.uiScale)
                                        implicitHeight: Math.round(18 * Config.uiScale)
                                        implicitWidth: Math.round(activeLabel.implicitWidth + Math.round(10 * Config.uiScale))
                                        radius: Theme.radiusSm
                                        color: wallSlot.isApplying ? Theme.wallpaperBadgeBg : Theme.surfaceAccent
                                        border.width: wallSlot.isApplying ? Theme.borderWidth : 0
                                        border.color: Theme.accentBorder

                                        Text {
                                            id: activeLabel
                                            anchors.centerIn: parent
                                            text: wallSlot.isApplying ? "Aplicando..." : "Activo"
                                            renderType: Text.NativeRendering
                                            color: wallSlot.isApplying ? Theme.textPrimary : Theme.textInverse
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                }

                                // Pie con nombre de archivo
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Math.round(Theme.wallpaperCardFooterHeight * Config.uiScale)
                                    color: wallSlot.isSelected || wallMouse.containsMouse
                                        ? Theme.glassCardHoverBackground
                                        : Theme.glassCardBackground

                                    Text {
                                        anchors.fill: parent
                                        anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                        anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                        verticalAlignment: Text.AlignVCenter
                                        text: wallSlot.modelData.name
                                        renderType: Text.NativeRendering
                                        color: wallSlot.isActive ? Theme.textPrimary : Theme.textSecondary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                        font.weight: wallSlot.isActive ? Font.DemiBold : Font.Normal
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
                                        root.selectedIndex = wallSlot.index;
                                }
                                onClicked: {
                                    WallpaperPickerService.applyWallpaper(wallSlot.modelData);
                                    card.forceActiveFocus();
                                }
                            }
                        }
                    }
                }

                // Estado vacío
                Text {
                    anchors.centerIn: parent
                    visible: !WallpaperPickerService.scanning && root.filteredItems.length === 0
                    horizontalAlignment: Text.AlignHCenter
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                    text: root.activeFilter === "video"
                        ? "No se encontraron videos en las carpetas de fondos."
                        : (root.activeFilter === "image"
                            ? "No se encontraron imágenes en las carpetas de fondos."
                            : "No se encontraron fondos.")
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.divider
            }

            // Pie con info de carpetas y atajos
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingLg * Config.uiScale)

                Text {
                    Layout.fillWidth: true
                    text: WallpaperPickerService.scannedDirs.length > 0
                        ? WallpaperPickerService.scannedDirs.join(" · ")
                        : "Sin carpetas configuradas"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    elide: Text.ElideMiddle
                }

                Text {
                    text: "↑↓←→ Navegar"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Text {
                    text: "Enter Aplicar"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Text {
                    text: "Esc Cerrar"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }
            }
        }
    }
}
