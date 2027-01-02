pragma ComponentBehavior: Bound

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
    property var barWindow: null
    property bool open: false
    property real openProgress: root.open ? 1.0 : 0.0

    // Estado explícito de animación estilo Windows 11 para modo "kde"
    property real kdeSlideProgress: 0.0
    property real kdeOpacityProgress: 0.0
    property bool _kdeClosing: false
    property bool _kdeWaitingFirstFrame: false

    readonly property bool isGridLayout: Config.launcherLayout === "grid"
    readonly property bool isKdeStyle: Config.launcherStyle === "kde"
    readonly property bool isActiveSurface: root.isKdeStyle
        ? (root.open || root._kdeWaitingFirstFrame || root._kdeClosing || root.kdeSlideProgress > 0.001 || root.kdeOpacityProgress > 0.001)
        : (root.open || root.openProgress > 0.001)
    readonly property bool isAppsGridActive: !root.isKdeStyle && root.activeTab === "apps" && root.isGridLayout
    readonly property bool isAppsListActive: !root.isKdeStyle && root.activeTab === "apps" && !root.isGridLayout
    readonly property bool isKdeAppsActive: root.isKdeStyle && root.activeTab === "apps"

    readonly property real visualOpacity: root.isKdeStyle ? root.kdeOpacityProgress : root.openProgress
    readonly property real visualScale: Theme.animationsEnabled
        ? (root.isKdeStyle
            ? (Theme.launcherKdeStartScale + (1.0 - Theme.launcherKdeStartScale) * root.kdeSlideProgress)
            : (0.975 + 0.025 * root.openProgress))
        : 1.0
    readonly property int kdeSlideDistance: Math.round(root.kdeCardHeight * Theme.launcherKdeSlideRatio)
    readonly property int stageSlideY: Theme.animationsEnabled
        ? (root.isKdeStyle
            ? Math.round((1.0 - root.kdeSlideProgress) * root.kdeSlideDistance)
            : Math.round((1.0 - root.openProgress) * Theme.animSlideOffset * Config.uiScale))
        : 0

    Behavior on openProgress {
        enabled: !root.isKdeStyle
        NumberAnimation {
            duration: root.open ? Theme.launcherOpenAnimMs : Theme.launcherCloseAnimMs
            easing.type: Easing.OutCubic
        }
    }

    // "apps" | "emojis" | "clipboard" | "wallpapers"
    property string activeTab: "apps"
    property string activeCategory: "all"
    // Solo usado en launcherStyle === "kde": "all" | "pinned" | "recent"
    property string kdeSection: "all"
    property bool showHiddenApps: false
    property string emojiCategory: "all"
    property string wallpaperFilter: "all"
    property string copiedEmojiNotice: ""
    property string wallpaperNotice: ""
    property int selectedIndex: 0
    property bool confirmClearClipboard: false
    property string pendingPowerAction: ""
    property string hoveredPowerLabel: ""

    // Menú contextual de clic derecho sobre apps
    property bool contextMenuOpen: false
    property var contextMenuApp: null
    property real contextMenuX: 0
    property real contextMenuY: 0

    // Tooltip discreto para el rail de categorías
    property string hoveredCategoryLabel: ""
    property real hoveredCategoryY: 0

    // Antirrebote de tecla Meta
    property double _openedAtMs: 0
    property double _lastMetaCloseMs: 0
    property bool _metaOnlyPressed: false
    readonly property int _metaGraceMs: 180
    readonly property int _metaCloseCooldownMs: 350

    readonly property var _alphabet: [
        "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M",
        "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"
    ]

    readonly property var _tabOrder: Config.enableWallpaperPicker
        ? ["apps", "emojis", "clipboard", "wallpapers"]
        : ["apps", "emojis", "clipboard"]

    readonly property var _tabItems: {
        const base = [
            { id: "apps", label: "Apps", icon: "apps" },
            { id: "emojis", label: "Emojis", icon: "emoji" },
            { id: "clipboard", label: "Portapapeles", icon: "clipboard" }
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

    readonly property var _kdeSections: [
        { id: "all", label: "Aplicaciones" },
        { id: "pinned", label: "Fijadas" },
        { id: "recent", label: "Recientes" }
    ]

    readonly property var _kdeSectionApps: {
        const _hiddenDep = Config.hiddenApps;
        const _pinnedDep = Config.pinnedApps;
        const _recentDep = Config.recentApps;
        void _hiddenDep;
        void _pinnedDep;
        void _recentDep;
        if (!root.isKdeStyle || root.activeTab !== "apps")
            return [];
        const ids = root.kdeSection === "pinned"
            ? (Config.pinnedApps || [])
            : (root.kdeSection === "recent" ? (Config.recentApps || []) : []);
        const out = [];
        for (let i = 0; i < ids.length; i++) {
            const found = AppsService.findById(ids[i]);
            if (found && (root.showHiddenApps || !Config.isHiddenApp(found.id)))
                out.push(found);
        }
        return out;
    }

    readonly property var results: {
        const q = searchInput ? searchInput.text : "";
        if (root.activeTab === "clipboard")
            return ClipboardService.filter(q);
        if (root.activeTab === "emojis")
            return EmojiData.filter(q, root.emojiCategory, Config.recentEmojis);
        if (root.activeTab === "wallpapers")
            return WallpaperPickerService.filter(root.wallpaperFilter, q);
        // Dependencia reactiva explícita de hiddenApps
        const _hiddenDep = Config.hiddenApps;
        void _hiddenDep;
        if (root.isKdeStyle && q.length === 0 && (root.kdeSection === "pinned" || root.kdeSection === "recent"))
            return root._kdeSectionApps;
        return AppsService.filter(
            q,
            (root.isKdeStyle && q.length > 0) ? "all" : root.activeCategory,
            root.showHiddenApps
        );
    }

    readonly property string activeNotice: {
        if (root.copiedEmojiNotice.length > 0)
            return root.copiedEmojiNotice;
        if (root.wallpaperNotice.length > 0)
            return root.wallpaperNotice;
        return "";
    }

    readonly property bool showCategoryRail: !root.isKdeStyle && root.activeTab === "apps"
    readonly property bool showAlphaRail: !root.isKdeStyle
        && root.activeTab === "apps"
        && root.isGridLayout
        && (!searchInput || searchInput.text.length === 0)
        && root.results.length > 0

    readonly property int cardWidth: Math.min(
        Math.round(Theme.launcherCardWidth * Config.uiScale),
        Math.max(Math.round(360 * Config.uiScale), root.width - Math.round(Theme.spacingLg * 2 * Config.uiScale))
    )

    readonly property int cardHeight: Math.min(
        Math.round(Theme.launcherCardHeight * Config.uiScale),
        Math.max(Math.round(340 * Config.uiScale), root.height - Math.round(Theme.spacingLg * 2 * Config.uiScale))
    )

    readonly property int _barBottomOffset: (Config.barPosition === "bottom" && root.barWindow)
        ? root.barWindow.popupEdgeOffset
        : (Config.barPosition === "bottom" ? Math.round(Theme.barHeight * Config.uiScale) : 0)
    readonly property int _barTopOffset: (Config.barPosition !== "bottom" && root.barWindow)
        ? root.barWindow.popupEdgeOffset
        : (Config.barPosition !== "bottom" ? Math.round(Theme.barHeight * Config.uiScale) : 0)
    readonly property int _dockBottomFootprint: (Config.enableDock && Config.dockPosition === "bottom" && !Config.dockAutoHide)
        ? Math.round((Config.dockBottomOffset + Theme.dockButtonSize + Theme.dockPadding * 2) * Config.uiScale)
        : 0
    readonly property int _dockLeftFootprint: (Config.enableDock && Config.dockPosition === "left" && !Config.dockAutoHide)
        ? Math.round((Theme.dockMarginSide + Theme.dockButtonSize + Theme.dockPadding * 2) * Config.uiScale)
        : 0
    readonly property int _kdeBarDockBottom: Math.max(root._barBottomOffset, root._dockBottomFootprint)
    readonly property int _kdeGapBottom: Math.round(Theme.launcherKdeMarginBottom * Config.uiScale)
    readonly property int _kdeShadowPad: Math.round(Theme.launcherKdeShadowPad * Config.uiScale)
    readonly property int kdeMarginLeft: Math.round(Theme.launcherKdeMarginLeft * Config.uiScale) + root._dockLeftFootprint
    readonly property int kdeMarginBottom: root._kdeBarDockBottom + root._kdeGapBottom
    readonly property int kdeMarginTop: root._barTopOffset + root._kdeGapBottom

    readonly property int kdeCardWidth: Math.min(
        Math.round(Theme.launcherKdeWidth * Config.uiScale),
        Math.max(
            Math.round(Theme.launcherKdeMinWidth * Config.uiScale),
            root.width - root.kdeMarginLeft - Math.round(Theme.launcherKdeMarginLeft * Config.uiScale)
        )
    )

    readonly property int kdeCardHeight: Math.min(
        Math.round(Theme.launcherKdeHeight * Config.uiScale),
        Math.max(
            Math.round(Theme.launcherKdeMinHeight * Config.uiScale),
            root.height - root.kdeMarginBottom - root.kdeMarginTop
        )
    )

    readonly property var _availableLetters: {
        const view = appGridLoader.item as LauncherAppGrid;
        if (root.showAlphaRail && view && view.availableLetters)
            return view.availableLetters;
        return ({});
    }

    readonly property string _activeLetter: {
        const view = appGridLoader.item as LauncherAppGrid;
        if (root.showAlphaRail && view && view.activeLetter)
            return String(view.activeLetter);
        return "";
    }

    Connections {
        target: Config
        function onEnableWallpaperPickerChanged() {
            if (!Config.enableWallpaperPicker && root.activeTab === "wallpapers")
                root.switchTab("apps");
        }
        function onLauncherLayoutChanged() {
            root.closeContextMenu();
            if (root.open) {
                Qt.callLater(function() {
                    root._resetScrollPositions();
                    searchInput.forceActiveFocus();
                });
            }
        }
        function onLauncherStyleChanged() {
            root.closeContextMenu();
            root.hoveredCategoryLabel = "";
            root.hoveredPowerLabel = "";
            root.pendingPowerAction = "";
            root.selectedIndex = 0;
            root._syncKdeAnimToOpenState();
            if (root.open) {
                Qt.callLater(function() {
                    root._resetScrollPositions();
                    searchInput.forceActiveFocus();
                });
            }
        }
        function onHiddenAppsChanged() {
            if ((Config.hiddenApps || []).length === 0 && root.showHiddenApps)
                root.showHiddenApps = false;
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

    // Espera 1 frame tras mapear PanelWindow en Wayland para que el inicio 0 → 1 siempre se anime
    Timer {
        id: kdeStartAnimTimer
        interval: Math.max(1, Theme.launcherKdeOpenDelayMs)
        repeat: false
        onTriggered: {
            if (!root._kdeWaitingFirstFrame || !root.open || !root.isKdeStyle) {
                root._kdeWaitingFirstFrame = false;
                return;
            }
            root._kdeWaitingFirstFrame = false;
            if (!Theme.animationsEnabled) {
                root.kdeSlideProgress = 1.0;
                root.kdeOpacityProgress = 1.0;
                return;
            }
            root._startKdeOpenAnim();
        }
    }

    ParallelAnimation {
        id: kdeOpenAnim

        NumberAnimation {
            id: kdeOpenSlideAnim
            target: root
            property: "kdeSlideProgress"
            to: 1.0
            easing.type: Easing.OutQuint
        }

        NumberAnimation {
            id: kdeOpenOpacityAnim
            target: root
            property: "kdeOpacityProgress"
            to: 1.0
            easing.type: Easing.OutCubic
        }
    }

    ParallelAnimation {
        id: kdeCloseAnim

        NumberAnimation {
            id: kdeCloseSlideAnim
            target: root
            property: "kdeSlideProgress"
            to: 0.0
            easing.type: Easing.InCubic
        }

        NumberAnimation {
            id: kdeCloseOpacityAnim
            target: root
            property: "kdeOpacityProgress"
            to: 0.0
            easing.type: Easing.InQuad
        }

        onFinished: {
            if (root._kdeClosing && !root.open) {
                root.kdeSlideProgress = 0.0;
                root.kdeOpacityProgress = 0.0;
                root._kdeClosing = false;
            }
        }
    }

    function _syncKdeAnimToOpenState() {
        kdeStartAnimTimer.stop();
        kdeOpenAnim.stop();
        kdeCloseAnim.stop();
        root._kdeWaitingFirstFrame = false;
        root._kdeClosing = false;
        root.kdeSlideProgress = root.open ? 1.0 : 0.0;
        root.kdeOpacityProgress = root.open ? 1.0 : 0.0;
    }

    function _startKdeOpenAnim() {
        kdeCloseAnim.stop();
        kdeOpenAnim.stop();
        const slideRemain = Math.max(0.0, 1.0 - root.kdeSlideProgress);
        const opacityRemain = Math.max(0.0, 1.0 - root.kdeOpacityProgress);
        if (slideRemain <= 0.001 && opacityRemain <= 0.001) {
            root.kdeSlideProgress = 1.0;
            root.kdeOpacityProgress = 1.0;
            return;
        }
        kdeOpenSlideAnim.from = root.kdeSlideProgress;
        kdeOpenSlideAnim.to = 1.0;
        kdeOpenSlideAnim.duration = Math.max(1, Math.round(Theme.launcherKdeOpenSlideMs * slideRemain));
        kdeOpenOpacityAnim.from = root.kdeOpacityProgress;
        kdeOpenOpacityAnim.to = 1.0;
        kdeOpenOpacityAnim.duration = Math.max(1, Math.round(Theme.launcherKdeOpenOpacityMs * opacityRemain));
        kdeOpenAnim.start();
    }

    function _beginKdeOpen() {
        const wasVisible = root._kdeClosing || root.kdeSlideProgress > 0.001 || root.kdeOpacityProgress > 0.001;
        kdeCloseAnim.stop();
        root._kdeClosing = false;

        if (!Theme.animationsEnabled) {
            kdeStartAnimTimer.stop();
            kdeOpenAnim.stop();
            root._kdeWaitingFirstFrame = false;
            root.kdeSlideProgress = 1.0;
            root.kdeOpacityProgress = 1.0;
            root.open = true;
            return;
        }

        if (wasVisible && root.visible) {
            // Reversión inmediata si se reabre a mitad del cierre (sin parpadeo ni espera)
            kdeStartAnimTimer.stop();
            root._kdeWaitingFirstFrame = false;
            root.open = true;
            root._startKdeOpenAnim();
            return;
        }

        // Superficie recién mapeada en Wayland: arrancar en 0 y animar en el siguiente frame
        kdeOpenAnim.stop();
        root.kdeSlideProgress = 0.0;
        root.kdeOpacityProgress = 0.0;
        root._kdeWaitingFirstFrame = true;
        root.open = true;
        kdeStartAnimTimer.restart();
    }

    function _beginKdeClose() {
        kdeStartAnimTimer.stop();
        kdeOpenAnim.stop();

        if (!Theme.animationsEnabled) {
            kdeCloseAnim.stop();
            root._kdeWaitingFirstFrame = false;
            root._kdeClosing = false;
            root.kdeSlideProgress = 0.0;
            root.kdeOpacityProgress = 0.0;
            root.open = false;
            return;
        }

        if (!root.open && root._kdeClosing)
            return;

        if (root._kdeWaitingFirstFrame && root.kdeSlideProgress <= 0.001 && root.kdeOpacityProgress <= 0.001) {
            kdeCloseAnim.stop();
            root._kdeWaitingFirstFrame = false;
            root._kdeClosing = false;
            root.open = false;
            return;
        }

        root._kdeWaitingFirstFrame = false;
        root.open = false;

        if (root.kdeSlideProgress <= 0.001 && root.kdeOpacityProgress <= 0.001) {
            kdeCloseAnim.stop();
            root._kdeClosing = false;
            root.kdeSlideProgress = 0.0;
            root.kdeOpacityProgress = 0.0;
            return;
        }

        root._kdeClosing = true;
        kdeCloseAnim.stop();
        kdeCloseSlideAnim.from = root.kdeSlideProgress;
        kdeCloseSlideAnim.to = 0.0;
        kdeCloseSlideAnim.duration = Math.max(1, Math.round(Theme.launcherKdeCloseAnimMs * root.kdeSlideProgress));
        kdeCloseOpacityAnim.from = root.kdeOpacityProgress;
        kdeCloseOpacityAnim.to = 0.0;
        kdeCloseOpacityAnim.duration = Math.max(1, Math.round(Theme.launcherKdeCloseOpacityMs * root.kdeOpacityProgress));
        kdeCloseAnim.start();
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

    function _activeViewItem() {
        if (root.activeTab === "emojis")
            return emojiGridLoader.item;
        if (root.activeTab === "clipboard")
            return clipboardGridLoader.item;
        if (root.activeTab === "wallpapers")
            return wallpaperGridLoader.item;
        if (root.isKdeStyle)
            return kdeAppListLoader.item;
        if (root.isGridLayout)
            return appGridLoader.item;
        return appListLoader.item;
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

    function openContextMenu(appItem, stageX, stageY) {
        if (!appItem)
            return;
        const menuW = Math.round(Theme.launcherContextMenuWidth * Config.uiScale);
        const menuH = Math.round(Theme.launcherContextMenuRowHeight * 3 * Config.uiScale + Math.round(Theme.spacingSm * Config.uiScale) * 2);
        const pad = Math.round(Theme.spacingSm * Config.uiScale);
        root.contextMenuApp = appItem;
        root.contextMenuX = Math.max(pad, Math.min(stage.width - menuW - pad, Math.round(stageX)));
        root.contextMenuY = Math.max(pad, Math.min(stage.height - menuH - pad, Math.round(stageY)));
        root.contextMenuOpen = true;
    }

    function closeContextMenu() {
        root.contextMenuOpen = false;
        root.contextMenuApp = null;
    }

    function toggleLayout() {
        root.closeContextMenu();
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
        root.closeContextMenu();
        root.hoveredCategoryLabel = "";
        root.hoveredPowerLabel = "";
        root.pendingPowerAction = "";
        root.copiedEmojiNotice = "";
        root.wallpaperNotice = "";
        root.activeTab = root._resolveTab(tabName);
        if (root.activeTab === "apps")
            root.kdeSection = "all";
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
        if (root.isKdeStyle)
            root._beginKdeOpen();
        else
            root.open = true;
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
        if (root.isKdeStyle && !root.open && root._kdeClosing)
            return;
        emojiCloseTimer.stop();
        wallpaperNoticeTimer.stop();
        root.closeContextMenu();
        root.hoveredCategoryLabel = "";
        root.hoveredPowerLabel = "";
        root.pendingPowerAction = "";
        root.copiedEmojiNotice = "";
        root.wallpaperNotice = "";
        if (root.isKdeStyle)
            root._beginKdeClose();
        else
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
        root.closeContextMenu();
        root.hoveredCategoryLabel = "";
        root.hoveredPowerLabel = "";
        root.pendingPowerAction = "";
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

    function setKdeSection(sectionId) {
        const next = (sectionId === "pinned" || sectionId === "recent") ? sectionId : "all";
        if (root.kdeSection === next)
            return;
        root.closeContextMenu();
        root.kdeSection = next;
        root.selectedIndex = 0;
        Qt.callLater(function() {
            root._resetScrollPositions();
            searchInput.forceActiveFocus();
        });
    }

    function triggerPowerAction(actionId) {
        if (actionId === "lock") {
            root.close();
            SystemService.lockSession();
            return;
        }
        if (actionId === "reboot" || actionId === "poweroff") {
            if (root.pendingPowerAction === actionId) {
                root.close();
                if (actionId === "reboot")
                    SystemService.rebootSystem();
                else
                    SystemService.powerOffSystem();
            } else {
                root.pendingPowerAction = actionId;
            }
        }
    }

    function setCategory(catId) {
        const next = String(catId || "all");
        if (root.activeCategory === next)
            return;
        root.closeContextMenu();
        root.activeCategory = next;
        root.selectedIndex = 0;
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
    }

    function activateSelected() {
        const view = root._activeViewItem();
        if (root.activeTab === "apps" && view && typeof view.currentItem === "function") {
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
        root.closeContextMenu();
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
            if (item.id)
                Config.addRecentApp(item.id);
            AppsService.launch(item);
        }
        root.close();
    }

    function _jumpToAlphaY(localY, railHeight) {
        const view = appGridLoader.item as LauncherAppGrid;
        if (!view || typeof view.scrollToLetter !== "function")
            return;
        const count = root._alphabet.length;
        if (count === 0 || railHeight <= 0)
            return;
        const idx = Math.max(0, Math.min(count - 1, Math.floor((localY / railHeight) * count)));
        view.scrollToLetter(root._alphabet[idx]);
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

    // Scrim suave para cierre afuera (click-away)
    Rectangle {
        anchors.fill: parent
        color: Theme.launcherScrimBg
        opacity: root.visualOpacity

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: root.close()
        }
    }

    // Contenedor de recorte: en modo "kde" enmascara exactamente en el borde superior de la barra/dock
    Item {
        id: stageLayer
        x: 0
        y: root.isKdeStyle ? root._barTopOffset : 0
        width: root.isKdeStyle
            ? Math.min(root.width, root.kdeMarginLeft + root.kdeCardWidth + root._kdeShadowPad)
            : root.width
        height: root.isKdeStyle
            ? Math.max(0, root.height - root._barTopOffset - root._kdeBarDockBottom)
            : root.height
        clip: root.isKdeStyle

        // Bloque compuesto (sombras + tarjeta): en modo "kde" se aplica una sola opacidad con textura temporal
        Item {
            id: cardComposite
            readonly property int padL: Math.round(14 * Config.uiScale)
            readonly property int padT: Math.round(8 * Config.uiScale)
            readonly property int padW: Math.round(28 * Config.uiScale)
            readonly property int padH: Math.round(24 * Config.uiScale)
            readonly property int cardW: root.isKdeStyle ? root.kdeCardWidth : root.cardWidth
            readonly property int cardH: root.isKdeStyle ? root.kdeCardHeight : root.cardHeight

            x: (root.isKdeStyle
                ? root.kdeMarginLeft
                : Math.round((stageLayer.width - cardW) / 2)) - padL
            y: (root.isKdeStyle
                ? Math.max(root._kdeGapBottom, Math.round(stageLayer.height - root._kdeGapBottom - cardH))
                : Math.round((stageLayer.height - cardH) / 2)) - padT
            width: cardW + padW
            height: cardH + padH
            opacity: root.isKdeStyle ? root.kdeOpacityProgress : 1.0
            scale: root.visualScale
            transformOrigin: root.isKdeStyle ? Item.Bottom : Item.Center
            transform: Translate {
                y: root.stageSlideY
            }
            layer.enabled: root.isKdeStyle && (kdeOpenAnim.running || kdeCloseAnim.running)
            layer.smooth: true

            // Doble sombra / halo discreto exterior (en modo "kde" sin opacidad duplicada ni traslucidez al cerrar)
            Rectangle {
                x: 0
                y: 0
                width: cardComposite.width
                height: cardComposite.height
                radius: Math.round(stage.radius + Math.round(12 * Config.uiScale))
                color: Theme.launcherShadowOuter
                opacity: root.isKdeStyle ? (root._kdeClosing ? 0.0 : 1.0) : root.openProgress
            }

            Rectangle {
                x: Math.round(9 * Config.uiScale)
                y: Math.round(6 * Config.uiScale)
                width: Math.round(stage.width + Math.round(10 * Config.uiScale))
                height: Math.round(stage.height + Math.round(8 * Config.uiScale))
                radius: Math.round(stage.radius + Math.round(4 * Config.uiScale))
                color: Theme.launcherShadowInner
                opacity: root.isKdeStyle ? (root._kdeClosing ? 0.0 : 1.0) : root.openProgress
            }

            // Tarjeta flotante: centrada ("center", 880×560) o esquina inferior izquierda estilo KDE ("kde", 640×520)
            Rectangle {
                id: stage
                x: cardComposite.padL
                y: cardComposite.padT
                width: cardComposite.cardW
                height: cardComposite.cardH
                radius: root.isKdeStyle
                    ? Math.round(Theme.launcherKdeRadius * Config.uiScale)
                    : Math.round(Theme.launcherCardRadius * Config.uiScale)
                color: Theme.launcherCardBg
                border.width: Theme.borderWidth
                border.color: Theme.launcherCardBorder
                clip: true
                opacity: root.isKdeStyle ? 1.0 : root.openProgress

        // Absorbe clics dentro de la tarjeta para evitar click-away accidental
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: {
                if (root.contextMenuOpen)
                    root.closeContextMenu();
            }
        }

        Keys.onEscapePressed: function(event) {
            if (root.contextMenuOpen) {
                root.closeContextMenu();
                event.accepted = true;
                return;
            }
            if (root.pendingPowerAction.length > 0) {
                root.pendingPowerAction = "";
                event.accepted = true;
                return;
            }
            root.close();
            event.accepted = true;
        }
        Keys.onPressed: function(event) {
            root._handleMetaKeyPress(event);
        }
        Keys.onReleased: function(event) {
            root._handleMetaKeyRelease(event);
        }

        // Brillo hairline interior superior
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: Theme.borderWidth
            anchors.left: parent.left
            anchors.leftMargin: parent.radius
            anchors.right: parent.right
            anchors.rightMargin: parent.radius
            height: Theme.borderWidth
            color: Theme.launcherCardInnerTop
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // =================================================================
            // CABECERA UNIFICADA (Buscador + Toggle/Pestañas en center; Buscador en kde)
            // =================================================================
            RowLayout {
                readonly property int headerH: Math.round((root.isKdeStyle ? Theme.launcherKdeHeaderHeight : Theme.launcherHeaderHeight) * Config.uiScale)
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumWidth: 0
                Layout.preferredHeight: headerH
                Layout.maximumHeight: headerH
                Layout.leftMargin: Math.round((root.isKdeStyle ? Theme.launcherKdePadding : Theme.launcherCardPadding) * Config.uiScale)
                Layout.rightMargin: Math.round((root.isKdeStyle ? Theme.launcherKdePadding : Theme.launcherCardPadding) * Config.uiScale)
                Layout.topMargin: Math.round((root.isKdeStyle ? Theme.launcherKdePadding : Theme.launcherCardPadding) * Config.uiScale)
                Layout.bottomMargin: Math.round((root.isKdeStyle ? Theme.spacingSm : Theme.spacingMd) * Config.uiScale)
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                // 1) Buscador tipo píldora a la izquierda
                Rectangle {
                    readonly property int searchH: Math.round((root.isKdeStyle ? Theme.launcherKdeHeaderHeight : Theme.launcherHeaderHeight) * Config.uiScale)
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    Layout.preferredHeight: searchH
                    Layout.maximumHeight: searchH
                    implicitHeight: searchH
                    radius: Math.round(height / 2)
                    color: searchInput.activeFocus ? Theme.launcherSearchFocusBg : Theme.launcherSearchBg
                    border.width: Theme.borderWidth
                    border.color: searchInput.activeFocus ? Theme.accentBorder : Theme.launcherDivider

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: searchInput.forceActiveFocus()
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale + Theme.spacingXs * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        LauncherGlyph {
                            name: "search"
                            size: Math.round(Theme.iconSize * Config.uiScale)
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
                                font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                clip: true
                                focus: true

                                onTextChanged: {
                                    root.closeContextMenu();
                                    root.selectedIndex = 0;
                                    root._resetScrollPositions();
                                }

                                Keys.onEscapePressed: function(event) {
                                    if (root.contextMenuOpen) {
                                        root.closeContextMenu();
                                        event.accepted = true;
                                        return;
                                    }
                                    if (root.pendingPowerAction.length > 0) {
                                        root.pendingPowerAction = "";
                                        event.accepted = true;
                                        return;
                                    }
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
                                    const gridMode = (!root.isKdeStyle && root.activeTab === "apps" && root.isGridLayout)
                                        || root.activeTab === "emojis"
                                        || root.activeTab === "clipboard"
                                        || root.activeTab === "wallpapers";
                                    if (gridMode && searchInput.text.length === 0) {
                                        root.navigateHorizontal(-1);
                                        event.accepted = true;
                                    }
                                }
                                Keys.onRightPressed: function(event) {
                                    const gridMode = (!root.isKdeStyle && root.activeTab === "apps" && root.isGridLayout)
                                        || root.activeTab === "emojis"
                                        || root.activeTab === "clipboard"
                                        || root.activeTab === "wallpapers";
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
                                        return "Filtrar portapapeles...";
                                    if (root.activeTab === "emojis")
                                        return "Buscar emojis...";
                                    if (root.activeTab === "wallpapers")
                                        return "Buscar fondos...";
                                    return "Buscar aplicaciones...";
                                }
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                elide: Text.ElideRight
                            }
                        }

                        // Botón × para limpiar búsqueda
                        Rectangle {
                            readonly property int btnSize: Math.round(Theme.launcherClearSearchSize * Config.uiScale)
                            visible: searchInput.text.length > 0
                            Layout.fillWidth: false
                            Layout.fillHeight: false
                            Layout.preferredWidth: btnSize
                            Layout.preferredHeight: btnSize
                            implicitWidth: btnSize
                            implicitHeight: btnSize
                            radius: Math.round(height / 2)
                            color: clearSearchMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.launcherKeycapBg

                            LauncherGlyph {
                                anchors.centerIn: parent
                                name: "close"
                                size: Math.round(9 * Config.uiScale)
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

                        // Chip discreto Esc
                        Rectangle {
                            readonly property int chipH: Math.round(22 * Config.uiScale)
                            Layout.fillWidth: false
                            Layout.fillHeight: false
                            Layout.preferredHeight: chipH
                            Layout.maximumHeight: chipH
                            implicitHeight: chipH
                            implicitWidth: Math.round(escLabel.implicitWidth + Math.round(12 * Config.uiScale))
                            radius: Math.round(height / 2)
                            color: Theme.launcherChipBg
                            border.width: Theme.borderWidth
                            border.color: Theme.launcherChipBorder

                            Text {
                                id: escLabel
                                anchors.centerIn: parent
                                text: "Esc"
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.monoFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            }
                        }
                    }
                }

                // 2) Botón compacto de alternancia Cuadrícula / Lista (solo en modo centrado)
                Rectangle {
                    id: layoutToggleBtn
                    readonly property int toggleSize: Math.round(Theme.launcherHeaderHeight * Config.uiScale)
                    visible: !root.isKdeStyle
                    Layout.fillWidth: false
                    Layout.fillHeight: false
                    Layout.preferredWidth: toggleSize
                    Layout.preferredHeight: toggleSize
                    Layout.minimumWidth: toggleSize
                    Layout.maximumWidth: toggleSize
                    implicitWidth: toggleSize
                    implicitHeight: toggleSize
                    radius: Math.round(height / 2)
                    color: layoutToggleMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.launcherTabTrackBg
                    border.width: Theme.borderWidth
                    border.color: layoutToggleMouse.containsMouse ? Theme.accentBorder : Theme.launcherDivider

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    LauncherGlyph {
                        anchors.centerIn: parent
                        name: root.isGridLayout ? "list" : "grid"
                        size: Math.round(Theme.iconSize * Config.uiScale)
                        strokeColor: layoutToggleMouse.containsMouse ? Theme.surfaceAccent : Theme.textSecondary
                    }

                    MouseArea {
                        id: layoutToggleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleLayout()
                    }
                }

                // 3) Pestañas tipo píldora a la derecha en la misma fila (solo en modo centrado)
                Rectangle {
                    readonly property int tabsTrackH: Math.round(Theme.launcherHeaderHeight * Config.uiScale)
                    visible: !root.isKdeStyle
                    Layout.fillWidth: false
                    Layout.fillHeight: false
                    Layout.preferredHeight: tabsTrackH
                    Layout.maximumHeight: tabsTrackH
                    implicitHeight: tabsTrackH
                    implicitWidth: Math.round(tabsRow.implicitWidth + Math.round(Theme.settingsSegmentPadding * 2 * Config.uiScale))
                    radius: Math.round(height / 2)
                    color: Theme.launcherTabTrackBg
                    border.width: Theme.borderWidth
                    border.color: Theme.launcherDivider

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
                                readonly property int tabH: Math.round((Theme.launcherHeaderHeight - Theme.settingsSegmentPadding * 2) * Config.uiScale)

                                Layout.fillWidth: false
                                Layout.fillHeight: false
                                Layout.preferredHeight: tabH
                                Layout.maximumHeight: tabH
                                implicitHeight: tabH
                                implicitWidth: Math.round(tabInnerRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                                radius: Math.round(height / 2)
                                color: tabBtn.isActive
                                    ? Theme.surfaceAccent
                                    : (tabMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent)

                                Behavior on color {
                                    ColorAnimation { duration: Theme.animFast }
                                }

                                RowLayout {
                                    id: tabInnerRow
                                    anchors.centerIn: parent
                                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                    LauncherGlyph {
                                        name: tabBtn.modelData.icon
                                        size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                                        strokeColor: tabBtn.isActive
                                            ? Theme.textInverse
                                            : (tabMouse.containsMouse ? Theme.textPrimary : Theme.textMuted)
                                    }

                                    Text {
                                        text: tabBtn.modelData.label
                                        renderType: Text.NativeRendering
                                        color: tabBtn.isActive
                                            ? Theme.textInverse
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
            }

            // Sub-barra compacta de pestañas estilo KDE (Aplicaciones / Fijadas / Recientes + accesos rápidos)
            RowLayout {
                readonly property int kdeTabH: Math.round(Theme.launcherKdeTabHeight * Config.uiScale)
                visible: root.isKdeStyle
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumWidth: 0
                Layout.preferredHeight: kdeTabH
                Layout.maximumHeight: kdeTabH
                Layout.leftMargin: Math.round(Theme.launcherKdePadding * Config.uiScale)
                Layout.rightMargin: Math.round(Theme.launcherKdePadding * Config.uiScale)
                Layout.bottomMargin: Math.round(Theme.spacingSm * Config.uiScale)
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                Rectangle {
                    readonly property int trackH: Math.round(Theme.launcherKdeTabHeight * Config.uiScale)
                    visible: root.activeTab === "apps"
                    Layout.fillWidth: false
                    Layout.fillHeight: false
                    Layout.preferredHeight: trackH
                    Layout.maximumHeight: trackH
                    implicitHeight: trackH
                    implicitWidth: Math.round(kdeSectionRow.implicitWidth + Math.round(Theme.settingsSegmentPadding * 2 * Config.uiScale))
                    radius: Math.round(height / 2)
                    color: Theme.launcherTabTrackBg
                    border.width: Theme.borderWidth
                    border.color: Theme.launcherDivider

                    RowLayout {
                        id: kdeSectionRow
                        anchors.centerIn: parent
                        spacing: Math.round(2 * Config.uiScale)

                        Repeater {
                            model: root._kdeSections

                            Rectangle {
                                id: kdeSecBtn
                                required property var modelData
                                readonly property bool isActive: root.kdeSection === modelData.id
                                readonly property int btnH: Math.round((Theme.launcherKdeTabHeight - Theme.settingsSegmentPadding * 2) * Config.uiScale)

                                Layout.fillWidth: false
                                Layout.fillHeight: false
                                Layout.preferredHeight: btnH
                                Layout.maximumHeight: btnH
                                implicitHeight: btnH
                                implicitWidth: Math.round(kdeSecLabel.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                                radius: Math.round(height / 2)
                                color: kdeSecBtn.isActive
                                    ? Theme.surfaceAccent
                                    : (kdeSecMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent)

                                Behavior on color {
                                    ColorAnimation { duration: Theme.animFast }
                                }

                                Text {
                                    id: kdeSecLabel
                                    anchors.centerIn: parent
                                    text: kdeSecBtn.modelData.label
                                    renderType: Text.NativeRendering
                                    color: kdeSecBtn.isActive
                                        ? Theme.textInverse
                                        : (kdeSecMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: kdeSecBtn.isActive ? Font.DemiBold : Font.Medium
                                }

                                MouseArea {
                                    id: kdeSecMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setKdeSection(kdeSecBtn.modelData.id)
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: root.activeTab !== "apps"
                    Layout.fillWidth: false
                    text: {
                        if (root.activeTab === "emojis")
                            return "Emojis";
                        if (root.activeTab === "clipboard")
                            return "Portapapeles";
                        if (root.activeTab === "wallpapers")
                            return "Fondos";
                        return "Aplicaciones";
                    }
                    renderType: Text.NativeRendering
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    font.weight: Font.DemiBold
                }

                Item {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                }

                // Selector compacto de iconos para alternar entre Apps / Emojis / Portapapeles / Fondos
                RowLayout {
                    Layout.fillWidth: false
                    Layout.fillHeight: false
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                    Repeater {
                        model: root._tabItems

                        Rectangle {
                            id: kdeTabIconBtn
                            required property var modelData
                            readonly property bool isActive: root.activeTab === modelData.id
                            readonly property int btnSz: Math.round(Theme.launcherKdeTabIconSize * Config.uiScale)

                            Layout.fillWidth: false
                            Layout.fillHeight: false
                            Layout.preferredWidth: btnSz
                            Layout.preferredHeight: btnSz
                            implicitWidth: btnSz
                            implicitHeight: btnSz
                            radius: Theme.radiusSm
                            color: kdeTabIconBtn.isActive
                                ? Theme.accentSubtle
                                : (kdeTabIconMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent)
                            border.width: Theme.borderWidth
                            border.color: kdeTabIconBtn.isActive ? Theme.accentBorder : Theme.transparent

                            LauncherGlyph {
                                anchors.centerIn: parent
                                name: kdeTabIconBtn.modelData.icon
                                size: Math.round((Theme.iconSize - 1) * Config.uiScale)
                                strokeColor: kdeTabIconBtn.isActive
                                    ? Theme.surfaceAccent
                                    : (kdeTabIconMouse.containsMouse ? Theme.textPrimary : Theme.textMuted)
                            }

                            MouseArea {
                                id: kdeTabIconMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchTab(kdeTabIconBtn.modelData.id)
                            }
                        }
                    }
                }
            }

            // Divisor horizontal fino
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: Theme.borderWidth
                Layout.maximumHeight: Theme.borderWidth
                implicitHeight: Theme.borderWidth
                color: Theme.launcherDivider
            }

            // =================================================================
            // CUERPO DE 3 COLUMNAS LIMPIAS
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                Layout.minimumHeight: 0
                spacing: 0

                // --- COLUMNA IZQUIERDA: Rail vertical de categorías (52 px, solo en Apps) ---
                Rectangle {
                    id: categoryRail
                    readonly property int railW: Math.round(Theme.launcherCategoryRailWidth * Config.uiScale)
                    visible: root.showCategoryRail
                    Layout.preferredWidth: railW
                    Layout.minimumWidth: railW
                    Layout.maximumWidth: railW
                    Layout.fillWidth: false
                    Layout.fillHeight: true
                    clip: true
                    color: Theme.launcherRailBg

                    // Borde vertical derecho fino
                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Theme.borderWidth
                        color: Theme.launcherDivider
                    }

                    Flickable {
                        anchors.fill: parent
                        anchors.topMargin: Math.round(Theme.spacingSm * Config.uiScale + Theme.spacingXs * Config.uiScale)
                        anchors.bottomMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        contentWidth: width
                        contentHeight: catCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: catCol
                            width: parent.width
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            Repeater {
                                model: AppsService.availableCategories

                                Rectangle {
                                    id: catRailBtn
                                    required property var modelData
                                    readonly property bool isActive: root.activeCategory === modelData.id
                                    readonly property int btnSize: Math.round(Theme.launcherCategoryButtonSize * Config.uiScale)

                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: btnSize
                                    height: btnSize
                                    radius: Math.round(height / 2)
                                    color: catRailBtn.isActive
                                        ? Theme.surfaceAccent
                                        : (catRailMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent)
                                    border.width: (!catRailBtn.isActive && catRailMouse.containsMouse) ? Theme.borderWidth : 0
                                    border.color: Theme.launcherChipBorder

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.animFast }
                                    }

                                    LauncherGlyph {
                                        anchors.centerIn: parent
                                        name: catRailBtn.modelData.icon
                                        size: Math.round(Theme.launcherCategoryIconSize * Config.uiScale)
                                        strokeColor: catRailBtn.isActive
                                            ? Theme.textInverse
                                            : (catRailMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                    }

                                    MouseArea {
                                        id: catRailMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: {
                                            const pt = catRailBtn.mapToItem(stage, 0, catRailBtn.height / 2);
                                            root.hoveredCategoryLabel = catRailBtn.modelData.label;
                                            root.hoveredCategoryY = pt.y;
                                        }
                                        onExited: {
                                            if (root.hoveredCategoryLabel === catRailBtn.modelData.label)
                                                root.hoveredCategoryLabel = "";
                                        }
                                        onClicked: root.setCategory(catRailBtn.modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }

                // --- COLUMNA CENTRAL: Contenido principal ---
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    Layout.minimumHeight: 0
                    clip: true
                    Layout.leftMargin: root.isKdeAppsActive
                        ? 0
                        : Math.round((root.isKdeStyle ? Theme.launcherKdePadding : Theme.launcherCardPadding) * Config.uiScale)
                    Layout.rightMargin: root.isKdeAppsActive
                        ? 0
                        : (root.showAlphaRail
                            ? Math.round(Theme.spacingXs * Config.uiScale)
                            : Math.round((root.isKdeStyle ? Theme.launcherKdePadding : Theme.launcherCardPadding) * Config.uiScale))
                    Layout.topMargin: root.isKdeAppsActive
                        ? 0
                        : Math.round((root.isKdeStyle ? Theme.spacingSm : Theme.spacingMd) * Config.uiScale)
                    Layout.bottomMargin: root.isKdeAppsActive
                        ? 0
                        : Math.round((root.isKdeStyle ? Theme.spacingSm : Theme.spacingMd) * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    // Sub-barra contextual: Portapapeles
                    RowLayout {
                        readonly property int barH: Math.round(Theme.launcherFilterBarHeight * Config.uiScale)
                        visible: root.activeTab === "clipboard" && ClipboardService.count > 0
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: barH
                        Layout.maximumHeight: barH
                        implicitHeight: barH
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

                        Item {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                        }

                        Rectangle {
                            readonly property int pillH: Math.round(Theme.launcherFilterPillHeight * Config.uiScale)
                            Layout.fillWidth: false
                            Layout.fillHeight: false
                            Layout.alignment: Qt.AlignVCenter
                            Layout.preferredHeight: pillH
                            Layout.maximumHeight: pillH
                            implicitHeight: pillH
                            implicitWidth: Math.round(clearRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                            radius: Math.round(height / 2)
                            color: root.confirmClearClipboard
                                ? Theme.dangerSurface
                                : (clearMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.launcherChipBg)
                            border.width: Theme.borderWidth
                            border.color: root.confirmClearClipboard ? Theme.dangerBorder : Theme.launcherDivider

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

                    // Sub-barra contextual: Categorías de Emojis
                    Item {
                        readonly property int barH: Math.round(Theme.launcherEmojiCategoryHeight * Config.uiScale)
                        visible: root.activeTab === "emojis" && searchInput.text.length === 0
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: barH
                        Layout.maximumHeight: barH
                        implicitHeight: barH

                        Flickable {
                            anchors.fill: parent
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
                                        readonly property int pillH: Math.round(Theme.launcherEmojiCategoryHeight * Config.uiScale)

                                        Layout.fillWidth: false
                                        Layout.fillHeight: false
                                        Layout.preferredHeight: pillH
                                        Layout.maximumHeight: pillH
                                        implicitHeight: pillH
                                        implicitWidth: Math.round(catText.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                                        radius: Math.round(height / 2)
                                        color: catPill.isActive
                                            ? Theme.surfaceAccent
                                            : (catMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.launcherChipBg)
                                        border.width: catPill.isActive ? 0 : Theme.borderWidth
                                        border.color: Theme.launcherDivider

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
                    }

                    // Sub-barra contextual: Filtros de Fondos + Reescanear (alto fijo)
                    RowLayout {
                        readonly property int barH: Math.round(Theme.launcherFilterBarHeight * Config.uiScale)
                        visible: root.activeTab === "wallpapers"
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: barH
                        Layout.minimumHeight: barH
                        Layout.maximumHeight: barH
                        implicitHeight: barH
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        Rectangle {
                            readonly property int trackH: Math.round(Theme.launcherFilterBarHeight * Config.uiScale)
                            Layout.fillWidth: false
                            Layout.fillHeight: false
                            Layout.alignment: Qt.AlignVCenter
                            Layout.preferredHeight: trackH
                            Layout.maximumHeight: trackH
                            implicitHeight: trackH
                            implicitWidth: Math.round(wpFilterRow.implicitWidth + Math.round(Theme.settingsSegmentPadding * 2 * Config.uiScale))
                            radius: Math.round(height / 2)
                            color: Theme.launcherTabTrackBg
                            border.width: Theme.borderWidth
                            border.color: Theme.launcherDivider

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
                                        readonly property int btnH: Math.round(Theme.launcherFilterPillHeight * Config.uiScale)

                                        Layout.fillWidth: false
                                        Layout.fillHeight: false
                                        Layout.preferredHeight: btnH
                                        Layout.maximumHeight: btnH
                                        implicitHeight: btnH
                                        implicitWidth: Math.round(wpFilterText.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                                        radius: Math.round(height / 2)
                                        color: wpFilterBtn.isActive
                                            ? Theme.surfaceAccent
                                            : (wpFilterMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent)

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
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                        }

                        Text {
                            visible: WallpaperPickerService.scannedDirs.length > 0
                            Layout.fillHeight: false
                            Layout.alignment: Qt.AlignVCenter
                            Layout.minimumWidth: 0
                            Layout.maximumWidth: Math.round(stage.width * 0.34)
                            text: WallpaperPickerService.scannedDirs.join(" · ")
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.monoFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            elide: Text.ElideMiddle
                        }

                        Rectangle {
                            readonly property int rescanH: Math.round(Theme.launcherFilterBarHeight * Config.uiScale)
                            Layout.fillWidth: false
                            Layout.fillHeight: false
                            Layout.alignment: Qt.AlignVCenter
                            Layout.preferredHeight: rescanH
                            Layout.maximumHeight: rescanH
                            implicitHeight: rescanH
                            implicitWidth: Math.round(rescanRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                            radius: Math.round(height / 2)
                            opacity: WallpaperPickerService.scanning ? Theme.mutedOpacity : 1.0
                            color: rescanMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.launcherChipBg
                            border.width: Theme.borderWidth
                            border.color: rescanMouse.containsMouse ? Theme.launcherChipBorder : Theme.launcherDivider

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

                    // Error discreto en Fondos
                    Rectangle {
                        readonly property int errH: Math.round(wpErrLabel.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                        visible: root.activeTab === "wallpapers" && WallpaperPickerService.errorMessage.length > 0
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: errH
                        Layout.maximumHeight: errH
                        implicitHeight: errH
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

                    // Contenedor modular bajo demanda (Loaders: 0 vistas inactivas en RAM)
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: 0
                        clip: true

                        // 1) Apps — Modo Cuadrícula (5 col + Fijadas/Recientes)
                        Loader {
                            id: appGridLoader
                            anchors.fill: parent
                            active: root.isActiveSurface && root.isAppsGridActive

                            sourceComponent: LauncherAppGrid {
                                model: root.isAppsGridActive ? root.results : []
                                searchQuery: searchInput.text
                                categoryId: root.activeCategory
                                selectedIndex: root.selectedIndex
                                showHiddenApps: root.showHiddenApps
                                onIndexHovered: function(idx) { root.selectedIndex = idx; }
                                onItemActivated: function(item) { root.activateItem(item); }
                                onContextMenuRequested: function(item, lx, ly) {
                                    const pt = appGridLoader.mapToItem(stage, lx, ly);
                                    root.openContextMenu(item, pt.x, pt.y);
                                }
                                onToggleShowHiddenRequested: {
                                    root.showHiddenApps = !root.showHiddenApps;
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }

                        // 2) Apps — Modo Lista (lista vertical + panel de detalle)
                        Loader {
                            id: appListLoader
                            anchors.fill: parent
                            active: root.isActiveSurface && root.isAppsListActive

                            sourceComponent: LauncherAppList {
                                model: root.isAppsListActive ? root.results : []
                                selectedIndex: root.selectedIndex
                                showHiddenApps: root.showHiddenApps
                                onIndexHovered: function(idx) { root.selectedIndex = idx; }
                                onItemActivated: function(item) { root.activateItem(item); }
                                onPinToggled: function(appId) {
                                    Config.togglePinApp(appId);
                                    searchInput.forceActiveFocus();
                                }
                                onHideToggled: function(appId) {
                                    Config.toggleHiddenApp(appId);
                                    searchInput.forceActiveFocus();
                                }
                                onContextMenuRequested: function(item, lx, ly) {
                                    const pt = appListLoader.mapToItem(stage, lx, ly);
                                    root.openContextMenu(item, pt.x, pt.y);
                                }
                                onToggleShowHiddenRequested: {
                                    root.showHiddenApps = !root.showHiddenApps;
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }

                        // 2b) Apps — Modo KDE (esquina inferior izquierda estilo Kickoff)
                        Loader {
                            id: kdeAppListLoader
                            anchors.fill: parent
                            active: root.isActiveSurface && root.isKdeAppsActive

                            sourceComponent: LauncherKdeAppList {
                                model: root.isKdeAppsActive ? root.results : []
                                selectedIndex: root.selectedIndex
                                categoryId: root.activeCategory
                                kdeSection: root.kdeSection
                                searchQuery: searchInput.text
                                showHiddenApps: root.showHiddenApps
                                onIndexHovered: function(idx) { root.selectedIndex = idx; }
                                onItemActivated: function(item) { root.activateItem(item); }
                                onCategorySelected: function(catId) { root.setCategory(catId); }
                                onContextMenuRequested: function(item, lx, ly) {
                                    const pt = kdeAppListLoader.mapToItem(stage, lx, ly);
                                    root.openContextMenu(item, pt.x, pt.y);
                                }
                                onToggleShowHiddenRequested: {
                                    root.showHiddenApps = !root.showHiddenApps;
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }

                        // 3) Emojis
                        Loader {
                            id: emojiGridLoader
                            anchors.fill: parent
                            active: root.isActiveSurface && root.activeTab === "emojis"

                            sourceComponent: LauncherEmojiGrid {
                                model: root.activeTab === "emojis" ? root.results : []
                                selectedIndex: root.selectedIndex
                                onIndexHovered: function(idx) { root.selectedIndex = idx; }
                                onItemActivated: function(item) { root.activateItem(item); }
                            }
                        }

                        // 4) Portapapeles
                        Loader {
                            id: clipboardGridLoader
                            anchors.fill: parent
                            active: root.isActiveSurface && root.activeTab === "clipboard"

                            sourceComponent: LauncherClipboardGrid {
                                model: root.activeTab === "clipboard" ? root.results : []
                                selectedIndex: root.selectedIndex
                                onIndexHovered: function(idx) { root.selectedIndex = idx; }
                                onItemActivated: function(item) { root.activateItem(item); }
                                onClipboardRemoved: function(clipIdx) { ClipboardService.removeItem(clipIdx); }
                                onFocusSearchRequested: searchInput.forceActiveFocus()
                            }
                        }

                        // 5) Fondos 16:9 (3 columnas)
                        Loader {
                            id: wallpaperGridLoader
                            anchors.fill: parent
                            active: root.isActiveSurface && root.activeTab === "wallpapers"

                            sourceComponent: LauncherWallpaperGrid {
                                model: root.activeTab === "wallpapers" ? root.results : []
                                selectedIndex: root.selectedIndex
                                onIndexHovered: function(idx) { root.selectedIndex = idx; }
                                onItemActivated: function(item) { root.activateItem(item); }
                            }
                        }

                        // Estado vacío contextual
                        Text {
                            anchors.centerIn: parent
                            visible: !root.isKdeAppsActive
                                && root.results.length === 0
                                && !(root.activeTab === "wallpapers" && WallpaperPickerService.scanning)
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

                // --- COLUMNA DERECHA: Índice alfabético A–Z (~24 px, solo Apps Cuadrícula) ---
                Item {
                    id: alphaRail
                    readonly property int railW: Math.round(Theme.launcherAlphaRailWidth * Config.uiScale)
                    visible: root.showAlphaRail
                    Layout.fillWidth: false
                    Layout.preferredWidth: railW
                    Layout.minimumWidth: railW
                    Layout.maximumWidth: railW
                    Layout.fillHeight: true
                    clip: true
                    Layout.topMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    Layout.bottomMargin: Math.round(Theme.spacingSm * Config.uiScale)
                    Layout.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        Repeater {
                            model: root._alphabet

                            Item {
                                id: letterSlot
                                required property string modelData
                                readonly property bool hasApps: root._availableLetters[letterSlot.modelData] !== undefined
                                readonly property bool isActive: root._activeLetter === letterSlot.modelData

                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Text {
                                    anchors.centerIn: parent
                                    text: letterSlot.modelData
                                    renderType: Text.NativeRendering
                                    color: letterSlot.isActive
                                        ? Theme.surfaceAccent
                                        : (letterSlot.hasApps ? Theme.textSecondary : Theme.textMuted)
                                    opacity: letterSlot.isActive ? 1.0 : (letterSlot.hasApps ? 0.9 : 0.30)
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                    font.weight: letterSlot.isActive ? Font.Bold : (letterSlot.hasApps ? Font.DemiBold : Font.Normal)
                                }
                            }
                        }
                    }

                    // Clic y arrastre continuo sobre el rail A–Z
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        preventStealing: true
                        onPressed: function(mouse) {
                            root._jumpToAlphaY(mouse.y, alphaRail.height);
                            searchInput.forceActiveFocus();
                        }
                        onPositionChanged: function(mouse) {
                            if (mouse.buttons & Qt.LeftButton)
                                root._jumpToAlphaY(mouse.y, alphaRail.height);
                        }
                    }
                }
            }

            // =================================================================
            // BARRA INFERIOR DISCRETA (solo en modo "kde" estilo Kickoff)
            // =================================================================
            Rectangle {
                visible: root.isKdeStyle
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: Theme.borderWidth
                Layout.maximumHeight: Theme.borderWidth
                implicitHeight: Theme.borderWidth
                color: Theme.launcherDivider
            }

            Rectangle {
                readonly property int footerH: Math.round(Theme.launcherKdeFooterHeight * Config.uiScale)
                visible: root.isKdeStyle
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumWidth: 0
                Layout.preferredHeight: footerH
                Layout.maximumHeight: footerH
                implicitHeight: footerH
                color: Theme.launcherKdeFooterBg
                clip: true

                // Vista normal: perfil + acciones rápidas de sesión/energía
                RowLayout {
                    visible: root.pendingPowerAction.length === 0
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.launcherKdePadding * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.launcherKdePadding * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Rectangle {
                        readonly property int avSize: Math.round(Theme.launcherKdeAvatarSize * Config.uiScale)
                        Layout.fillWidth: false
                        Layout.fillHeight: false
                        Layout.preferredWidth: avSize
                        Layout.preferredHeight: avSize
                        implicitWidth: avSize
                        implicitHeight: avSize
                        radius: Theme.radiusPill
                        color: Theme.accentSubtle
                        border.width: Theme.borderWidth
                        border.color: Theme.accentBorder

                        Text {
                            anchors.centerIn: parent
                            text: SystemService.profileInitialsText
                            renderType: Text.NativeRendering
                            color: Theme.surfaceAccent
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.DemiBold
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: SystemService.effectiveProfileName
                        renderType: Text.NativeRendering
                        color: Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: root.hoveredPowerLabel.length > 0
                        Layout.fillWidth: false
                        text: root.hoveredPowerLabel
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    }

                    // Bloquear
                    Rectangle {
                        readonly property int btnSz: Math.round(Theme.launcherKdePowerBtnSize * Config.uiScale)
                        Layout.fillWidth: false
                        Layout.fillHeight: false
                        Layout.preferredWidth: btnSz
                        Layout.preferredHeight: btnSz
                        implicitWidth: btnSz
                        implicitHeight: btnSz
                        radius: Theme.radiusSm
                        color: lockBtnMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent
                        border.width: Theme.borderWidth
                        border.color: lockBtnMouse.containsMouse ? Theme.launcherChipBorder : Theme.transparent

                        LauncherGlyph {
                            anchors.centerIn: parent
                            name: "lock"
                            size: Math.round(Theme.launcherKdePowerIconSize * Config.uiScale)
                            strokeColor: lockBtnMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                        }

                        MouseArea {
                            id: lockBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.hoveredPowerLabel = "Bloquear"
                            onExited: {
                                if (root.hoveredPowerLabel === "Bloquear")
                                    root.hoveredPowerLabel = "";
                            }
                            onClicked: root.triggerPowerAction("lock")
                        }
                    }

                    // Reiniciar
                    Rectangle {
                        readonly property int btnSz: Math.round(Theme.launcherKdePowerBtnSize * Config.uiScale)
                        Layout.fillWidth: false
                        Layout.fillHeight: false
                        Layout.preferredWidth: btnSz
                        Layout.preferredHeight: btnSz
                        implicitWidth: btnSz
                        implicitHeight: btnSz
                        radius: Theme.radiusSm
                        color: rebootBtnMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent
                        border.width: Theme.borderWidth
                        border.color: rebootBtnMouse.containsMouse ? Theme.launcherChipBorder : Theme.transparent

                        LauncherGlyph {
                            anchors.centerIn: parent
                            name: "reboot"
                            size: Math.round(Theme.launcherKdePowerIconSize * Config.uiScale)
                            strokeColor: rebootBtnMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                        }

                        MouseArea {
                            id: rebootBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.hoveredPowerLabel = "Reiniciar"
                            onExited: {
                                if (root.hoveredPowerLabel === "Reiniciar")
                                    root.hoveredPowerLabel = "";
                            }
                            onClicked: root.triggerPowerAction("reboot")
                        }
                    }

                    // Apagar
                    Rectangle {
                        readonly property int btnSz: Math.round(Theme.launcherKdePowerBtnSize * Config.uiScale)
                        Layout.fillWidth: false
                        Layout.fillHeight: false
                        Layout.preferredWidth: btnSz
                        Layout.preferredHeight: btnSz
                        implicitWidth: btnSz
                        implicitHeight: btnSz
                        radius: Theme.radiusSm
                        color: powerBtnMouse.containsMouse ? Theme.dangerSurface : Theme.transparent
                        border.width: Theme.borderWidth
                        border.color: powerBtnMouse.containsMouse ? Theme.dangerBorder : Theme.transparent

                        LauncherGlyph {
                            anchors.centerIn: parent
                            name: "power"
                            size: Math.round(Theme.launcherKdePowerIconSize * Config.uiScale)
                            strokeColor: powerBtnMouse.containsMouse ? Theme.danger : Theme.textSecondary
                        }

                        MouseArea {
                            id: powerBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.hoveredPowerLabel = "Apagar"
                            onExited: {
                                if (root.hoveredPowerLabel === "Apagar")
                                    root.hoveredPowerLabel = "";
                            }
                            onClicked: root.triggerPowerAction("poweroff")
                        }
                    }
                }

                // Confirmación inline de reinicio o apagado
                RowLayout {
                    visible: root.pendingPowerAction.length > 0
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.launcherKdePadding * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.launcherKdePadding * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.pendingPowerAction === "reboot"
                            ? "¿Confirmar reinicio?"
                            : "¿Confirmar apagado?"
                        renderType: Text.NativeRendering
                        color: Theme.danger
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        readonly property int pillH: Math.round(28 * Config.uiScale)
                        Layout.fillWidth: false
                        Layout.fillHeight: false
                        Layout.preferredHeight: pillH
                        Layout.maximumHeight: pillH
                        implicitHeight: pillH
                        implicitWidth: Math.round(pwrCancelLabel.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                        radius: Theme.radiusSm
                        color: pwrCancelMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.launcherChipBg
                        border.width: Theme.borderWidth
                        border.color: Theme.launcherChipBorder

                        Text {
                            id: pwrCancelLabel
                            anchors.centerIn: parent
                            text: "Cancelar"
                            renderType: Text.NativeRendering
                            color: Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            id: pwrCancelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.pendingPowerAction = "";
                                searchInput.forceActiveFocus();
                            }
                        }
                    }

                    Rectangle {
                        readonly property int pillH: Math.round(28 * Config.uiScale)
                        Layout.fillWidth: false
                        Layout.fillHeight: false
                        Layout.preferredHeight: pillH
                        Layout.maximumHeight: pillH
                        implicitHeight: pillH
                        implicitWidth: Math.round(pwrConfirmLabel.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                        radius: Theme.radiusSm
                        color: pwrConfirmMouse.containsMouse ? Theme.danger : Theme.dangerSurface
                        border.width: Theme.borderWidth
                        border.color: Theme.dangerBorder

                        Text {
                            id: pwrConfirmLabel
                            anchors.centerIn: parent
                            text: "Confirmar"
                            renderType: Text.NativeRendering
                            color: pwrConfirmMouse.containsMouse ? Theme.background : Theme.danger
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: pwrConfirmMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.triggerPowerAction(root.pendingPowerAction)
                        }
                    }
                }
            }
        }

        // =================================================================
        // OVERLAYS DENTRO DE LA TARJETA (Tooltip categoría, Aviso, Menú)
        // =================================================================

        // Tooltip discreto del rail vertical de categorías
        Rectangle {
            visible: root.showCategoryRail && root.hoveredCategoryLabel.length > 0 && !root.contextMenuOpen
            x: Math.round(Theme.launcherCategoryRailWidth * Config.uiScale + Math.round(Theme.spacingSm * Config.uiScale))
            y: Math.round(root.hoveredCategoryY - height / 2)
            height: Math.round(Theme.launcherTooltipHeight * Config.uiScale)
            width: Math.round(catTooltipText.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
            radius: Math.round(height / 2)
            color: Theme.launcherTooltipBg
            border.width: Theme.borderWidth
            border.color: Theme.launcherChipBorder
            z: 20

            Text {
                id: catTooltipText
                anchors.centerIn: parent
                text: root.hoveredCategoryLabel
                renderType: Text.NativeRendering
                color: Theme.textPrimary
                font.family: Theme.fontFamily
                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                font.weight: Font.Medium
            }
        }

        // Aviso flotante discreto (ej. "Copiado", "Fondo aplicado")
        Rectangle {
            readonly property int noticeH: Math.round(28 * Config.uiScale)
            visible: root.activeNotice.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.isKdeStyle
                ? Math.round((Theme.launcherKdeFooterHeight + Theme.spacingMd) * Config.uiScale)
                : Math.round(Theme.spacingLg * Config.uiScale)
            implicitHeight: noticeH
            implicitWidth: Math.round(noticeRow.implicitWidth + Math.round(Theme.spacingLg * 2 * Config.uiScale))
            height: noticeH
            radius: Math.round(height / 2)
            color: Theme.launcherMenuBg
            border.width: Theme.borderWidth
            border.color: Theme.accentBorder
            z: 25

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

        // Capa invisible para cerrar menú contextual al hacer clic afuera
        MouseArea {
            anchors.fill: parent
            visible: root.contextMenuOpen
            enabled: root.contextMenuOpen
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            z: 29
            onClicked: root.closeContextMenu()
        }

        // Menú contextual de clic derecho (Abrir / Fijar-Desfijar / Ocultar-Mostrar)
        Rectangle {
            id: contextMenu
            visible: root.contextMenuOpen && root.contextMenuApp !== null
            x: Math.round(root.contextMenuX)
            y: Math.round(root.contextMenuY)
            width: Math.round(Theme.launcherContextMenuWidth * Config.uiScale)
            implicitHeight: Math.round(contextMenuCol.implicitHeight + Math.round(Theme.spacingXs * Config.uiScale) * 2)
            radius: Theme.radiusMd
            color: Theme.launcherMenuBg
            border.width: Theme.borderWidth
            border.color: Theme.launcherCardBorder
            z: 30

            readonly property bool targetIsPinned: Boolean(root.contextMenuApp && root.contextMenuApp.id && Config.isPinned(root.contextMenuApp.id))
            readonly property bool targetIsHidden: Boolean(root.contextMenuApp && root.contextMenuApp.id && Config.isHiddenApp(root.contextMenuApp.id))

            ColumnLayout {
                id: contextMenuCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Math.round(Theme.spacingXs * Config.uiScale)
                spacing: Math.round(2 * Config.uiScale)

                // Abrir
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(Theme.launcherContextMenuRowHeight * Config.uiScale)
                    radius: Theme.radiusSm
                    color: ctxOpenMouse.containsMouse ? Theme.launcherTileSelectedBg : Theme.transparent

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        LauncherGlyph {
                            name: "launch"
                            filled: true
                            size: Math.round(11 * Config.uiScale)
                            strokeColor: ctxOpenMouse.containsMouse ? Theme.surfaceAccent : Theme.textSecondary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Abrir"
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: ctxOpenMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const app = root.contextMenuApp;
                            root.closeContextMenu();
                            root.activateItem(app);
                        }
                    }
                }

                // Fijar / Desfijar
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(Theme.launcherContextMenuRowHeight * Config.uiScale)
                    radius: Theme.radiusSm
                    color: ctxPinMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        LauncherGlyph {
                            name: "pin"
                            filled: contextMenu.targetIsPinned
                            size: Math.round(12 * Config.uiScale)
                            strokeColor: contextMenu.targetIsPinned ? Theme.surfaceAccent : Theme.textSecondary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: contextMenu.targetIsPinned ? "Desfijar" : "Fijar"
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        }
                    }

                    MouseArea {
                        id: ctxPinMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const app = root.contextMenuApp;
                            root.closeContextMenu();
                            if (app && app.id)
                                Config.togglePinApp(app.id);
                            searchInput.forceActiveFocus();
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: Math.round(Theme.spacingXs * Config.uiScale)
                    Layout.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                    implicitHeight: Theme.borderWidth
                    color: Theme.launcherDivider
                }

                // Ocultar / Mostrar
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(Theme.launcherContextMenuRowHeight * Config.uiScale)
                    radius: Theme.radiusSm
                    color: ctxHideMouse.containsMouse ? Theme.launcherTileHoverBg : Theme.transparent

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        LauncherGlyph {
                            name: contextMenu.targetIsHidden ? "eye" : "eye_off"
                            size: Math.round(12 * Config.uiScale)
                            strokeColor: ctxHideMouse.containsMouse ? Theme.danger : Theme.textMuted
                        }

                        Text {
                            Layout.fillWidth: true
                            text: contextMenu.targetIsHidden ? "Mostrar" : "Ocultar"
                            renderType: Text.NativeRendering
                            color: ctxHideMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        }
                    }

                    MouseArea {
                        id: ctxHideMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const app = root.contextMenuApp;
                            root.closeContextMenu();
                            if (app && app.id)
                                Config.toggleHiddenApp(app.id);
                            searchInput.forceActiveFocus();
                        }
                    }
                }
            }
        }
    }
    }
    }
}
