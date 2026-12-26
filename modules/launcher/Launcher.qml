import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"
import "emojiData.js" as EmojiData

PanelWindow {
    id: root

    property var targetScreen: null
    property bool open: false
    property real openProgress: root.open ? 1.0 : 0.0

    readonly property bool isFullscreen: Config.launcherLayout === "fullscreen"
    readonly property bool isActiveSurface: root.open || root.openProgress > 0.001

    Behavior on openProgress {
        NumberAnimation {
            duration: root.isFullscreen
                ? (root.open ? Theme.launcherFullscreenOpenAnimMs : Theme.launcherFullscreenCloseAnimMs)
                : (root.open ? Theme.animNormal : Theme.animFast)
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

    readonly property var selectedAppDetail: {
        if (!root.isFullscreen || root.activeTab !== "apps")
            return null;
        if (appGridLoader.item && appGridLoader.item.currentApp)
            return appGridLoader.item.currentApp;
        if (!root.results || root.results.length === 0)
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

    readonly property int compactCardWidth: {
        const baseW = root.activeTab === "wallpapers"
            ? Theme.launcherWallpaperWidth
            : Theme.launcherWidth;
        return Math.min(
            Math.round(baseW * Config.uiScale),
            Math.max(Math.round(320 * Config.uiScale), root.width - Math.round(Theme.barMarginHorizontal * 4 * Config.uiScale))
        );
    }

    readonly property int compactCardHeight: {
        const baseH = root.activeTab === "wallpapers"
            ? Theme.launcherWallpaperHeight
            : Theme.launcherHeight;
        return Math.min(
            Math.round(baseH * Config.uiScale),
            Math.max(Math.round(280 * Config.uiScale), root.height - Math.round(Theme.barMarginVertical * 8 * Config.uiScale))
        );
    }

    readonly property int fullscreenStageWidth: Math.min(
        Math.round(Theme.launcherFullscreenStageMaxWidth * Config.uiScale),
        Math.max(Math.round(360 * Config.uiScale), Math.round(root.width * 0.84))
    )

    readonly property int fullscreenStageHeight: Math.max(
        Math.round(340 * Config.uiScale),
        root.height - Math.round(Theme.launcherFullscreenStageMarginV * Config.uiScale) * 2
    )

    Connections {
        target: Config
        function onEnableWallpaperPickerChanged() {
            if (!Config.enableWallpaperPicker && root.activeTab === "wallpapers")
                root.switchTab("apps");
        }
        function onLauncherLayoutChanged() {
            if (root.open) {
                Qt.callLater(function() {
                    root._resetScrollPositions();
                    searchInput.forceActiveFocus();
                });
            }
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

    function _handleLayoutShortcut(event) {
        const isCtrlM = event.key === Qt.Key_M && (event.modifiers & Qt.ControlModifier) !== 0 && !event.isAutoRepeat;
        const isF11 = event.key === Qt.Key_F11 && !event.isAutoRepeat;
        if (isCtrlM || isF11) {
            root.toggleLayout();
            event.accepted = true;
            return true;
        }
        return false;
    }

    function _activeViewItem() {
        if (root.activeTab === "emojis")
            return emojiGridLoader.item;
        if (root.activeTab === "wallpapers")
            return wallpaperGridLoader.item;
        if (root.isFullscreen) {
            if (root.activeTab === "clipboard")
                return clipboardGridLoader.item;
            return appGridLoader.item;
        }
        return compactListLoader.item;
    }

    function _resetScrollPositions() {
        const view = root._activeViewItem();
        if (view && typeof view.resetScroll === "function")
            view.resetScroll();
    }

    function _resolveTab(tabName) {
        if (tabName === "clipboard" || tabName === "emojis")
            return tabName;
        if (tabName === "wallpapers" && Config.enableWallpaperPicker)
            return "wallpapers";
        return "apps";
    }

    function toggleLayout() {
        Config.toggleLauncherLayout();
        if (root.open) {
            Qt.callLater(function() {
                root._resetScrollPositions();
                searchInput.forceActiveFocus();
            });
        }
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
        Qt.callLater(function() {
            root._resetScrollPositions();
            searchInput.forceActiveFocus();
        });
    }

    function setEmojiCategory(catId) {
        root.emojiCategory = String(catId || "all");
        root.selectedIndex = 0;
        root._resetScrollPositions();
        searchInput.forceActiveFocus();
    }

    function setWallpaperFilter(filterId) {
        root.wallpaperFilter = String(filterId || "all");
        root.selectedIndex = 0;
        root._resetScrollPositions();
        searchInput.forceActiveFocus();
    }

    function navigateVertical(step) {
        const view = root._activeViewItem();
        if (!view)
            return;
        if (typeof view.moveVertical === "function")
            view.moveVertical(step);
        else if (typeof view.moveSelection === "function")
            view.moveSelection(step);
    }

    function navigateHorizontal(step) {
        const view = root._activeViewItem();
        if (view && typeof view.moveHorizontal === "function")
            view.moveHorizontal(step);
    }

    function navigatePage(dir) {
        const view = root._activeViewItem();
        if (!view)
            return;
        if (typeof view.movePage === "function")
            view.movePage(dir);
        else if (typeof view.moveSelection === "function")
            view.moveSelection(dir * 6);
    }

    function activateSelected() {
        const view = root._activeViewItem();
        if (root.isFullscreen && root.activeTab === "apps" && view && typeof view.currentItem === "function") {
            const appItem = view.currentItem();
            if (appItem) {
                root.activateItem(appItem);
                return;
            }
        }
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
    visible: root.targetScreen !== null && root.isActiveSurface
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

    // Velo de fondo clicable para cierre afuera (click-away)
    Rectangle {
        anchors.fill: parent
        color: root.isFullscreen ? Theme.launcherFullscreenBackdrop : Theme.launcherBackdrop
        opacity: root.openProgress

        Behavior on color {
            enabled: root.open && Theme.animationsEnabled
            ColorAnimation { duration: Theme.animNormal }
        }

        // Sutil halo radial superior en modo Pantalla completa (0 CPU en reposo)
        Loader {
            anchors.fill: parent
            active: root.isActiveSurface && root.isFullscreen

            sourceComponent: Canvas {
                id: haloCanvas
                renderTarget: Canvas.FramebufferObject
                readonly property color cInner: Theme.launcherFullscreenHaloColor
                readonly property color cMid: Theme.launcherFullscreenHaloMidColor
                onCInnerChanged: requestPaint()
                onCMidChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    if (width <= 0 || height <= 0)
                        return;
                    const cx = width * 0.5;
                    const cy = Math.round(height * 0.08);
                    const r = Math.max(width, height) * 0.58;
                    const grad = ctx.createRadialGradient(cx, cy, 0, cx, cy, r);
                    grad.addColorStop(0.0, haloCanvas.cInner);
                    grad.addColorStop(0.35, haloCanvas.cMid);
                    grad.addColorStop(1.0, "transparent");
                    ctx.fillStyle = grad;
                    ctx.fillRect(0, 0, width, height);
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: root.close()
        }
    }

    // Sombra/halo exterior sutil (solo en modo Compacto)
    Rectangle {
        visible: !root.isFullscreen
        x: Math.round(stage.x - Math.round(6 * Config.uiScale))
        y: Math.round(stage.y - Math.round(4 * Config.uiScale))
        width: Math.round(stage.width + Math.round(12 * Config.uiScale))
        height: Math.round(stage.height + Math.round(12 * Config.uiScale))
        radius: Math.round(Theme.radiusLg + Math.round(4 * Config.uiScale))
        color: Theme.launcherShadowRing
        opacity: root.openProgress * 0.55
        scale: stage.scale
        transform: Translate {
            y: (Theme.animationsEnabled && !root.isFullscreen)
                ? Math.round((1.0 - root.openProgress) * -Theme.animSlideOffset * Config.uiScale)
                : 0
        }
    }

    // Escenario principal único (Compacto flotante o Pantalla completa centrado)
    Rectangle {
        id: stage
        width: root.isFullscreen ? root.fullscreenStageWidth : root.compactCardWidth
        height: root.isFullscreen ? root.fullscreenStageHeight : root.compactCardHeight
        anchors.horizontalCenter: parent.horizontalCenter
        y: {
            if (root.isFullscreen)
                return Math.round((root.height - height) / 2);
            const preferred = Math.round(Theme.launcherTopOffset * Config.uiScale);
            const maxY = Math.max(
                Math.round(Theme.spacingLg * Config.uiScale),
                root.height - height - Math.round(Theme.spacingLg * Config.uiScale)
            );
            return Math.min(preferred, maxY);
        }
        radius: root.isFullscreen ? 0 : Theme.radiusLg
        color: root.isFullscreen ? Theme.transparent : Theme.launcherSurfaceBg
        border.width: root.isFullscreen ? 0 : Theme.borderWidth
        border.color: root.isFullscreen ? Theme.transparent : Theme.glassBorderStrong
        clip: !root.isFullscreen
        opacity: root.openProgress
        scale: Theme.animationsEnabled ? (0.97 + 0.03 * root.openProgress) : 1.0
        transform: Translate {
            y: (Theme.animationsEnabled && !root.isFullscreen)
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

        // En modo Compacto, absorbe clics dentro de la tarjeta para evitar click-away accidental
        MouseArea {
            anchors.fill: parent
            enabled: !root.isFullscreen
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        Keys.onEscapePressed: function(event) {
            root.close();
            event.accepted = true;
        }
        Keys.onPressed: function(event) {
            if (root._handleLayoutShortcut(event))
                return;
            root._handleMetaKeyPress(event);
        }
        Keys.onReleased: function(event) {
            root._handleMetaKeyRelease(event);
        }

        // Brillo interior superior sutil (solo en modo Compacto)
        Rectangle {
            visible: !root.isFullscreen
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
                Layout.leftMargin: root.isFullscreen ? 0 : Math.round(Theme.launcherPadding * Config.uiScale)
                Layout.rightMargin: root.isFullscreen ? 0 : Math.round(Theme.launcherPadding * Config.uiScale)
                Layout.topMargin: root.isFullscreen ? 0 : Math.round(Theme.launcherPadding * Config.uiScale)
                Layout.bottomMargin: root.isFullscreen
                    ? Math.round(Theme.spacingLg * Config.uiScale)
                    : Math.round(Theme.spacingMd * Config.uiScale)
                spacing: root.isFullscreen
                    ? Math.round(Theme.spacingMd * Config.uiScale)
                    : Math.round(Theme.spacingMd * Config.uiScale)

                // Fila 1: Campo de búsqueda protagonista (+ botones Compacto/Expandir y Cerrar en modo Compacto)
                Item {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(
                        (root.isFullscreen ? Theme.launcherFullscreenSearchHeight : Theme.launcherSearchHeight) * Config.uiScale
                    )

                    RowLayout {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: root.isFullscreen
                            ? Math.min(Math.round(Theme.launcherFullscreenSearchWidth * Config.uiScale), parent.width)
                            : parent.width
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        // Barra de búsqueda
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: root.isFullscreen ? Theme.radiusLg : Theme.radiusMd
                            color: root.isFullscreen ? Theme.launcherFullscreenSearchBg : Theme.launcherSearchBg
                            border.width: Theme.borderWidth
                            border.color: searchInput.activeFocus ? Theme.accentBorder : Theme.glassBorderSubtle

                            Behavior on border.color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            // Absorbe clics en fullscreen sobre la caja de búsqueda
                            MouseArea {
                                anchors.fill: parent
                                onClicked: searchInput.forceActiveFocus()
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
                                anchors.leftMargin: Math.round((root.isFullscreen ? Theme.spacingLg + 4 : Theme.spacingLg) * Config.uiScale)
                                anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                                LauncherGlyph {
                                    name: "search"
                                    size: Math.round((root.isFullscreen ? Theme.iconSize + 4 : Theme.iconSize + 2) * Config.uiScale)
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
                                        font.pixelSize: Math.round(
                                            (root.isFullscreen ? Theme.launcherFullscreenSearchFontSize : Theme.fontSizeLg) * Config.uiScale
                                        )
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
                                            root.navigateVertical(-1);
                                            event.accepted = true;
                                        }
                                        Keys.onDownPressed: function(event) {
                                            root.navigateVertical(1);
                                            event.accepted = true;
                                        }
                                        Keys.onLeftPressed: function(event) {
                                            const gridMode = root.isFullscreen || root.activeTab === "emojis" || root.activeTab === "wallpapers";
                                            if (gridMode && searchInput.text.length === 0) {
                                                root.navigateHorizontal(-1);
                                                event.accepted = true;
                                            }
                                        }
                                        Keys.onRightPressed: function(event) {
                                            const gridMode = root.isFullscreen || root.activeTab === "emojis" || root.activeTab === "wallpapers";
                                            if (gridMode && searchInput.text.length === 0) {
                                                root.navigateHorizontal(1);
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
                                            if (root._handleLayoutShortcut(event))
                                                return;
                                            if (root._handleMetaKeyPress(event))
                                                return;
                                            if (event.key === Qt.Key_PageDown) {
                                                root.navigatePage(1);
                                                event.accepted = true;
                                            } else if (event.key === Qt.Key_PageUp) {
                                                root.navigatePage(-1);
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
                                        font.pixelSize: Math.round(
                                            (root.isFullscreen ? Theme.launcherFullscreenSearchFontSize : Theme.fontSizeLg) * Config.uiScale
                                        )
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
                                    implicitHeight: Math.round((root.isFullscreen ? 24 : 22) * Config.uiScale)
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

                        // Botón alternar Compacto / Pantalla completa (en fila de búsqueda en modo Compacto)
                        Rectangle {
                            visible: !root.isFullscreen
                            implicitWidth: Math.round(Theme.launcherSearchHeight * Config.uiScale)
                            implicitHeight: Math.round(Theme.launcherSearchHeight * Config.uiScale)
                            radius: Theme.radiusMd
                            color: expandBtnMouse.containsMouse ? Theme.launcherRowHoverBg : Theme.transparent
                            border.width: Theme.borderWidth
                            border.color: expandBtnMouse.containsMouse ? Theme.glassBorderSubtle : Theme.transparent

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            LauncherGlyph {
                                anchors.centerIn: parent
                                name: "expand"
                                size: Math.round((Theme.iconSize - 1) * Config.uiScale)
                                strokeColor: expandBtnMouse.containsMouse ? Theme.surfaceAccent : Theme.textMuted
                            }

                            MouseArea {
                                id: expandBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleLayout()
                            }
                        }

                        // Botón × para cerrar ventana (solo en modo Compacto)
                        Rectangle {
                            visible: !root.isFullscreen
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
                }

                // Fila 2: Selector segmentado simétrico (4 pestañas equilibradas) + botón volver a Compacto en Fullscreen
                Item {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(
                        (root.isFullscreen ? Theme.launcherFullscreenTabTrackHeight : Theme.launcherTabTrackHeight) * Config.uiScale
                    )

                    RowLayout {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: root.isFullscreen
                            ? Math.min(Math.round(Theme.launcherFullscreenTabTrackWidth * Config.uiScale), parent.width)
                            : parent.width
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        // Pista segmentada repartida de forma equitativa
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: Theme.radiusPill
                            color: Theme.launcherTabTrackBg
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            MouseArea {
                                anchors.fill: parent
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: Math.round(Theme.settingsSegmentPadding * Config.uiScale)
                                spacing: Math.round(2 * Config.uiScale)

                                Repeater {
                                    model: root._tabItems

                                    Rectangle {
                                        id: tabBtn
                                        required property var modelData
                                        readonly property bool isActive: root.activeTab === modelData.id

                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 0
                                        Layout.fillHeight: true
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
                                                elide: Text.ElideRight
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

                        // Botón volver a modo Compacto (visible solo en Pantalla completa, junto a las pestañas)
                        Rectangle {
                            visible: root.isFullscreen
                            implicitWidth: Math.round(Theme.launcherFullscreenTabTrackHeight * Config.uiScale)
                            Layout.fillHeight: true
                            radius: Theme.radiusPill
                            color: collapseBtnMouse.containsMouse ? Theme.launcherFullscreenTileHoverBg : Theme.launcherTabTrackBg
                            border.width: Theme.borderWidth
                            border.color: collapseBtnMouse.containsMouse ? Theme.accentBorder : Theme.glassBorderSubtle

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            LauncherGlyph {
                                anchors.centerIn: parent
                                name: "collapse"
                                size: Math.round((Theme.iconSize - 1) * Config.uiScale)
                                strokeColor: collapseBtnMouse.containsMouse ? Theme.surfaceAccent : Theme.textSecondary
                            }

                            MouseArea {
                                id: collapseBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.toggleLayout()
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: !root.isFullscreen
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.divider
            }

            // === ÁREA DE CONTENIDO ===
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: root.isFullscreen ? 0 : Math.round(Theme.launcherPadding * Config.uiScale)
                Layout.rightMargin: root.isFullscreen ? 0 : Math.round(Theme.launcherPadding * Config.uiScale)
                Layout.topMargin: root.isFullscreen ? 0 : Math.round(Theme.spacingMd * Config.uiScale)
                Layout.bottomMargin: root.isFullscreen
                    ? Math.round(Theme.spacingMd * Config.uiScale)
                    : Math.round(Theme.spacingMd * Config.uiScale)
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                // Sub-barra contextual de Portapapeles (mantiene la fila de pestañas 100% simétrica)
                RowLayout {
                    visible: root.activeTab === "clipboard" && ClipboardService.count > 0
                    Layout.fillWidth: true
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Text {
                        text: ClipboardService.count === 1
                            ? "1 elemento guardado"
                            : `${ClipboardService.count} elementos guardados`
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitHeight: Math.round(Theme.launcherEmojiCategoryHeight * Config.uiScale)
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
                }

                // Categorías de emojis (centradas en modo Pantalla completa)
                Item {
                    visible: root.activeTab === "emojis" && searchInput.text.length === 0
                    Layout.fillWidth: true
                    implicitHeight: Math.round(Theme.launcherEmojiCategoryHeight * Config.uiScale)

                    Flickable {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        x: root.isFullscreen ? Math.round((parent.width - width) / 2) : 0
                        width: root.isFullscreen ? Math.min(emojiCatRow.implicitWidth, parent.width) : parent.width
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
                }

                // Filtros compactos de Fondos (Todos / Videos / Imágenes) + Reescanear
                Item {
                    visible: root.activeTab === "wallpapers"
                    Layout.fillWidth: true
                    implicitHeight: Math.round(Theme.launcherEmojiCategoryHeight * Config.uiScale) + Math.round(Theme.settingsSegmentPadding * 2 * Config.uiScale)

                    RowLayout {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        x: root.isFullscreen ? Math.round((parent.width - width) / 2) : 0
                        width: root.isFullscreen ? Math.min(implicitWidth, parent.width) : parent.width
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        Rectangle {
                            Layout.fillHeight: true
                            implicitWidth: Math.round(wpFilterRow.implicitWidth + Math.round(Theme.settingsSegmentPadding * 2 * Config.uiScale))
                            radius: Theme.radiusPill
                            color: Theme.launcherTabTrackBg
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            MouseArea {
                                anchors.fill: parent
                            }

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
                                            color: wpFilterBtn.isActive
                                                ? Theme.textInverse
                                                : (wpFilterMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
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

                        Item {
                            visible: !root.isFullscreen
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: !root.isFullscreen && WallpaperPickerService.scannedDirs.length > 0
                            Layout.maximumWidth: Math.round(stage.width * 0.34)
                            text: WallpaperPickerService.scannedDirs.join(" · ")
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.monoFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            elide: Text.ElideMiddle
                        }

                        // Botón discreto Reescanear
                        Rectangle {
                            Layout.fillHeight: true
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

                // Contenedor de vistas modulares (solo la vista activa se carga en el scene graph)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // 1) Compacto: Lista Apps y Portapapeles
                    Loader {
                        id: compactListLoader
                        anchors.fill: parent
                        active: root.isActiveSurface && !root.isFullscreen && (root.activeTab === "apps" || root.activeTab === "clipboard")

                        sourceComponent: LauncherCompactList {
                            model: (!root.isFullscreen && (root.activeTab === "apps" || root.activeTab === "clipboard")) ? root.results : []
                            activeTab: root.activeTab
                            selectedIndex: root.selectedIndex
                            onIndexHovered: function(idx) { root.selectedIndex = idx; }
                            onItemActivated: function(item) { root.activateItem(item); }
                            onPinToggled: function(appId) { Config.togglePinApp(appId); }
                            onClipboardRemoved: function(clipIdx) { ClipboardService.removeItem(clipIdx); }
                            onFocusSearchRequested: searchInput.forceActiveFocus()
                        }
                    }

                    // 2) Pantalla completa: Grilla de Apps + Fijadas
                    Loader {
                        id: appGridLoader
                        anchors.fill: parent
                        active: root.isActiveSurface && root.isFullscreen && root.activeTab === "apps"

                        sourceComponent: LauncherAppGrid {
                            model: (root.isFullscreen && root.activeTab === "apps") ? root.results : []
                            searchQuery: searchInput.text
                            selectedIndex: root.selectedIndex
                            onIndexHovered: function(idx) { root.selectedIndex = idx; }
                            onItemActivated: function(item) { root.activateItem(item); }
                            onPinToggled: function(appId) { Config.togglePinApp(appId); }
                            onFocusSearchRequested: searchInput.forceActiveFocus()
                        }
                    }

                    // 3) Pantalla completa: Grilla 2 columnas de Portapapeles
                    Loader {
                        id: clipboardGridLoader
                        anchors.fill: parent
                        active: root.isActiveSurface && root.isFullscreen && root.activeTab === "clipboard"

                        sourceComponent: LauncherClipboardGrid {
                            model: (root.isFullscreen && root.activeTab === "clipboard") ? root.results : []
                            selectedIndex: root.selectedIndex
                            onIndexHovered: function(idx) { root.selectedIndex = idx; }
                            onItemActivated: function(item) { root.activateItem(item); }
                            onClipboardRemoved: function(clipIdx) { ClipboardService.removeItem(clipIdx); }
                            onFocusSearchRequested: searchInput.forceActiveFocus()
                        }
                    }

                    // 4) Emojis (Compacto o Pantalla completa)
                    Loader {
                        id: emojiGridLoader
                        anchors.fill: parent
                        active: root.isActiveSurface && root.activeTab === "emojis"

                        sourceComponent: LauncherEmojiGrid {
                            model: root.activeTab === "emojis" ? root.results : []
                            selectedIndex: root.selectedIndex
                            fullscreen: root.isFullscreen
                            onIndexHovered: function(idx) { root.selectedIndex = idx; }
                            onItemActivated: function(item) { root.activateItem(item); }
                        }
                    }

                    // 5) Fondos 16:9 (Compacto 3 col / Pantalla completa 4 col)
                    Loader {
                        id: wallpaperGridLoader
                        anchors.fill: parent
                        active: root.isActiveSurface && root.activeTab === "wallpapers"

                        sourceComponent: LauncherWallpaperGrid {
                            model: root.activeTab === "wallpapers" ? root.results : []
                            selectedIndex: root.selectedIndex
                            fullscreen: root.isFullscreen
                            onIndexHovered: function(idx) { root.selectedIndex = idx; }
                            onItemActivated: function(item) { root.activateItem(item); }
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
                        font.pixelSize: Math.round((root.isFullscreen ? Theme.fontSizeLg : Theme.fontSizeMd) * Config.uiScale)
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

            // === BARRA INFERIOR DE DETALLES (Pantalla completa → Apps) ===
            Rectangle {
                visible: root.isFullscreen && root.activeTab === "apps"
                Layout.fillWidth: true
                implicitHeight: Math.round(Theme.launcherFullscreenDetailBarHeight * Config.uiScale)
                radius: Theme.radiusLg
                color: Theme.launcherFullscreenDetailBarBg
                border.width: Theme.borderWidth
                border.color: Theme.glassBorderSubtle

                // Barra inferior de detalles: absorbe clics
                MouseArea {
                    anchors.fill: parent
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.spacingLg * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.spacingLg * Config.uiScale)
                    spacing: Math.round(Theme.spacingMd * Config.uiScale)

                    // Aviso discreto si aplica
                    RowLayout {
                        visible: root.activeNotice.length > 0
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

                    // Descripción de la app seleccionada
                    Text {
                        visible: root.activeNotice.length === 0 && root.selectedAppDetail !== null
                        Layout.fillWidth: true
                        text: {
                            const app = root.selectedAppDetail;
                            if (!app)
                                return "";
                            return app.subtitle && app.subtitle.length > 0
                                ? `${app.name} — ${app.subtitle}`
                                : app.name;
                        }
                        renderType: Text.NativeRendering
                        color: Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        elide: Text.ElideRight
                    }

                    Item {
                        visible: root.selectedAppDetail === null && root.activeNotice.length === 0
                        Layout.fillWidth: true
                    }

                    // Badge categoría
                    Rectangle {
                        visible: root.selectedAppDetail !== null && Boolean(root.selectedAppDetail.primaryCategory)
                        implicitHeight: Math.round(22 * Config.uiScale)
                        implicitWidth: Math.round(detailCatLabel.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                        radius: Theme.radiusPill
                        color: Theme.launcherBadgeBg
                        border.width: Theme.borderWidth
                        border.color: Theme.glassBorderSubtle

                        Text {
                            id: detailCatLabel
                            anchors.centerIn: parent
                            text: root.selectedAppDetail && root.selectedAppDetail.primaryCategory
                                ? root.selectedAppDetail.primaryCategory
                                : ""
                            renderType: Text.NativeRendering
                            color: Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        }
                    }

                    // Badge Flatpak
                    Rectangle {
                        visible: root.selectedAppDetail !== null && Boolean(root.selectedAppDetail.isFlatpak)
                        implicitHeight: Math.round(22 * Config.uiScale)
                        implicitWidth: Math.round(detailFlatpakLabel.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                        radius: Theme.radiusPill
                        color: Theme.accentSubtle
                        border.width: Theme.borderWidth
                        border.color: Theme.accentBorder

                        Text {
                            id: detailFlatpakLabel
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
                        implicitWidth: Theme.borderWidth
                        implicitHeight: Math.round(16 * Config.uiScale)
                        color: Theme.launcherFullscreenSeparator
                    }

                    Text {
                        text: "↑↓←→ Navegar · Clic der. Fijar · Ctrl+M Compacto · Esc Cerrar"
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }
                }
            }

            // === PIE DE AYUDA DISCRETO (Compacto y resto de pestañas en Pantalla completa) ===
            Rectangle {
                visible: !root.isFullscreen
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.divider
            }

            Rectangle {
                visible: !(root.isFullscreen && root.activeTab === "apps")
                Layout.fillWidth: true
                implicitHeight: Math.round(Theme.launcherFooterHeight * Config.uiScale)
                radius: root.isFullscreen ? Theme.radiusLg : 0
                color: root.isFullscreen ? Theme.launcherFullscreenDetailBarBg : Theme.launcherFooterBg
                border.width: root.isFullscreen ? Theme.borderWidth : 0
                border.color: root.isFullscreen ? Theme.glassBorderSubtle : Theme.transparent

                // Pie de ayuda: absorbe clics
                MouseArea {
                    anchors.fill: parent
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.launcherPadding * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.launcherPadding * Config.uiScale)
                    spacing: Math.round(Theme.spacingLg * Config.uiScale)

                    Text {
                        text: (root.isFullscreen || root.activeTab === "emojis" || root.activeTab === "wallpapers")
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
                        text: root.isFullscreen ? "Ctrl+M Compacto" : "Ctrl+M Expandir"
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }

                    Item { Layout.fillWidth: true }

                    // Aviso discreto inline (emoji copiado / fondo aplicado)
                    Rectangle {
                        visible: root.activeNotice.length > 0
                        implicitHeight: Math.round(22 * Config.uiScale)
                        implicitWidth: Math.round(footerNoticeRow.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                        radius: Theme.radiusPill
                        color: Theme.accentSubtle
                        border.width: Theme.borderWidth
                        border.color: Theme.accentBorder

                        RowLayout {
                            id: footerNoticeRow
                            anchors.centerIn: parent
                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                            LauncherGlyph {
                                name: "check"
                                size: Math.round(10 * Config.uiScale)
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

                    Text {
                        visible: root.activeNotice.length === 0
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
