import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../../config"
import "../../theme"

PanelWindow {
    id: root

    property var barWindow: null
    property Item anchorItem: null
    property var trayItem: null
    property bool open: false

    property real cardX: 0
    property var menuStack: []

    readonly property bool isBottom: Config.barPosition === "bottom"
    readonly property int cardWidth: Math.round(Theme.trayMenuWidth * Config.uiScale)
    readonly property int edgePad: Math.round(Theme.barMarginHorizontal * Config.uiScale)
    readonly property int cardGap: Math.round(Theme.popupGap * Config.uiScale)
    readonly property int maxCardHeight: Math.min(
        Math.round(Theme.trayMenuMaxHeight * Config.uiScale),
        Math.max(Math.round(120 * Config.uiScale), root.height - root.cardGap - root.edgePad)
    )
    readonly property var currentStackEntry: root.menuStack.length > 0
        ? root.menuStack[root.menuStack.length - 1]
        : null
    readonly property var activeMenuHandle: {
        if (!root.open || !root.trayItem)
            return null;
        if (root.currentStackEntry && root.currentStackEntry.handle)
            return root.currentStackEntry.handle;
        return root.trayItem.menu || null;
    }
    readonly property string headerTitle: {
        if (root.currentStackEntry && root.currentStackEntry.title)
            return root.currentStackEntry.title;
        if (!root.trayItem)
            return "";
        const t = String(root.trayItem.tooltipTitle || root.trayItem.title || root.trayItem.id || "").trim();
        return t;
    }
    readonly property var menuEntries: (menuOpener.children && menuOpener.children.values)
        ? menuOpener.children.values
        : []

    signal closeRequested()

    function cleanLabel(rawText) {
        return String(rawText || "")
            .replace(/&&/g, "\u0000")
            .replace(/&/g, "")
            .replace(/\u0000/g, "&")
            .trim();
    }

    function pushSubmenu(entry) {
        if (!entry || !entry.hasChildren)
            return;
        const next = root.menuStack.slice();
        next.push({
            handle: entry,
            title: root.cleanLabel(entry.text)
        });
        root.menuStack = next;
        menuFlick.contentY = 0;
    }

    function popSubmenu() {
        if (root.menuStack.length === 0)
            return;
        const next = root.menuStack.slice(0, -1);
        root.menuStack = next;
        menuFlick.contentY = 0;
    }

    function updateCardPosition() {
        if (!root.barWindow || !root.barWindow.contentItem || !root.anchorItem || root.width <= 0)
            return;
        const pos = root.anchorItem.mapToItem(root.barWindow.contentItem, 0, 0);
        const rawX = pos.x + Math.round((root.anchorItem.width - root.cardWidth) / 2);
        const maxX = Math.max(root.edgePad, root.width - root.cardWidth - root.edgePad);
        root.cardX = Math.max(root.edgePad, Math.min(maxX, Math.round(rawX)));
    }

    QsMenuOpener {
        id: menuOpener
        menu: root.activeMenuHandle
    }

    readonly property var effectiveScreen: root.barWindow ? root.barWindow.screen : null

    screen: root.effectiveScreen
    visible: root.effectiveScreen !== null && root.open && root.trayItem !== null
    color: Theme.transparent
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    margins {
        top: root.isBottom ? 0 : (root.barWindow ? root.barWindow.popupEdgeOffset : 0)
        bottom: root.isBottom ? (root.barWindow ? root.barWindow.popupEdgeOffset : 0) : 0
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mi-shell-tray-menu"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onEffectiveScreenChanged: {
        if (!root.effectiveScreen && root.open)
            root.closeRequested();
    }

    onOpenChanged: {
        if (root.open) {
            root.menuStack = [];
            menuFlick.contentY = 0;
            Qt.callLater(function() {
                root.updateCardPosition();
                card.forceActiveFocus();
            });
        } else {
            root.menuStack = [];
        }
    }

    onTrayItemChanged: {
        root.menuStack = [];
        if (root.open)
            Qt.callLater(root.updateCardPosition);
    }

    onAnchorItemChanged: {
        if (root.open)
            Qt.callLater(root.updateCardPosition);
    }

    onWidthChanged: {
        if (root.open)
            root.updateCardPosition();
    }

    // Cierre al hacer clic afuera
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.closeRequested()
    }

    Rectangle {
        id: card
        readonly property int pad: Math.round(Theme.spacingSm * Config.uiScale)
        readonly property int headerH: Math.round(headerRow.implicitHeight + Math.round(Theme.spacingXs * Config.uiScale) + Theme.borderWidth)

        x: Math.round(root.cardX)
        y: Math.round(root.isBottom
            ? Math.max(root.edgePad, root.height - height - root.cardGap)
            : root.cardGap)
        width: root.cardWidth
        height: Math.round(Math.min(
            pad * 2 + headerH + Math.round(Theme.spacingXs * Config.uiScale) + entriesCol.implicitHeight,
            root.maxCardHeight
        ))
        radius: Theme.radiusMd
        color: Theme.glassSurface
        border.width: Theme.borderWidth
        border.color: Theme.glassBorderStrong
        focus: true
        clip: true

        Keys.onEscapePressed: {
            if (root.menuStack.length > 0)
                root.popSubmenu();
            else
                root.closeRequested();
        }

        // Evita que los clics dentro de la tarjeta disparen click-away
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        // Brillo interior superior sutil para acabado cristalino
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
            anchors.margins: card.pad
            spacing: Math.round(Theme.spacingXs * Config.uiScale)

            // Cabecera con nombre de la app o botón volver en submenú
            RowLayout {
                id: headerRow
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                Rectangle {
                    visible: root.menuStack.length > 0
                    implicitWidth: Math.round(22 * Config.uiScale)
                    implicitHeight: Math.round(22 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: backSubMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                    IconGlyph {
                        anchors.centerIn: parent
                        name: "chevron_left"
                        size: Math.round(12 * Config.uiScale)
                        strokeColor: Theme.textPrimary
                    }

                    MouseArea {
                        id: backSubMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.popSubmenu()
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: root.menuStack.length > 0 ? 0 : Math.round(Theme.spacingSm * Config.uiScale)
                    Layout.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    Layout.topMargin: Math.round(2 * Config.uiScale)
                    Layout.bottomMargin: Math.round(2 * Config.uiScale)
                    text: root.headerTitle
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.divider
            }

            Flickable {
                id: menuFlick
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: entriesCol.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: entriesCol
                    width: menuFlick.width
                    spacing: Math.round(2 * Config.uiScale)

                    Repeater {
                        model: root.menuEntries

                        Loader {
                            id: entryLoader
                            required property var modelData
                            Layout.fillWidth: true
                            sourceComponent: (entryLoader.modelData && entryLoader.modelData.isSeparator)
                                ? separatorComp
                                : itemComp

                            property var entryData: entryLoader.modelData
                        }
                    }

                    Text {
                        visible: root.menuEntries.length === 0
                        Layout.fillWidth: true
                        Layout.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        Layout.topMargin: Math.round(Theme.spacingXs * Config.uiScale)
                        Layout.bottomMargin: Math.round(Theme.spacingXs * Config.uiScale)
                        text: "Sin acciones disponibles"
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }
                }
            }
        }
    }

    Component {
        id: separatorComp

        Item {
            implicitHeight: Math.round(Theme.spacingSm * Config.uiScale)

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Math.round(Theme.spacingXs * Config.uiScale)
                anchors.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                anchors.verticalCenter: parent.verticalCenter
                height: Theme.borderWidth
                color: Theme.divider
            }
        }
    }

    Component {
        id: itemComp

        Rectangle {
            id: rowRect
            readonly property var entry: entryData
            readonly property bool isEnabled: Boolean(entry && entry.enabled)
            readonly property bool hasChildren: Boolean(entry && entry.hasChildren)
            readonly property int btnType: entry ? entry.buttonType : QsMenuButtonType.None
            readonly property bool isChecked: Boolean(entry && entry.checkState === Qt.Checked)
            readonly property string iconSource: (entry && entry.icon) ? String(entry.icon) : ""

            implicitHeight: Math.round(Theme.trayMenuRowHeight * Config.uiScale)
            radius: Theme.radiusSm
            opacity: rowRect.isEnabled ? 1.0 : Theme.mutedOpacity
            color: (rowRect.isEnabled && rowMouse.containsMouse) ? Theme.glassCardHoverBackground : Theme.transparent

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                // Indicador de checkbox / radio o icono de la entrada
                Item {
                    implicitWidth: Math.round(Theme.trayMenuIconSize * Config.uiScale)
                    implicitHeight: Math.round(Theme.trayMenuIconSize * Config.uiScale)
                    visible: rowRect.btnType !== QsMenuButtonType.None || rowRect.iconSource.length > 0

                    Rectangle {
                        anchors.centerIn: parent
                        visible: rowRect.btnType === QsMenuButtonType.CheckBox
                        width: Math.round(Theme.trayMenuCheckSize * Config.uiScale)
                        height: Math.round(Theme.trayMenuCheckSize * Config.uiScale)
                        radius: Math.round(3 * Config.uiScale)
                        color: rowRect.isChecked ? Theme.surfaceAccent : Theme.transparent
                        border.width: Theme.borderWidth
                        border.color: rowRect.isChecked ? Theme.surfaceAccent : Theme.borderStrong

                        Text {
                            anchors.centerIn: parent
                            visible: rowRect.isChecked
                            text: "✓"
                            renderType: Text.NativeRendering
                            color: Theme.textInverse
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Bold
                        }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        visible: rowRect.btnType === QsMenuButtonType.RadioButton
                        width: Math.round(Theme.trayMenuCheckSize * Config.uiScale)
                        height: Math.round(Theme.trayMenuCheckSize * Config.uiScale)
                        radius: Theme.radiusPill
                        color: Theme.transparent
                        border.width: Theme.borderWidth
                        border.color: rowRect.isChecked ? Theme.surfaceAccent : Theme.borderStrong

                        Rectangle {
                            anchors.centerIn: parent
                            visible: rowRect.isChecked
                            width: Math.round(6 * Config.uiScale)
                            height: Math.round(6 * Config.uiScale)
                            radius: Theme.radiusPill
                            color: Theme.surfaceAccent
                        }
                    }

                    IconImage {
                        anchors.fill: parent
                        visible: rowRect.btnType === QsMenuButtonType.None && rowRect.iconSource.length > 0
                        source: rowRect.iconSource
                        asynchronous: true
                        mipmap: true
                        backer.cache: true
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: rowRect.entry ? root.cleanLabel(rowRect.entry.text) : ""
                    renderType: Text.NativeRendering
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    elide: Text.ElideRight
                }

                IconGlyph {
                    visible: rowRect.hasChildren
                    name: "chevron_right"
                    size: Math.round(11 * Config.uiScale)
                    strokeColor: Theme.textSecondary
                }
            }

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                enabled: rowRect.isEnabled
                hoverEnabled: enabled
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    const entry = rowRect.entry;
                    if (!entry || !entry.enabled)
                        return;
                    if (entry.hasChildren) {
                        root.pushSubmenu(entry);
                    } else {
                        entry.triggered();
                        root.closeRequested();
                    }
                }
            }
        }
    }
}
