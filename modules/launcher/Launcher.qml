import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../../config"
import "../../services"
import "../../theme"
import "emojiData.js" as EmojiData

PanelWindow {
    id: root

    property var targetScreen: null
    property bool open: false
    property real openProgress: root.open ? 1.0 : 0.0

    Behavior on openProgress {
        NumberAnimation {
            duration: root.open ? Theme.animNormal : Theme.animFast
            easing.type: Easing.OutCubic
        }
    }
    // "apps" | "clipboard" | "emojis"
    property string activeTab: "apps"
    property string emojiCategory: "all"
    property string copiedEmojiNotice: ""
    property int selectedIndex: 0
    property bool confirmClearClipboard: false
    property double _openedAtMs: 0
    property double _lastMetaCloseMs: 0
    property bool _metaOnlyPressed: false
    readonly property int _metaGraceMs: 180
    readonly property int _metaCloseCooldownMs: 350
    readonly property var _tabOrder: ["apps", "clipboard", "emojis"]
    readonly property var emojiCategories: EmojiData.categories((Config.recentEmojis || []).length > 0)
    readonly property int emojiColumns: {
        const avail = Math.max(1, emojiGrid.width);
        const minCell = Math.round(Theme.launcherEmojiCellSize * Config.uiScale);
        return Math.max(6, Math.floor(avail / minCell));
    }

    readonly property var results: {
        const q = searchInput ? searchInput.text : "";
        if (root.activeTab === "clipboard")
            return ClipboardService.filter(q);
        if (root.activeTab === "emojis")
            return EmojiData.filter(q, root.emojiCategory, Config.recentEmojis);
        return AppsService.search(q);
    }

    readonly property var selectedEmojiItem: {
        if (root.activeTab !== "emojis" || !root.results || root.results.length === 0)
            return null;
        const idx = Math.max(0, Math.min(root.results.length - 1, root.selectedIndex));
        return root.results[idx];
    }

    readonly property int cardWidth: Math.min(
        Math.round(Theme.launcherWidth * Config.uiScale),
        Math.max(Math.round(320 * Config.uiScale), root.width - Math.round(Theme.barMarginHorizontal * 4 * Config.uiScale))
    )
    readonly property int cardHeight: Math.min(
        Math.round(Theme.launcherHeight * Config.uiScale),
        Math.max(Math.round(280 * Config.uiScale), root.height - Math.round(Theme.barMarginVertical * 8 * Config.uiScale))
    )

    Timer {
        id: deferredRefreshTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (!root.open)
                return;
            if (root.activeTab === "clipboard")
                ClipboardService.refresh();
            else if (root.activeTab === "apps")
                AppsService.refreshUserDesktops();
        }
    }

    Timer {
        id: emojiCloseTimer
        interval: 220
        repeat: false
        onTriggered: {
            root.copiedEmojiNotice = "";
            root.close();
        }
    }

    function _isMetaKey(key) {
        return key === Qt.Key_Super_L || key === Qt.Key_Super_R || key === Qt.Key_Meta;
    }

    function _handleMetaKeyPress(event) {
        if (!root.open)
            return false;
        if (root._isMetaKey(event.key)) {
            if (!event.isAutoRepeat)
                root._metaOnlyPressed = true;
            return true;
        }
        if (root._metaOnlyPressed)
            root._metaOnlyPressed = false;
        return false;
    }

    function _isInMetaCloseCooldown() {
        return root._lastMetaCloseMs > 0 && (Date.now() - root._lastMetaCloseMs) < root._metaCloseCooldownMs;
    }

    function _handleMetaKeyRelease(event) {
        if (!root.open) {
            root._metaOnlyPressed = false;
            return false;
        }
        if (!root._isMetaKey(event.key) || event.isAutoRepeat)
            return false;
        const shouldClose = root._metaOnlyPressed && (Date.now() - root._openedAtMs >= root._metaGraceMs);
        root._metaOnlyPressed = false;
        if (shouldClose) {
            root._lastMetaCloseMs = Date.now();
            root.close();
            event.accepted = true;
            return true;
        }
        return false;
    }

    function openWithTab(tabName) {
        if (!root.targetScreen)
            return;
        if (!root.open && root._isInMetaCloseCooldown())
            return;
        emojiCloseTimer.stop();
        root.copiedEmojiNotice = "";
        if (tabName === "clipboard" || tabName === "emojis")
            root.activeTab = tabName;
        else
            root.activeTab = "apps";
        if (root.activeTab === "emojis" && root.emojiCategory === "recent" && (Config.recentEmojis || []).length === 0)
            root.emojiCategory = "all";
        root.confirmClearClipboard = false;
        root.selectedIndex = 0;
        root._openedAtMs = Date.now();
        root._metaOnlyPressed = false;
        if (searchInput)
            searchInput.text = "";
        root.open = true;
        // Diferir el refresco externo para no trabar el primer frame de apertura
        deferredRefreshTimer.restart();
        Qt.callLater(function() {
            searchInput.forceActiveFocus();
            resultsView.positionViewAtBeginning();
            emojiGrid.positionViewAtBeginning();
        });
    }

    function openLauncher() {
        root.openWithTab("apps");
    }

    function openClipboard() {
        root.openWithTab("clipboard");
    }

    function openEmojis() {
        root.openWithTab("emojis");
    }

    function close() {
        emojiCloseTimer.stop();
        root.copiedEmojiNotice = "";
        root.open = false;
        root.confirmClearClipboard = false;
        root._metaOnlyPressed = false;
    }

    function toggle() {
        if (root.open) {
            root.close();
            return;
        }
        if (root._isInMetaCloseCooldown())
            return;
        root.openLauncher();
    }

    function cycleTab(step) {
        const order = root._tabOrder;
        const cur = order.indexOf(root.activeTab);
        const idx = cur >= 0 ? cur : 0;
        const next = (idx + step + order.length) % order.length;
        root.switchTab(order[next]);
    }

    function switchTab(tabName) {
        if (root.activeTab === tabName)
            return;
        emojiCloseTimer.stop();
        root.copiedEmojiNotice = "";
        root.activeTab = tabName;
        if (tabName === "emojis" && root.emojiCategory === "recent" && (Config.recentEmojis || []).length === 0)
            root.emojiCategory = "all";
        root.confirmClearClipboard = false;
        root.selectedIndex = 0;
        if (tabName === "clipboard")
            ClipboardService.refresh();
        resultsView.positionViewAtBeginning();
        emojiGrid.positionViewAtBeginning();
        Qt.callLater(function() {
            searchInput.forceActiveFocus();
        });
    }

    function setEmojiCategory(catId) {
        root.emojiCategory = String(catId || "all");
        root.selectedIndex = 0;
        emojiGrid.positionViewAtBeginning();
        searchInput.forceActiveFocus();
    }

    function moveSelection(delta) {
        const len = root.results.length;
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + delta));
        root.selectedIndex = next;
        if (root.activeTab === "emojis")
            emojiGrid.positionViewAtIndex(next, GridView.Contain);
        else
            resultsView.positionViewAtIndex(next, ListView.Contain);
    }

    function activateSelected() {
        const list = root.results;
        if (!list || list.length === 0)
            return;
        const idx = Math.max(0, Math.min(list.length - 1, root.selectedIndex));
        root.activateItem(list[idx]);
    }

    function activateItem(item) {
        if (!item)
            return;
        if (root.activeTab === "emojis") {
            const emoji = String(item.e || "");
            if (emoji.length === 0)
                return;
            ClipboardService.copyEphemeral(emoji);
            Config.addRecentEmoji(emoji);
            root.copiedEmojiNotice = `Copiado ${emoji}`;
            emojiCloseTimer.restart();
            return;
        }
        if (root.activeTab === "clipboard") {
            ClipboardService.copyItem(item.text);
        } else {
            AppsService.launch(item);
        }
        root.close();
    }

    onResultsChanged: {
        if (root.results.length === 0)
            root.selectedIndex = 0;
        else if (root.selectedIndex >= root.results.length)
            root.selectedIndex = root.results.length - 1;
    }

    onTargetScreenChanged: {
        if (!root.targetScreen && root.open)
            root.close();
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
    WlrLayershell.namespace: "mi-shell-launcher"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Fondo semitransparente para cierre al hacer clic afuera (click-away)
    Rectangle {
        anchors.fill: parent
        color: Theme.scrimBackground
        opacity: root.openProgress

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: root.close()
        }
    }

    // Tarjeta principal centrada
    Rectangle {
        id: card
        width: root.cardWidth
        height: root.cardHeight
        anchors.horizontalCenter: parent.horizontalCenter
        y: {
            const preferred = Math.round(Theme.launcherTopOffset * Config.uiScale);
            const maxY = Math.max(Math.round(Theme.spacingLg * Config.uiScale), root.height - height - Math.round(Theme.spacingLg * Config.uiScale));
            return Math.min(preferred, maxY);
        }
        radius: Theme.radiusLg
        color: Theme.glassSurface
        border.width: Theme.borderWidth
        border.color: Theme.glassBorderStrong
        clip: true
        opacity: root.openProgress
        scale: Theme.animationsEnabled ? (0.97 + 0.03 * root.openProgress) : 1.0
        transform: Translate {
            y: Theme.animationsEnabled
                ? Math.round((1.0 - root.openProgress) * -Theme.animSlideOffset * Config.uiScale)
                : 0
        }

        // Evita que los clics dentro de la tarjeta disparen el click-away
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        Keys.onEscapePressed: function(event) {
            root.close();
            event.accepted = true;
        }
        Keys.onPressed: function(event) {
            root._handleMetaKeyPress(event);
        }
        Keys.onReleased: function(event) {
            root._handleMetaKeyRelease(event);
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
            anchors.margins: Math.round(Theme.popupPadding * Config.uiScale)
            spacing: Math.round(Theme.spacingMd * Config.uiScale)

            // Barra superior: pestañas Aplicaciones / Portapapeles + cerrar
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                Rectangle {
                    implicitHeight: Math.round(Theme.pillHeight * Config.uiScale)
                    implicitWidth: Math.round(tabsRow.implicitWidth + Math.round(Theme.spacingXs * 2 * Config.uiScale))
                    radius: Theme.radiusPill
                    color: Theme.glassOverlayBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.glassBorderSubtle

                    RowLayout {
                        id: tabsRow
                        anchors.centerIn: parent
                        spacing: Math.round(2 * Config.uiScale)

                        // Pestaña Aplicaciones
                        Rectangle {
                            readonly property bool isActive: root.activeTab === "apps"
                            implicitHeight: Math.round((Theme.pillHeight - 6) * Config.uiScale)
                            implicitWidth: Math.round(appsTabRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                            radius: Theme.radiusPill
                            color: isActive
                                ? Theme.pillActiveBackground
                                : (appsTabMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)

                            RowLayout {
                                id: appsTabRow
                                anchors.centerIn: parent
                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                LauncherGlyph {
                                    name: "apps"
                                    size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                                    strokeColor: root.activeTab === "apps" ? Theme.textPrimary : Theme.textSecondary
                                }

                                Text {
                                    text: "Aplicaciones"
                                    renderType: Text.NativeRendering
                                    color: root.activeTab === "apps" ? Theme.textPrimary : Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: root.activeTab === "apps" ? Font.DemiBold : Font.Normal
                                }
                            }

                            MouseArea {
                                id: appsTabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchTab("apps")
                            }
                        }

                        // Pestaña Portapapeles
                        Rectangle {
                            readonly property bool isActive: root.activeTab === "clipboard"
                            implicitHeight: Math.round((Theme.pillHeight - 6) * Config.uiScale)
                            implicitWidth: Math.round(clipTabRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                            radius: Theme.radiusPill
                            color: isActive
                                ? Theme.pillActiveBackground
                                : (clipTabMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)

                            RowLayout {
                                id: clipTabRow
                                anchors.centerIn: parent
                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                LauncherGlyph {
                                    name: "clipboard"
                                    size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                                    strokeColor: root.activeTab === "clipboard" ? Theme.textPrimary : Theme.textSecondary
                                }

                                Text {
                                    text: "Portapapeles"
                                    renderType: Text.NativeRendering
                                    color: root.activeTab === "clipboard" ? Theme.textPrimary : Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: root.activeTab === "clipboard" ? Font.DemiBold : Font.Normal
                                }
                            }

                            MouseArea {
                                id: clipTabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchTab("clipboard")
                            }
                        }

                        // Pestaña Emojis
                        Rectangle {
                            readonly property bool isActive: root.activeTab === "emojis"
                            implicitHeight: Math.round((Theme.pillHeight - 6) * Config.uiScale)
                            implicitWidth: Math.round(emojiTabRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                            radius: Theme.radiusPill
                            color: isActive
                                ? Theme.pillActiveBackground
                                : (emojiTabMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)

                            RowLayout {
                                id: emojiTabRow
                                anchors.centerIn: parent
                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                LauncherGlyph {
                                    name: "emoji"
                                    size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                                    strokeColor: root.activeTab === "emojis" ? Theme.textPrimary : Theme.textSecondary
                                }

                                Text {
                                    text: "Emojis"
                                    renderType: Text.NativeRendering
                                    color: root.activeTab === "emojis" ? Theme.textPrimary : Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: root.activeTab === "emojis" ? Font.DemiBold : Font.Normal
                                }
                            }

                            MouseArea {
                                id: emojiTabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchTab("emojis")
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Feedback discreto al copiar un emoji
                Rectangle {
                    visible: root.copiedEmojiNotice.length > 0
                    implicitHeight: Math.round(24 * Config.uiScale)
                    implicitWidth: Math.round(copiedEmojiLabel.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                    radius: Theme.radiusPill
                    color: Theme.accentSubtle
                    border.width: Theme.borderWidth
                    border.color: Theme.accentBorder

                    Text {
                        id: copiedEmojiLabel
                        anchors.centerIn: parent
                        text: root.copiedEmojiNotice
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        font.weight: Font.DemiBold
                    }
                }

                // Botón limpiar historial (solo visible en pestaña Portapapeles con elementos)
                Rectangle {
                    visible: root.activeTab === "clipboard" && ClipboardService.count > 0
                    implicitHeight: Math.round(26 * Config.uiScale)
                    implicitWidth: Math.round(clearRow.implicitWidth + Math.round(Theme.spacingMd * Config.uiScale))
                    radius: Theme.radiusSm
                    color: root.confirmClearClipboard
                        ? Theme.dangerSurface
                        : (clearMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated)
                    border.width: Theme.borderWidth
                    border.color: root.confirmClearClipboard ? Theme.dangerBorder : Theme.borderSubtle

                    RowLayout {
                        id: clearRow
                        anchors.centerIn: parent
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        LauncherGlyph {
                            name: "trash"
                            size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                            strokeColor: root.confirmClearClipboard ? Theme.danger : Theme.textSecondary
                        }

                        Text {
                            text: root.confirmClearClipboard ? "¿Confirmar?" : "Limpiar"
                            renderType: Text.NativeRendering
                            color: root.confirmClearClipboard ? Theme.danger : Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: root.confirmClearClipboard ? Font.DemiBold : Font.Normal
                        }
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.confirmClearClipboard) {
                                root.confirmClearClipboard = false;
                                ClipboardService.clearHistory();
                            } else {
                                root.confirmClearClipboard = true;
                            }
                            searchInput.forceActiveFocus();
                        }
                    }
                }

                // Contador discreto
                Text {
                    text: String(root.results.length)
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                // Cerrar
                Rectangle {
                    implicitWidth: Math.round(26 * Config.uiScale)
                    implicitHeight: Math.round(26 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: closeMouse.containsMouse ? Theme.surfaceHover : Theme.transparent

                    LauncherGlyph {
                        anchors.centerIn: parent
                        name: "close"
                        size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                        strokeColor: closeMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.close()
                    }
                }
            }

            // Campo de búsqueda
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.round(42 * Config.uiScale)
                radius: Theme.radiusMd
                color: Theme.glassCardBackground
                border.width: Theme.borderWidth
                border.color: searchInput.activeFocus ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    LauncherGlyph {
                        name: "search"
                        size: Math.round(Theme.iconSize * Config.uiScale)
                        strokeColor: Theme.textMuted
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        TextInput {
                            id: searchInput
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            selectionColor: Theme.surfaceActive
                            selectedTextColor: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeLg * Config.uiScale)
                            clip: true
                            focus: true

                            onTextChanged: {
                                root.selectedIndex = 0;
                                resultsView.positionViewAtBeginning();
                                emojiGrid.positionViewAtBeginning();
                            }

                            Keys.onEscapePressed: function(event) {
                                root.close();
                                event.accepted = true;
                            }
                            Keys.onUpPressed: function(event) {
                                root.moveSelection(root.activeTab === "emojis" ? -root.emojiColumns : -1);
                                event.accepted = true;
                            }
                            Keys.onDownPressed: function(event) {
                                root.moveSelection(root.activeTab === "emojis" ? root.emojiColumns : 1);
                                event.accepted = true;
                            }
                            Keys.onLeftPressed: function(event) {
                                if (root.activeTab === "emojis" && searchInput.text.length === 0) {
                                    root.moveSelection(-1);
                                    event.accepted = true;
                                }
                            }
                            Keys.onRightPressed: function(event) {
                                if (root.activeTab === "emojis" && searchInput.text.length === 0) {
                                    root.moveSelection(1);
                                    event.accepted = true;
                                }
                            }
                            Keys.onReturnPressed: function(event) {
                                root.activateSelected();
                                event.accepted = true;
                            }
                            Keys.onEnterPressed: function(event) {
                                root.activateSelected();
                                event.accepted = true;
                            }
                            Keys.onTabPressed: function(event) {
                                root.cycleTab(1);
                                event.accepted = true;
                            }
                            Keys.onBacktabPressed: function(event) {
                                root.cycleTab(-1);
                                event.accepted = true;
                            }
                            Keys.onPressed: function(event) {
                                if (root._handleMetaKeyPress(event))
                                    return;
                                if (event.key === Qt.Key_PageDown) {
                                    root.moveSelection(root.activeTab === "emojis" ? root.emojiColumns * 3 : 6);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_PageUp) {
                                    root.moveSelection(root.activeTab === "emojis" ? -root.emojiColumns * 3 : -6);
                                    event.accepted = true;
                                }
                            }
                            Keys.onReleased: function(event) {
                                root._handleMetaKeyRelease(event);
                            }
                        }

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: searchInput.text.length === 0
                            text: {
                                if (root.activeTab === "clipboard")
                                    return "Filtrar historial del portapapeles...";
                                if (root.activeTab === "emojis")
                                    return "Buscar emoji (ej: fuego, risa, ok, rocket)...";
                                return "Buscar aplicaciones...";
                            }
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeLg * Config.uiScale)
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        visible: searchInput.text.length > 0
                        implicitWidth: Math.round(20 * Config.uiScale)
                        implicitHeight: Math.round(20 * Config.uiScale)
                        radius: Theme.radiusPill
                        color: clearSearchMouse.containsMouse ? Theme.surfaceHover : Theme.transparent

                        LauncherGlyph {
                            anchors.centerIn: parent
                            name: "close"
                            size: Math.round(10 * Config.uiScale)
                            strokeColor: clearSearchMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                        }

                        MouseArea {
                            id: clearSearchMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = "";
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // Categorías de emojis (solo en pestaña Emojis y sin búsqueda activa)
            Flickable {
                visible: root.activeTab === "emojis" && searchInput.text.length === 0
                Layout.fillWidth: true
                implicitHeight: Math.round(Theme.launcherEmojiCategoryHeight * Config.uiScale)
                contentWidth: emojiCatRow.implicitWidth
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                RowLayout {
                    id: emojiCatRow
                    height: parent.height
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                    Repeater {
                        model: root.emojiCategories

                        Rectangle {
                            id: catPill
                            required property var modelData
                            readonly property bool isActive: root.emojiCategory === modelData.id
                            implicitHeight: Math.round(Theme.launcherEmojiCategoryHeight * Config.uiScale)
                            implicitWidth: Math.round(catText.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                            radius: Theme.radiusPill
                            color: catPill.isActive
                                ? Theme.surfaceAccent
                                : (catMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                            border.width: Theme.borderWidth
                            border.color: catPill.isActive ? Theme.surfaceAccent : Theme.glassBorderSubtle

                            Text {
                                id: catText
                                anchors.centerIn: parent
                                text: catPill.modelData.label
                                renderType: Text.NativeRendering
                                color: catPill.isActive ? Theme.textInverse : Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                font.weight: catPill.isActive ? Font.DemiBold : Font.Normal
                            }

                            MouseArea {
                                id: catMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setEmojiCategory(catPill.modelData.id)
                            }
                        }
                    }
                }
            }

            // Lista de resultados (Apps / Portapapeles) y grilla de Emojis
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ListView {
                    id: resultsView
                    anchors.fill: parent
                    visible: root.activeTab !== "emojis"
                    clip: true
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)
                    model: root.activeTab !== "emojis" ? root.results : []
                    boundsBehavior: Flickable.StopAtBounds
                    cacheBuffer: Math.round(Theme.launcherItemHeight * Config.uiScale * 6)

                    delegate: Rectangle {
                        id: rowItem
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: index === root.selectedIndex
                        readonly property bool isApp: root.activeTab === "apps"
                        readonly property bool isPinned: rowItem.isApp ? Config.isPinned(rowItem.modelData.id) : false

                        width: resultsView.width
                        height: Math.round(Theme.launcherItemHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        color: isSelected
                            ? Theme.surfaceActive
                            : (rowMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)
                        border.width: isSelected ? Theme.borderWidth : 0
                        border.color: Theme.borderStrong

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: {
                                if (root.selectedIndex !== rowItem.index)
                                    root.selectedIndex = rowItem.index;
                            }
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.RightButton && rowItem.isApp) {
                                    Config.togglePinApp(rowItem.modelData.id);
                                    searchInput.forceActiveFocus();
                                    return;
                                }
                                root.activateItem(rowItem.modelData);
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            spacing: Math.round(Theme.spacingMd * Config.uiScale)

                            // Icono de app (o inicial de respaldo) / número de portapapeles
                            Rectangle {
                                implicitWidth: Math.round(Theme.launcherIconSize * Config.uiScale)
                                implicitHeight: Math.round(Theme.launcherIconSize * Config.uiScale)
                                radius: Theme.radiusSm
                                color: rowItem.isApp && rowItem.modelData.iconSource.length > 0
                                    ? Theme.transparent
                                    : Theme.badgeBackground
                                border.width: rowItem.isApp && rowItem.modelData.iconSource.length > 0
                                    ? 0
                                    : Theme.borderWidth
                                border.color: Theme.borderSubtle

                                IconImage {
                                    anchors.fill: parent
                                    visible: rowItem.isApp && rowItem.modelData.iconSource.length > 0
                                    source: rowItem.isApp ? rowItem.modelData.iconSource : ""
                                    asynchronous: true
                                    mipmap: true
                                    backer.cache: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !rowItem.isApp || rowItem.modelData.iconSource.length === 0
                                    text: rowItem.isApp
                                        ? rowItem.modelData.initial
                                        : String(rowItem.index + 1)
                                    renderType: Text.NativeRendering
                                    color: rowItem.isSelected ? Theme.textPrimary : Theme.textSecondary
                                    font.family: rowItem.isApp ? Theme.fontFamily : Theme.monoFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }
                            }

                            // Texto principal y secundario
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: rowItem.isApp
                                        ? rowItem.modelData.name
                                        : rowItem.modelData.preview
                                    renderType: Text.NativeRendering
                                    color: Theme.textPrimary
                                    font.family: rowItem.isApp ? Theme.fontFamily : Theme.monoFamily
                                    font.pixelSize: Math.round((rowItem.isApp ? Theme.fontSizeMd : Theme.fontSizeSm) * Config.uiScale)
                                    font.weight: rowItem.isSelected ? Font.DemiBold : Font.Medium
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: rowItem.isApp
                                        ? rowItem.modelData.subtitle.length > 0
                                        : true
                                    text: {
                                        if (rowItem.isApp)
                                            return rowItem.modelData.subtitle;
                                        const lines = rowItem.modelData.lineCount;
                                        const chars = rowItem.modelData.charCount;
                                        return lines > 1
                                            ? `${lines} líneas · ${chars} caracteres`
                                            : `${chars} caracteres`;
                                    }
                                    renderType: Text.NativeRendering
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    elide: Text.ElideRight
                                }
                            }

                            // Etiqueta Flatpak discreta
                            Rectangle {
                                visible: rowItem.isApp && rowItem.modelData.isFlatpak
                                implicitWidth: Math.round(flatpakLabel.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                                implicitHeight: Math.round(20 * Config.uiScale)
                                radius: Theme.radiusPill
                                color: Theme.badgeBackground
                                border.width: Theme.borderWidth
                                border.color: Theme.borderSubtle

                                Text {
                                    id: flatpakLabel
                                    anchors.centerIn: parent
                                    text: "Flatpak"
                                    renderType: Text.NativeRendering
                                    color: Theme.textSecondary
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                }
                            }

                            // Botón rápido Eliminar elemento individual del portapapeles
                            Rectangle {
                                id: removeClipBtn
                                visible: !rowItem.isApp && (rowItem.isSelected || rowMouse.containsMouse || removeClipMouse.containsMouse)
                                implicitWidth: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                                implicitHeight: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                                radius: Theme.radiusSm
                                color: removeClipMouse.containsMouse ? Theme.dangerSurface : Theme.transparent
                                border.width: removeClipMouse.containsMouse ? Theme.borderWidth : 0
                                border.color: Theme.dangerBorder

                                LauncherGlyph {
                                    anchors.centerIn: parent
                                    name: "close"
                                    size: Math.round((Theme.iconSize - 3) * Config.uiScale)
                                    strokeColor: removeClipMouse.containsMouse ? Theme.danger : Theme.textMuted
                                }

                                MouseArea {
                                    id: removeClipMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ClipboardService.removeItem(rowItem.modelData.index);
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }

                            // Botón rápido Anclar / Desanclar en la barra de tareas
                            Rectangle {
                                id: pinBtn
                                visible: rowItem.isApp && (rowItem.isPinned || rowItem.isSelected || rowMouse.containsMouse || pinMouse.containsMouse)
                                implicitWidth: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                                implicitHeight: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                                radius: Theme.radiusSm
                                color: pinMouse.containsMouse
                                    ? Theme.surfaceHover
                                    : (rowItem.isPinned ? Theme.surfaceElevated : Theme.transparent)
                                border.width: (pinMouse.containsMouse || rowItem.isPinned) ? Theme.borderWidth : 0
                                border.color: rowItem.isPinned ? Theme.borderStrong : Theme.borderSubtle

                                LauncherGlyph {
                                    anchors.centerIn: parent
                                    name: "pin"
                                    filled: rowItem.isPinned
                                    size: Math.round((Theme.iconSize - 1) * Config.uiScale)
                                    strokeColor: rowItem.isPinned
                                        ? Theme.textPrimary
                                        : (pinMouse.containsMouse ? Theme.textPrimary : Theme.textMuted)
                                }

                                MouseArea {
                                    id: pinMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Config.togglePinApp(rowItem.modelData.id);
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }

                // Grilla de emojis (solo en pestaña Emojis)
                GridView {
                    id: emojiGrid
                    anchors.fill: parent
                    anchors.bottomMargin: root.selectedEmojiItem
                        ? Math.round((Theme.launcherEmojiPreviewHeight + Theme.spacingXs) * Config.uiScale)
                        : 0
                    visible: root.activeTab === "emojis"
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    cellWidth: Math.floor(Math.max(1, width) / Math.max(1, root.emojiColumns))
                    cellHeight: Math.round(Theme.launcherEmojiCellSize * Config.uiScale)
                    cacheBuffer: cellHeight * 4
                    model: root.activeTab === "emojis" ? root.results : []

                    delegate: Item {
                        id: emojiCell
                        required property var modelData
                        required property int index
                        readonly property bool isSelected: index === root.selectedIndex

                        width: emojiGrid.cellWidth
                        height: emojiGrid.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: Math.round(2 * Config.uiScale)
                            radius: Theme.radiusMd
                            color: emojiCell.isSelected
                                ? Theme.surfaceActive
                                : (emojiCellMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)
                            border.width: emojiCell.isSelected ? Theme.borderWidth : 0
                            border.color: Theme.accentBorder

                            Text {
                                anchors.centerIn: parent
                                text: emojiCell.modelData.e
                                font.pixelSize: Math.round(Theme.launcherEmojiFontSize * Config.uiScale)
                                renderType: Text.NativeRendering
                            }

                            MouseArea {
                                id: emojiCellMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPositionChanged: {
                                    if (root.selectedIndex !== emojiCell.index)
                                        root.selectedIndex = emojiCell.index;
                                }
                                onClicked: root.activateItem(emojiCell.modelData)
                            }
                        }
                    }
                }

                // Vista previa discreta del emoji seleccionado
                Rectangle {
                    visible: root.activeTab === "emojis" && root.selectedEmojiItem !== null
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: Math.round(Theme.launcherEmojiPreviewHeight * Config.uiScale)
                    radius: Theme.radiusSm
                    color: Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.glassBorderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        Text {
                            text: root.selectedEmojiItem ? root.selectedEmojiItem.e : ""
                            font.pixelSize: Math.round((Theme.fontSizeTitle + 2) * Config.uiScale)
                            renderType: Text.NativeRendering
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.selectedEmojiItem ? root.selectedEmojiItem.n : ""
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }

                        Text {
                            text: "wl-copy"
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.monoFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        }
                    }
                }

                // Estado vacío
                Text {
                    anchors.centerIn: parent
                    visible: root.results.length === 0
                    horizontalAlignment: Text.AlignHCenter
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                    text: {
                        if (root.activeTab === "clipboard") {
                            if (!ClipboardService.available)
                                return "wl-clipboard no está disponible en esta sesión.";
                            return searchInput.text.length > 0
                                ? "Sin coincidencias en el portapapeles."
                                : "El historial del portapapeles está vacío.";
                        }
                        if (root.activeTab === "emojis")
                            return "No se encontraron emojis.";
                        return "No se encontraron aplicaciones.";
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.divider
            }

            // Pie con atajos de teclado
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingLg * Config.uiScale)

                Text {
                    text: root.activeTab === "emojis" ? "↑↓←→ Navegar" : "↑↓ Navegar"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Text {
                    text: root.activeTab === "apps" ? "Enter Abrir" : "Enter Copiar"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Text {
                    text: "Tab Cambiar pestaña"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Text {
                    visible: root.activeTab === "apps"
                    text: "Clic der. Anclar"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "Meta / Esc Cerrar"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }
            }
        }
    }
}
