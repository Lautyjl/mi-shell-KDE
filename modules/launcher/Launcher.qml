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

    // "apps" | "clipboard" | "emojis" | "wallpapers"
    property string activeTab: "apps"
    property string emojiCategory: "all"
    property string wallpaperFilter: "all"
    property string copiedEmojiNotice: ""
    property string wallpaperNotice: ""
    property int selectedIndex: 0
    property bool confirmClearClipboard: false
    property double _openedAtMs: 0
    property double _lastMetaCloseMs: 0
    property bool _metaOnlyPressed: false
    readonly property int _metaGraceMs: 180
    readonly property int _metaCloseCooldownMs: 350

    readonly property var _tabOrder: Config.enableWallpaperPicker
        ? ["apps", "clipboard", "emojis", "wallpapers"]
        : ["apps", "clipboard", "emojis"]

    readonly property var _tabItems: {
        const base = [
            { id: "apps", label: "Apps", icon: "apps" },
            { id: "clipboard", label: "Portapapeles", icon: "clipboard" },
            { id: "emojis", label: "Emojis", icon: "emoji" }
        ];
        if (Config.enableWallpaperPicker)
            base.push({ id: "wallpapers", label: "Fondos", icon: "wallpaper" });
        return base;
    }

    readonly property var _wallpaperFilters: [
        { id: "all", label: "Todos" },
        { id: "video", label: "Videos" },
        { id: "image", label: "Imágenes" }
    ]

    readonly property var emojiCategories: EmojiData.categories((Config.recentEmojis || []).length > 0)
    readonly property int emojiColumns: {
        const avail = Math.max(1, emojiGrid.width);
        const minCell = Math.round(Theme.launcherEmojiCellSize * Config.uiScale);
        return Math.max(6, Math.floor(avail / minCell));
    }
    readonly property int wallpaperColumns: Math.max(2, Theme.launcherWallpaperGridColumns)

    readonly property var results: {
        const q = searchInput ? searchInput.text : "";
        if (root.activeTab === "clipboard")
            return ClipboardService.filter(q);
        if (root.activeTab === "emojis")
            return EmojiData.filter(q, root.emojiCategory, Config.recentEmojis);
        if (root.activeTab === "wallpapers")
            return WallpaperPickerService.filter(root.wallpaperFilter, q);
        return AppsService.search(q);
    }

    readonly property var selectedEmojiItem: {
        if (root.activeTab !== "emojis" || !root.results || root.results.length === 0)
            return null;
        const idx = Math.max(0, Math.min(root.results.length - 1, root.selectedIndex));
        return root.results[idx];
    }

    readonly property var selectedWallpaperItem: {
        if (root.activeTab !== "wallpapers" || !root.results || root.results.length === 0)
            return null;
        const idx = Math.max(0, Math.min(root.results.length - 1, root.selectedIndex));
        return root.results[idx];
    }

    readonly property string activeNotice: {
        if (root.copiedEmojiNotice.length > 0)
            return root.copiedEmojiNotice;
        if (root.wallpaperNotice.length > 0)
            return root.wallpaperNotice;
        return "";
    }

    readonly property int targetCardWidth: {
        const baseW = root.activeTab === "wallpapers"
            ? Theme.launcherWallpaperWidth
            : Theme.launcherWidth;
        return Math.min(
            Math.round(baseW * Config.uiScale),
            Math.max(Math.round(320 * Config.uiScale), root.width - Math.round(Theme.barMarginHorizontal * 4 * Config.uiScale))
        );
    }

    readonly property int targetCardHeight: {
        const baseH = root.activeTab === "wallpapers"
            ? Theme.launcherWallpaperHeight
            : Theme.launcherHeight;
        return Math.min(
            Math.round(baseH * Config.uiScale),
            Math.max(Math.round(280 * Config.uiScale), root.height - Math.round(Theme.barMarginVertical * 8 * Config.uiScale))
        );
    }

    Connections {
        target: Config
        function onEnableWallpaperPickerChanged() {
            if (!Config.enableWallpaperPicker && root.activeTab === "wallpapers")
                root.switchTab("apps");
        }
    }

    Connections {
        target: WallpaperPickerService
        function onWallpaperApplied(path, name) {
            if (!root.open || root.activeTab !== "wallpapers")
                return;
            root.wallpaperNotice = "Fondo aplicado";
            wallpaperNoticeTimer.restart();
        }
    }

    Timer {
        id: deferredRefreshTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (!root.open)
                return;
            if (root.activeTab === "clipboard")
                ClipboardService.refresh();
            else if (root.activeTab === "wallpapers")
                WallpaperPickerService.refresh();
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

    Timer {
        id: wallpaperNoticeTimer
        interval: 2400
        repeat: false
        onTriggered: {
            root.wallpaperNotice = "";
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

    function _resetScrollPositions() {
        resultsView.positionViewAtBeginning();
        emojiGrid.positionViewAtBeginning();
        wallpaperGrid.positionViewAtBeginning();
    }

    function _resolveTab(tabName) {
        if (tabName === "clipboard" || tabName === "emojis")
            return tabName;
        if (tabName === "wallpapers" && Config.enableWallpaperPicker)
            return "wallpapers";
        return "apps";
    }

    function openWithTab(tabName) {
        if (!root.targetScreen)
            return;
        if (!root.open && root._isInMetaCloseCooldown())
            return;
        emojiCloseTimer.stop();
        wallpaperNoticeTimer.stop();
        root.copiedEmojiNotice = "";
        root.wallpaperNotice = "";
        root.activeTab = root._resolveTab(tabName);
        if (root.activeTab === "emojis" && root.emojiCategory === "recent" && (Config.recentEmojis || []).length === 0)
            root.emojiCategory = "all";
        if (root.activeTab === "wallpapers")
            root.wallpaperFilter = "all";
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
            root._resetScrollPositions();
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

    function openWallpapers() {
        root.openWithTab("wallpapers");
    }

    function close() {
        emojiCloseTimer.stop();
        wallpaperNoticeTimer.stop();
        root.copiedEmojiNotice = "";
        root.wallpaperNotice = "";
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
        const target = root._resolveTab(tabName);
        if (root.activeTab === target)
            return;
        emojiCloseTimer.stop();
        wallpaperNoticeTimer.stop();
        root.copiedEmojiNotice = "";
        root.wallpaperNotice = "";
        root.activeTab = target;
        if (target === "emojis" && root.emojiCategory === "recent" && (Config.recentEmojis || []).length === 0)
            root.emojiCategory = "all";
        root.confirmClearClipboard = false;
        root.selectedIndex = 0;
        if (target === "clipboard")
            ClipboardService.refresh();
        else if (target === "wallpapers")
            WallpaperPickerService.refresh();
        root._resetScrollPositions();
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

    function setWallpaperFilter(filterId) {
        root.wallpaperFilter = String(filterId || "all");
        root.selectedIndex = 0;
        wallpaperGrid.positionViewAtBeginning();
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
        else if (root.activeTab === "wallpapers")
            wallpaperGrid.positionViewAtIndex(next, GridView.Contain);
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
        if (root.activeTab === "wallpapers") {
            WallpaperPickerService.applyWallpaper(item);
            searchInput.forceActiveFocus();
            return;
        }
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

    // Fondo cristalino clicable para cierre afuera (click-away)
    Rectangle {
        anchors.fill: parent
        color: Theme.launcherBackdrop
        opacity: root.openProgress

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: root.close()
        }
    }

    // Sombra/halo exterior sutil alrededor de la tarjeta principal
    Rectangle {
        x: Math.round(card.x - Math.round(6 * Config.uiScale))
        y: Math.round(card.y - Math.round(4 * Config.uiScale))
        width: Math.round(card.width + Math.round(12 * Config.uiScale))
        height: Math.round(card.height + Math.round(12 * Config.uiScale))
        radius: Math.round(Theme.radiusLg + Math.round(4 * Config.uiScale))
        color: Theme.launcherShadowRing
        opacity: root.openProgress * 0.55
        scale: card.scale
        transform: Translate {
            y: Theme.animationsEnabled
                ? Math.round((1.0 - root.openProgress) * -Theme.animSlideOffset * Config.uiScale)
                : 0
        }
    }

    // Tarjeta principal centrada (se adapta con fluidez entre vistas estándar y Fondos)
    Rectangle {
        id: card
        width: root.targetCardWidth
        height: root.targetCardHeight
        anchors.horizontalCenter: parent.horizontalCenter
        y: {
            const preferred = Math.round(Theme.launcherTopOffset * Config.uiScale);
            const maxY = Math.max(
                Math.round(Theme.spacingLg * Config.uiScale),
                root.height - height - Math.round(Theme.spacingLg * Config.uiScale)
            );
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

        Behavior on width {
            enabled: root.open && Theme.animationsEnabled
            NumberAnimation {
                duration: Theme.animNormal
                easing.type: Easing.OutCubic
            }
        }
        Behavior on height {
            enabled: root.open && Theme.animationsEnabled
            NumberAnimation {
                duration: Theme.animNormal
                easing.type: Easing.OutCubic
            }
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

        // Brillo interior superior sutil para acabado cristalino coherente con Settings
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
            spacing: 0

            // === BLOQUE SUPERIOR: BÚSQUEDA + PESTAÑAS SEGMENTADAS ===
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Math.round(Theme.launcherPadding * Config.uiScale)
                Layout.rightMargin: Math.round(Theme.launcherPadding * Config.uiScale)
                Layout.topMargin: Math.round(Theme.launcherPadding * Config.uiScale)
                Layout.bottomMargin: Math.round(Theme.spacingMd * Config.uiScale)
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                // Fila 1: Campo de búsqueda protagonista + contador + cerrar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(Theme.launcherSearchHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        color: Theme.launcherSearchBg
                        border.width: Theme.borderWidth
                        border.color: searchInput.activeFocus ? Theme.accentBorder : Theme.glassBorderSubtle

                        Behavior on border.color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        // Brillo interior fino en la barra de búsqueda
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

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingLg * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            spacing: Math.round(Theme.spacingMd * Config.uiScale)

                            LauncherGlyph {
                                name: "search"
                                size: Math.round((Theme.iconSize + 2) * Config.uiScale)
                                strokeColor: searchInput.activeFocus ? Theme.surfaceAccent : Theme.textMuted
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
                                    selectionColor: Theme.accentSubtle
                                    selectedTextColor: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeLg * Config.uiScale)
                                    clip: true
                                    focus: true

                                    onTextChanged: {
                                        root.selectedIndex = 0;
                                        root._resetScrollPositions();
                                    }

                                    Keys.onEscapePressed: function(event) {
                                        root.close();
                                        event.accepted = true;
                                    }
                                    Keys.onUpPressed: function(event) {
                                        if (root.activeTab === "emojis")
                                            root.moveSelection(-root.emojiColumns);
                                        else if (root.activeTab === "wallpapers")
                                            root.moveSelection(-root.wallpaperColumns);
                                        else
                                            root.moveSelection(-1);
                                        event.accepted = true;
                                    }
                                    Keys.onDownPressed: function(event) {
                                        if (root.activeTab === "emojis")
                                            root.moveSelection(root.emojiColumns);
                                        else if (root.activeTab === "wallpapers")
                                            root.moveSelection(root.wallpaperColumns);
                                        else
                                            root.moveSelection(1);
                                        event.accepted = true;
                                    }
                                    Keys.onLeftPressed: function(event) {
                                        if ((root.activeTab === "emojis" || root.activeTab === "wallpapers") && searchInput.text.length === 0) {
                                            root.moveSelection(-1);
                                            event.accepted = true;
                                        }
                                    }
                                    Keys.onRightPressed: function(event) {
                                        if ((root.activeTab === "emojis" || root.activeTab === "wallpapers") && searchInput.text.length === 0) {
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
                                            if (root.activeTab === "emojis")
                                                root.moveSelection(root.emojiColumns * 3);
                                            else if (root.activeTab === "wallpapers")
                                                root.moveSelection(root.wallpaperColumns * 2);
                                            else
                                                root.moveSelection(6);
                                            event.accepted = true;
                                        } else if (event.key === Qt.Key_PageUp) {
                                            if (root.activeTab === "emojis")
                                                root.moveSelection(-root.emojiColumns * 3);
                                            else if (root.activeTab === "wallpapers")
                                                root.moveSelection(-root.wallpaperColumns * 2);
                                            else
                                                root.moveSelection(-6);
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
                                        if (root.activeTab === "wallpapers")
                                            return "Buscar fondos por nombre...";
                                        return "Buscar aplicaciones...";
                                    }
                                    renderType: Text.NativeRendering
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeLg * Config.uiScale)
                                    elide: Text.ElideRight
                                }
                            }

                            // Botón × para limpiar búsqueda
                            Rectangle {
                                visible: searchInput.text.length > 0
                                implicitWidth: Math.round(Theme.launcherClearSearchSize * Config.uiScale)
                                implicitHeight: Math.round(Theme.launcherClearSearchSize * Config.uiScale)
                                radius: Theme.radiusPill
                                color: clearSearchMouse.containsMouse ? Theme.surfaceHover : Theme.launcherKeycapBg

                                Behavior on color {
                                    ColorAnimation { duration: Theme.animFast }
                                }

                                LauncherGlyph {
                                    anchors.centerIn: parent
                                    name: "close"
                                    size: Math.round(10 * Config.uiScale)
                                    strokeColor: clearSearchMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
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

                            // Contador discreto tipo badge
                            Rectangle {
                                implicitHeight: Math.round(22 * Config.uiScale)
                                implicitWidth: Math.round(countText.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                                radius: Theme.radiusPill
                                color: Theme.launcherKeycapBg

                                Text {
                                    id: countText
                                    anchors.centerIn: parent
                                    text: (root.activeTab === "wallpapers" && WallpaperPickerService.scanning)
                                        ? "..."
                                        : String(root.results.length)
                                    renderType: Text.NativeRendering
                                    color: Theme.textSecondary
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                }
                            }
                        }
                    }

                    // Botón × para cerrar ventana
                    Rectangle {
                        implicitWidth: Math.round(Theme.launcherSearchHeight * Config.uiScale)
                        implicitHeight: Math.round(Theme.launcherSearchHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        color: closeMouse.containsMouse ? Theme.launcherRowHoverBg : Theme.transparent
                        border.width: Theme.borderWidth
                        border.color: closeMouse.containsMouse ? Theme.glassBorderSubtle : Theme.transparent

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        LauncherGlyph {
                            anchors.centerIn: parent
                            name: "close"
                            size: Math.round((Theme.iconSize - 1) * Config.uiScale)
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

                // Fila 2: Selector segmentado tipo píldora (4 pestañas) + avisos/acciones contextuales
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Rectangle {
                        implicitHeight: Math.round(Theme.launcherTabTrackHeight * Config.uiScale)
                        implicitWidth: Math.round(tabsRow.implicitWidth + Math.round(Theme.settingsSegmentPadding * 2 * Config.uiScale))
                        radius: Theme.radiusPill
                        color: Theme.launcherTabTrackBg
                        border.width: Theme.borderWidth
                        border.color: Theme.glassBorderSubtle

                        RowLayout {
                            id: tabsRow
                            anchors.centerIn: parent
                            spacing: Math.round(2 * Config.uiScale)

                            Repeater {
                                model: root._tabItems

                                Rectangle {
                                    id: tabBtn
                                    required property var modelData
                                    readonly property bool isActive: root.activeTab === modelData.id

                                    implicitHeight: Math.round(Theme.launcherTabItemHeight * Config.uiScale)
                                    implicitWidth: Math.round(tabBtnRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                                    radius: Theme.radiusPill
                                    color: tabBtn.isActive
                                        ? Theme.accentSubtle
                                        : (tabMouse.containsMouse ? Theme.launcherRowHoverBg : Theme.transparent)
                                    border.width: Theme.borderWidth
                                    border.color: tabBtn.isActive ? Theme.accentBorder : Theme.transparent

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.animFast }
                                    }
                                    Behavior on border.color {
                                        ColorAnimation { duration: Theme.animFast }
                                    }

                                    RowLayout {
                                        id: tabBtnRow
                                        anchors.centerIn: parent
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        LauncherGlyph {
                                            name: tabBtn.modelData.icon
                                            size: Math.round((Theme.iconSize - 1) * Config.uiScale)
                                            strokeColor: tabBtn.isActive
                                                ? Theme.surfaceAccent
                                                : (tabMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                        }

                                        Text {
                                            text: tabBtn.modelData.label
                                            renderType: Text.NativeRendering
                                            color: tabBtn.isActive
                                                ? Theme.textPrimary
                                                : (tabMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                            font.weight: tabBtn.isActive ? Font.DemiBold : Font.Medium
                                        }
                                    }

                                    MouseArea {
                                        id: tabMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.switchTab(tabBtn.modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Aviso discreto (emoji copiado / fondo aplicado)
                    Rectangle {
                        visible: root.activeNotice.length > 0
                        implicitHeight: Math.round(Theme.launcherTabItemHeight * Config.uiScale)
                        implicitWidth: Math.round(noticeRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                        radius: Theme.radiusPill
                        color: Theme.accentSubtle
                        border.width: Theme.borderWidth
                        border.color: Theme.accentBorder

                        RowLayout {
                            id: noticeRow
                            anchors.centerIn: parent
                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                            LauncherGlyph {
                                name: "check"
                                size: Math.round(11 * Config.uiScale)
                                strokeColor: Theme.surfaceAccent
                            }

                            Text {
                                text: root.activeNotice
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    // Botón limpiar historial (solo visible en Portapapeles con elementos)
                    Rectangle {
                        visible: root.activeTab === "clipboard" && ClipboardService.count > 0
                        implicitHeight: Math.round(Theme.launcherTabItemHeight * Config.uiScale)
                        implicitWidth: Math.round(clearRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                        radius: Theme.radiusPill
                        color: root.confirmClearClipboard
                            ? Theme.dangerSurface
                            : (clearMouse.containsMouse ? Theme.surfaceHover : Theme.glassCardBackground)
                        border.width: Theme.borderWidth
                        border.color: root.confirmClearClipboard ? Theme.dangerBorder : Theme.glassBorderSubtle

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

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
                                font.weight: root.confirmClearClipboard ? Font.DemiBold : Font.Medium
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

                    // Botón discreto Reescanear (solo visible en pestaña Fondos)
                    Rectangle {
                        visible: root.activeTab === "wallpapers"
                        implicitHeight: Math.round(Theme.launcherTabItemHeight * Config.uiScale)
                        implicitWidth: Math.round(rescanRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                        radius: Theme.radiusPill
                        opacity: WallpaperPickerService.scanning ? Theme.mutedOpacity : 1.0
                        color: rescanMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: rescanMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            id: rescanRow
                            anchors.centerIn: parent
                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                            LauncherGlyph {
                                name: "refresh"
                                size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                                strokeColor: rescanMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                            }

                            Text {
                                text: WallpaperPickerService.scanning ? "Escaneando..." : "Reescanear"
                                renderType: Text.NativeRendering
                                color: rescanMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: rescanMouse
                            anchors.fill: parent
                            enabled: !WallpaperPickerService.scanning
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                WallpaperPickerService.refresh();
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.divider
            }

            // === ÁREA DE CONTENIDO ===
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: Math.round(Theme.launcherPadding * Config.uiScale)
                Layout.rightMargin: Math.round(Theme.launcherPadding * Config.uiScale)
                Layout.topMargin: Math.round(Theme.spacingMd * Config.uiScale)
                Layout.bottomMargin: Math.round(Theme.spacingMd * Config.uiScale)
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                // Categorías de emojis (solo en pestaña Emojis sin búsqueda activa)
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
                                    ? Theme.accentSubtle
                                    : (catMouse.containsMouse ? Theme.launcherRowHoverBg : Theme.glassCardBackground)
                                border.width: Theme.borderWidth
                                border.color: catPill.isActive ? Theme.accentBorder : Theme.glassBorderSubtle

                                Behavior on color {
                                    ColorAnimation { duration: Theme.animFast }
                                }

                                Text {
                                    id: catText
                                    anchors.centerIn: parent
                                    text: catPill.modelData.label
                                    renderType: Text.NativeRendering
                                    color: catPill.isActive ? Theme.textPrimary : Theme.textSecondary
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

                // Filtros compactos de Fondos (Todos / Videos / Imágenes) + carpetas
                RowLayout {
                    visible: root.activeTab === "wallpapers"
                    Layout.fillWidth: true
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Rectangle {
                        implicitHeight: Math.round(Theme.launcherEmojiCategoryHeight * Config.uiScale) + Math.round(Theme.settingsSegmentPadding * 2 * Config.uiScale)
                        implicitWidth: Math.round(wpFilterRow.implicitWidth + Math.round(Theme.settingsSegmentPadding * 2 * Config.uiScale))
                        radius: Theme.radiusPill
                        color: Theme.launcherTabTrackBg
                        border.width: Theme.borderWidth
                        border.color: Theme.glassBorderSubtle

                        RowLayout {
                            id: wpFilterRow
                            anchors.centerIn: parent
                            spacing: Math.round(2 * Config.uiScale)

                            Repeater {
                                model: root._wallpaperFilters

                                Rectangle {
                                    id: wpFilterBtn
                                    required property var modelData
                                    readonly property bool isActive: root.wallpaperFilter === modelData.id

                                    implicitHeight: Math.round(Theme.launcherEmojiCategoryHeight * Config.uiScale)
                                    implicitWidth: Math.round(wpFilterText.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                                    radius: Theme.radiusPill
                                    color: wpFilterBtn.isActive
                                        ? Theme.surfaceAccent
                                        : (wpFilterMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.animFast }
                                    }

                                    Text {
                                        id: wpFilterText
                                        anchors.centerIn: parent
                                        text: wpFilterBtn.modelData.label
                                        renderType: Text.NativeRendering
                                        color: wpFilterBtn.isActive ? Theme.textInverse : (wpFilterMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                        font.weight: wpFilterBtn.isActive ? Font.DemiBold : Font.Medium
                                    }

                                    MouseArea {
                                        id: wpFilterMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.setWallpaperFilter(wpFilterBtn.modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        Layout.maximumWidth: Math.round(card.width * 0.52)
                        visible: WallpaperPickerService.scannedDirs.length > 0
                        text: WallpaperPickerService.scannedDirs.join(" · ")
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        elide: Text.ElideMiddle
                    }
                }

                // Aviso de error discreto en Fondos
                Rectangle {
                    visible: root.activeTab === "wallpapers" && WallpaperPickerService.errorMessage.length > 0
                    Layout.fillWidth: true
                    implicitHeight: Math.round(wpErrLabel.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                    radius: Theme.radiusSm
                    color: Theme.dangerSurface
                    border.width: Theme.borderWidth
                    border.color: Theme.dangerBorder

                    Text {
                        id: wpErrLabel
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

                // Contenedor de vistas (Lista Apps/Portapapeles · Grilla Emojis · Grilla Fondos)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // Lista de Apps y Portapapeles
                    ListView {
                        id: resultsView
                        anchors.fill: parent
                        visible: root.activeTab === "apps" || root.activeTab === "clipboard"
                        clip: true
                        spacing: root.activeTab === "clipboard"
                            ? Math.round(Theme.spacingSm * Config.uiScale)
                            : Math.round(Theme.spacingXs * Config.uiScale)
                        model: (root.activeTab === "apps" || root.activeTab === "clipboard") ? root.results : []
                        boundsBehavior: Flickable.StopAtBounds
                        cacheBuffer: Math.round(Theme.launcherClipboardItemHeight * Config.uiScale * 6)

                        delegate: Rectangle {
                            id: rowItem
                            required property var modelData
                            required property int index

                            readonly property bool isSelected: index === root.selectedIndex
                            readonly property bool isApp: root.activeTab === "apps"
                            readonly property bool isPinned: rowItem.isApp ? Config.isPinned(rowItem.modelData.id) : false

                            width: resultsView.width
                            height: Math.round((rowItem.isApp ? Theme.launcherItemHeight : Theme.launcherClipboardItemHeight) * Config.uiScale)
                            radius: Theme.radiusMd
                            color: {
                                if (rowItem.isSelected)
                                    return Theme.accentSubtle;
                                if (rowMouse.containsMouse)
                                    return Theme.launcherRowHoverBg;
                                return rowItem.isApp ? Theme.transparent : Theme.glassCardBackground;
                            }
                            border.width: Theme.borderWidth
                            border.color: {
                                if (rowItem.isSelected)
                                    return Theme.accentBorder;
                                return rowItem.isApp ? Theme.transparent : Theme.glassBorderSubtle;
                            }

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }
                            Behavior on border.color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            // Indicador vertical de acento (coherente con Settings.qml)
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
                                anchors.leftMargin: Math.round(Theme.spacingLg * Config.uiScale)
                                anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                                // Icono de app / índice de portapapeles
                                Rectangle {
                                    implicitWidth: Math.round(Theme.launcherIconSize * Config.uiScale)
                                    implicitHeight: Math.round(Theme.launcherIconSize * Config.uiScale)
                                    radius: Theme.radiusSm
                                    color: rowItem.isApp && rowItem.modelData.iconSource.length > 0
                                        ? Theme.transparent
                                        : (rowItem.isSelected ? Theme.glassOverlayBackground : Theme.badgeBackground)
                                    border.width: rowItem.isApp && rowItem.modelData.iconSource.length > 0
                                        ? 0
                                        : Theme.borderWidth
                                    border.color: rowItem.isSelected ? Theme.accentBorder : Theme.glassBorderSubtle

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
                                        color: rowItem.isSelected ? Theme.surfaceAccent : Theme.textSecondary
                                        font.family: rowItem.isApp ? Theme.fontFamily : Theme.monoFamily
                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        font.weight: Font.DemiBold
                                    }
                                }

                                // Texto principal y descripción secundaria
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(2 * Config.uiScale)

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
                                        maximumLineCount: 1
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
                                        color: rowItem.isSelected ? Theme.textSecondary : Theme.textMuted
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                        maximumLineCount: 1
                                        elide: Text.ElideRight
                                    }
                                }

                                // Etiqueta Flatpak discreta
                                Rectangle {
                                    visible: rowItem.isApp && rowItem.modelData.isFlatpak
                                    implicitWidth: Math.round(flatpakLabel.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                                    implicitHeight: Math.round(20 * Config.uiScale)
                                    radius: Theme.radiusPill
                                    color: Theme.launcherKeycapBg
                                    border.width: Theme.borderWidth
                                    border.color: Theme.glassBorderSubtle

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

                                // Botón rápido Eliminar del portapapeles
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

                                // Botón rápido Anclar / Desanclar app
                                Rectangle {
                                    id: pinBtn
                                    visible: rowItem.isApp && (rowItem.isPinned || rowItem.isSelected || rowMouse.containsMouse || pinMouse.containsMouse)
                                    implicitWidth: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                                    implicitHeight: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                                    radius: Theme.radiusSm
                                    color: pinMouse.containsMouse
                                        ? Theme.surfaceHover
                                        : (rowItem.isPinned ? Theme.glassOverlayBackground : Theme.transparent)
                                    border.width: (pinMouse.containsMouse || rowItem.isPinned) ? Theme.borderWidth : 0
                                    border.color: rowItem.isPinned ? Theme.accentBorder : Theme.glassBorderSubtle

                                    LauncherGlyph {
                                        anchors.centerIn: parent
                                        name: "pin"
                                        filled: rowItem.isPinned
                                        size: Math.round((Theme.iconSize - 1) * Config.uiScale)
                                        strokeColor: rowItem.isPinned
                                            ? Theme.surfaceAccent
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
                            ? Math.round((Theme.launcherEmojiPreviewHeight + Theme.spacingSm) * Config.uiScale)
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
                                    ? Theme.accentSubtle
                                    : (emojiCellMouse.containsMouse ? Theme.launcherRowHoverBg : Theme.transparent)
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

                    // Vista previa inferior del emoji seleccionado
                    Rectangle {
                        visible: root.activeTab === "emojis" && root.selectedEmojiItem !== null
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: Math.round(Theme.launcherEmojiPreviewHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        color: Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: Theme.glassBorderSubtle

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            Text {
                                text: root.selectedEmojiItem ? root.selectedEmojiItem.e : ""
                                font.pixelSize: Math.round((Theme.fontSizeTitle + 4) * Config.uiScale)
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

                            Rectangle {
                                implicitHeight: Math.round(20 * Config.uiScale)
                                implicitWidth: Math.round(wlCopyBadge.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                                radius: Theme.radiusPill
                                color: Theme.launcherKeycapBg

                                Text {
                                    id: wlCopyBadge
                                    anchors.centerIn: parent
                                    text: "wl-copy"
                                    renderType: Text.NativeRendering
                                    color: Theme.textSecondary
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                }
                            }
                        }
                    }

                    // Grilla 16:9 de Fondos (solo en pestaña Fondos)
                    GridView {
                        id: wallpaperGrid
                        anchors.fill: parent
                        anchors.bottomMargin: root.selectedWallpaperItem
                            ? Math.round((Theme.launcherWallpaperPreviewHeight + Theme.spacingSm) * Config.uiScale)
                            : 0
                        visible: root.activeTab === "wallpapers"
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        cellWidth: Math.floor(Math.max(1, width) / Math.max(1, root.wallpaperColumns))
                        cellHeight: {
                            const gap = Math.round(Theme.launcherWallpaperCardSpacing * Config.uiScale);
                            const cw = Math.max(Math.round(100 * Config.uiScale), cellWidth - gap);
                            const thumbH = Math.round(cw * 9 / 16);
                            const footerH = Math.round(Theme.launcherWallpaperCardFooterHeight * Config.uiScale);
                            return thumbH + footerH + gap;
                        }
                        cacheBuffer: cellHeight * 2
                        model: root.activeTab === "wallpapers" ? root.results : []

                        delegate: Item {
                            id: wallSlot
                            required property var modelData
                            required property int index
                            readonly property bool isSelected: index === root.selectedIndex
                            readonly property bool isActive: Boolean(modelData.isActive)
                            readonly property bool isApplying: WallpaperPickerService.applying && WallpaperPickerService.applyingPath === modelData.path
                            readonly property int gap: Math.round(Theme.launcherWallpaperCardSpacing * Config.uiScale)

                            width: wallpaperGrid.cellWidth
                            height: wallpaperGrid.cellHeight

                            Rectangle {
                                id: wallCard
                                anchors.fill: parent
                                anchors.margins: Math.round(wallSlot.gap / 2)
                                radius: Theme.radiusMd
                                clip: true
                                color: Theme.glassCardBackground
                                border.width: wallSlot.isActive || wallSlot.isSelected
                                    ? Math.round(2 * Config.uiScale)
                                    : Theme.borderWidth
                                border.color: {
                                    if (wallSlot.isActive)
                                        return Theme.surfaceAccent;
                                    if (wallSlot.isSelected || wallMouse.containsMouse)
                                        return Theme.accentBorder;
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
                                            visible: wallSlot.modelData.thumbUrl.length > 0 && thumbImg.status !== Image.Error
                                            source: wallSlot.modelData.thumbUrl
                                            asynchronous: true
                                            cache: true
                                            fillMode: Image.PreserveAspectCrop
                                            sourceSize.width: Math.round(Theme.wallpaperThumbWidth * Config.uiScale)
                                            sourceSize.height: Math.round(Theme.wallpaperThumbHeight * Config.uiScale)
                                        }

                                        LauncherGlyph {
                                            anchors.centerIn: parent
                                            visible: wallSlot.modelData.thumbUrl.length === 0 || thumbImg.status === Image.Error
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
                                        implicitHeight: Math.round(Theme.launcherWallpaperCardFooterHeight * Config.uiScale)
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
                                            root.selectedIndex = wallSlot.index;
                                    }
                                    onClicked: root.activateItem(wallSlot.modelData)
                                }
                            }
                        }
                    }

                    // Vista previa inferior del fondo seleccionado
                    Rectangle {
                        visible: root.activeTab === "wallpapers" && root.selectedWallpaperItem !== null
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: Math.round(Theme.launcherWallpaperPreviewHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        color: Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: Theme.glassBorderSubtle

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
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
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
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
                                implicitHeight: Math.round(20 * Config.uiScale)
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

                    // Estado vacío contextual
                    Text {
                        anchors.centerIn: parent
                        visible: root.results.length === 0 && !(root.activeTab === "wallpapers" && WallpaperPickerService.scanning)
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
                            if (root.activeTab === "wallpapers") {
                                if (searchInput.text.length > 0)
                                    return "Sin coincidencias para esa búsqueda.";
                                if (root.wallpaperFilter === "video")
                                    return "No se encontraron videos en las carpetas de fondos.";
                                if (root.wallpaperFilter === "image")
                                    return "No se encontraron imágenes en las carpetas de fondos.";
                                return "No se encontraron fondos.";
                            }
                            return "No se encontraron aplicaciones.";
                        }
                    }
                }
            }

            // === PIE DE AYUDA DISCRETO ===
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.divider
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.round(Theme.launcherFooterHeight * Config.uiScale)
                color: Theme.launcherFooterBg

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.launcherPadding * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.launcherPadding * Config.uiScale)
                    spacing: Math.round(Theme.spacingLg * Config.uiScale)

                    Text {
                        text: (root.activeTab === "emojis" || root.activeTab === "wallpapers")
                            ? "↑↓←→ Navegar"
                            : "↑↓ Navegar"
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }

                    Text {
                        text: {
                            if (root.activeTab === "apps")
                                return "Enter Abrir";
                            if (root.activeTab === "wallpapers")
                                return "Enter Aplicar";
                            return "Enter Copiar";
                        }
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }

                    Text {
                        text: "Tab Sección"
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
}
