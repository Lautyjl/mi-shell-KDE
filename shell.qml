pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "./config"
import "./services"
import "./modules/bar"
import "./modules/dock"
import "./modules/hub"
import "./modules/launcher"
import "./modules/settings"
import "./modules/osd"
import "./modules/notifications"
import "./modules/island"

ShellRoot {
    id: root

    property bool hubOpen: false
    property string hubActiveTab: "calendar"
    property string hubCalendarSection: "notifications"
    property bool settingsOpen: false
    property string settingsInitialCategory: ""
    property bool sessionOpen: false
    property var activePopupScreen: null

    // Filtra outputs vacíos, placeholders de QtWayland o pantallas sin geometría real
    function isValidScreen(scr) {
        if (!scr)
            return false;
        const name = String(scr.name || "").trim();
        if (name.length === 0)
            return false;
        if (name.toLowerCase().indexOf("placeholder") !== -1)
            return false;
        return Number(scr.width) > 0 && Number(scr.height) > 0;
    }

    readonly property var validScreens: {
        const list = Quickshell.screens || [];
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const scr = list[i];
            if (root.isValidScreen(scr))
                out.push(scr);
        }
        return out;
    }

    readonly property var primaryScreen: root.validScreens.length > 0 ? root.validScreens[0] : null
    readonly property var popupScreen: {
        if (root.activePopupScreen && root.validScreens.indexOf(root.activePopupScreen) !== -1)
            return root.activePopupScreen;
        return root.primaryScreen;
    }
    readonly property bool hasValidScreen: root.primaryScreen !== null

    readonly property var primaryBar: {
        if (!barLoader.item || !barLoader.item.instances)
            return null;
        const list = barLoader.item.instances;
        return list.length > 0 ? list[0] : null;
    }

    function barForScreen(scr) {
        if (!barLoader.item || !barLoader.item.instances)
            return null;
        const list = barLoader.item.instances;
        if (scr) {
            for (let i = 0; i < list.length; i++) {
                const b = list[i];
                if (b && b.screen === scr)
                    return b;
            }
        }
        return list.length > 0 ? list[0] : null;
    }

    function primaryHub() {
        if (!hubLoader.item || !hubLoader.item.instances)
            return null;
        const list = hubLoader.item.instances;
        return list.length > 0 ? list[0] : null;
    }

    function primaryLauncher() {
        if (!launcherLoader.item || !launcherLoader.item.instances)
            return null;
        const list = launcherLoader.item.instances;
        return list.length > 0 ? list[0] : null;
    }

    function primaryIsland() {
        if (!islandLoader.item || !islandLoader.item.instances)
            return null;
        const list = islandLoader.item.instances;
        const target = root.popupScreen;
        if (target) {
            for (let i = 0; i < list.length; i++) {
                const isl = list[i];
                if (isl && isl.targetScreen === target)
                    return isl;
            }
        }
        return list.length > 0 ? list[0] : null;
    }

    function closeAllBarLocalPopups() {
        if (!barLoader.item || !barLoader.item.instances)
            return;
        const list = barLoader.item.instances;
        for (let i = 0; i < list.length; i++) {
            if (list[i])
                list[i].closeLocalPopups();
        }
    }

    function closeAllPopups() {
        root.hubOpen = false;
        root.settingsOpen = false;
        root.sessionOpen = false;
        NotificationService.closeHistory();
        const launcher = root.primaryLauncher();
        if (launcher)
            launcher.close();
        root.closeAllBarLocalPopups();
    }

    function prepareForPopup() {
        root.hubOpen = false;
        root.settingsOpen = false;
        root.sessionOpen = false;
        NotificationService.closeHistory();
        const launcher = root.primaryLauncher();
        if (launcher)
            launcher.close();
        root.closeAllBarLocalPopups();
    }

    onHasValidScreenChanged: {
        if (!root.hasValidScreen) {
            root.activePopupScreen = null;
            root.closeAllPopups();
        }
    }

    onPopupScreenChanged: {
        if (!root.popupScreen) {
            root.closeAllPopups();
        } else if (root.activePopupScreen && root.activePopupScreen !== root.popupScreen) {
            root.activePopupScreen = root.popupScreen;
        }
    }

    Component.onCompleted: {
        // Garantiza que el monitor nativo de portapapeles (wl-paste) arranque con la shell
        ClipboardService.refresh();
    }

    function toggleLauncher() {
        if (!root.hasValidScreen)
            return;
        root.prepareForPopup();
        const launcher = root.primaryLauncher();
        if (Config.enableLauncher && launcher) {
            launcher.toggle();
        } else if (!Config.enableLauncher) {
            SystemService.openLauncher();
        }
    }

    function openHubTab(tabName, section) {
        if (!Config.enableHub || !root.hasValidScreen)
            return;
        const target = String(tabName || "calendar").trim().toLowerCase();
        const resolved = (target === "performance" || target === "hardware" || target === "stats")
            ? "performance"
            : ((target === "music" || target === "media")
                ? "music"
                : ((target === "quicksettings" || target === "controlcenter" || target === "controls")
                    ? "quicksettings"
                    : "calendar"));
        if (resolved === "calendar" && section && (section === "notifications" || section === "events"))
            root.hubCalendarSection = section;

        // Cerrar otras superficies sin hacer parpadear el Hub si ya está abierto
        root.settingsOpen = false;
        root.sessionOpen = false;
        const launcher = root.primaryLauncher();
        if (launcher)
            launcher.close();
        root.closeAllBarLocalPopups();

        root.hubActiveTab = resolved;
        root.hubOpen = true;
    }

    function toggleHubTab(tabName, section) {
        if (!Config.enableHub || !root.hasValidScreen)
            return;
        const target = String(tabName || "calendar").trim().toLowerCase();
        const resolved = (target === "performance" || target === "hardware" || target === "stats")
            ? "performance"
            : ((target === "music" || target === "media")
                ? "music"
                : ((target === "quicksettings" || target === "controlcenter" || target === "controls")
                    ? "quicksettings"
                    : "calendar"));

        if (root.hubOpen && root.hubActiveTab === resolved) {
            if (resolved === "calendar" && section && section !== root.hubCalendarSection) {
                root.hubCalendarSection = section;
                return;
            }
            root.hubOpen = false;
            return;
        }
        root.openHubTab(resolved, section);
    }

    function closeHub() {
        root.hubOpen = false;
    }

    function toggleControlCenter() {
        if (!root.hasValidScreen)
            return;
        root.toggleHubTab("quicksettings");
    }

    function openSettingsCategory(category) {
        if (!Config.enableSettings || !root.hasValidScreen)
            return;
        root.prepareForPopup();
        root.settingsInitialCategory = String(category || "").trim();
        root.settingsOpen = true;
    }

    function toggleSettings() {
        if (!Config.enableSettings || !root.hasValidScreen)
            return;
        const next = !root.settingsOpen;
        root.prepareForPopup();
        root.settingsInitialCategory = "";
        root.settingsOpen = next;
    }

    function toggleSessionMenu() {
        if (!root.hasValidScreen)
            return;
        const next = !root.sessionOpen;
        root.prepareForPopup();
        root.sessionOpen = next;
    }

    function openLauncherWallpapers() {
        if (!Config.enableLauncher || !Config.enableWallpaperPicker || !root.hasValidScreen)
            return;
        const launcher = root.primaryLauncher();
        if (!launcher)
            return;
        if (launcher.open) {
            root.hubOpen = false;
            root.settingsOpen = false;
            root.sessionOpen = false;
            NotificationService.closeHistory();
            root.closeAllBarLocalPopups();
            launcher.switchTab("wallpapers");
            return;
        }
        root.prepareForPopup();
        launcher.openWallpapers();
    }

    function toggleWallpaperPicker() {
        if (!Config.enableLauncher || !Config.enableWallpaperPicker || !root.hasValidScreen)
            return;
        const launcher = root.primaryLauncher();
        if (!launcher)
            return;
        if (launcher.open && launcher.activeTab === "wallpapers") {
            launcher.close();
            return;
        }
        root.openLauncherWallpapers();
    }

    function toggleNotificationsHistory() {
        if (!Config.enableNotifications || !root.hasValidScreen)
            return;
        root.toggleHubTab("calendar", "notifications");
    }

    // Barra única principal minimalista (Fase 1 + apps ancladas y música MPRIS)
    // Se instancia una por pantalla válida para recrear la superficie layer-shell tras DPMS/hotplug
    Loader {
        id: barLoader
        active: Config.enableBar
        sourceComponent: Variants {
            model: root.validScreens

            delegate: Bar {
                id: barItem
                required property var modelData
                screen: modelData
                hubOpen: root.hubOpen && root.popupScreen === barItem.screen
                hubActiveTab: root.hubActiveTab
                controlCenterOpen: root.hubOpen && root.hubActiveTab === "quicksettings" && root.popupScreen === barItem.screen
                sessionOpen: root.sessionOpen && root.popupScreen === barItem.screen
                onLauncherRequested: {
                    root.activePopupScreen = barItem.screen;
                    root.toggleLauncher();
                }
                onHubTabRequested: function(tabName) {
                    root.activePopupScreen = barItem.screen;
                    root.toggleHubTab(tabName);
                }
                onControlCenterRequested: {
                    root.activePopupScreen = barItem.screen;
                    root.toggleControlCenter();
                }
                onSettingsRequested: {
                    root.activePopupScreen = barItem.screen;
                    root.toggleSettings();
                }
                onNotificationsHistoryRequested: {
                    root.activePopupScreen = barItem.screen;
                    root.toggleNotificationsHistory();
                }
                onSessionRequested: {
                    root.activePopupScreen = barItem.screen;
                    root.toggleSessionMenu();
                }
            }
        }
    }

    // Dock flotante opcional (apagado por defecto en Config.qml)
    Loader {
        id: dockLoader
        active: Config.enableDock
        sourceComponent: Variants {
            model: root.validScreens

            delegate: Dock {
                required property var modelData
                screen: modelData
            }
        }
    }

    // Launcher modular de aplicaciones y portapapeles (Fase 2)
    Loader {
        id: launcherLoader
        active: Config.enableLauncher
        sourceComponent: Variants {
            model: root.popupScreen ? [root.popupScreen] : []

            delegate: Launcher {
                required property var modelData
                targetScreen: modelData
                barWindow: root.barForScreen(modelData)
            }
        }
    }

    // Hub Central unificado v1.4.0 (Calendario, Rendimiento, Música y Ajustes rápidos bajo demanda)
    Loader {
        id: hubLoader
        active: Config.enableHub
        sourceComponent: Variants {
            model: root.popupScreen ? [root.popupScreen] : []

            delegate: Hub {
                required property var modelData
                targetScreen: modelData
                open: root.hubOpen
                activeTab: root.hubActiveTab
                calendarSection: root.hubCalendarSection
                onTabSelected: function(tabName) {
                    if (root.hubActiveTab !== tabName)
                        root.hubActiveTab = tabName;
                }
                onCalendarSectionSelected: function(section) {
                    if (root.hubCalendarSection !== section)
                        root.hubCalendarSection = section;
                }
                onCloseRequested: root.hubOpen = false
                onSettingsRequested: {
                    root.openSettingsCategory("");
                }
                onSettingsCategoryRequested: function(category) {
                    root.openSettingsCategory(category);
                }
                onWallpaperPickerRequested: {
                    root.hubOpen = false;
                    root.openLauncherWallpapers();
                }
            }
        }
    }

    // Panel de Configuración Visual (Fase 5)
    Loader {
        id: settingsLoader
        active: Config.enableSettings
        sourceComponent: Variants {
            model: root.popupScreen ? [root.popupScreen] : []

            delegate: Settings {
                required property var modelData
                targetScreen: modelData
                barWindow: root.barForScreen(modelData)
                open: root.settingsOpen
                requestedCategory: root.settingsInitialCategory
                onCloseRequested: {
                    root.settingsOpen = false;
                    root.settingsInitialCategory = "";
                }
            }
        }
    }

    // OSD en pantalla (Fase 8; se oculta si la Isla Dinámica está activa para no duplicar)
    Loader {
        id: osdLoader
        active: Config.enableOsd && !Config.enableDynamicIsland
        sourceComponent: Variants {
            model: root.validScreens

            delegate: Osd {
                required property var modelData
                targetScreen: modelData
                barWindow: root.barForScreen(modelData)
            }
        }
    }

    // Popups de notificaciones (Fase 8; el historial vive integrado en la pestaña Calendario del Hub Central)
    Loader {
        id: notifPopupsLoader
        active: Config.enableNotifications
        sourceComponent: Variants {
            model: root.validScreens

            delegate: NotificationPopups {
                required property var modelData
                targetScreen: modelData
                barWindow: root.barForScreen(modelData)
            }
        }
    }

    // Isla Dinámica opcional (Fase 8, apagada por defecto)
    Loader {
        id: islandLoader
        active: Config.enableDynamicIsland
        sourceComponent: Variants {
            model: root.validScreens

            delegate: DynamicIsland {
                required property var modelData
                targetScreen: modelData
                barWindow: root.barForScreen(modelData)
            }
        }
    }

    // Menú de sesión (Compacto o Pantalla completa según Config.sessionMenuStyle)
    Variants {
        model: root.popupScreen ? [root.popupScreen] : []

        delegate: SessionPopup {
            required property var modelData
            readonly property var hostBar: root.barForScreen(modelData)
            targetScreen: modelData
            barWindow: hostBar
            anchorItem: hostBar ? hostBar.sessionAnchor : null
            open: root.sessionOpen
            onCloseRequested: root.sessionOpen = false
        }
    }

    // IPC para controlar el launcher desde atajos de teclado de KDE
    // Ej: quickshell ipc -c mi-shell-KDE call launcher toggle
    IpcHandler {
        target: "launcher"

        function toggle(): void {
            root.toggleLauncher();
        }

        function open(): void {
            if (!root.hasValidScreen)
                return;
            root.prepareForPopup();
            const launcher = root.primaryLauncher();
            if (Config.enableLauncher && launcher)
                launcher.openLauncher();
            else if (!Config.enableLauncher)
                SystemService.openLauncher();
        }

        function openClipboard(): void {
            if (!root.hasValidScreen)
                return;
            root.prepareForPopup();
            const launcher = root.primaryLauncher();
            if (Config.enableLauncher && launcher)
                launcher.openClipboard();
        }

        function openEmojis(): void {
            if (!root.hasValidScreen)
                return;
            root.prepareForPopup();
            const launcher = root.primaryLauncher();
            if (Config.enableLauncher && launcher)
                launcher.openEmojis();
        }

        function openWallpapers(): void {
            root.openLauncherWallpapers();
        }

        function toggleLayout(): void {
            const launcher = root.primaryLauncher();
            if (launcher)
                launcher.toggleLayout();
            else
                Config.toggleLauncherLayout();
        }

        function setStyle(style: string): void {
            const norm = String(style || "").trim().toLowerCase();
            if (norm !== "center" && norm !== "kde")
                return;
            Config.setLauncherStyle(norm);
        }

        function close(): void {
            const launcher = root.primaryLauncher();
            if (launcher)
                launcher.close();
        }
    }

    // IPC para controlar el Hub Central unificado (v1.4.0)
    // Ej: quickshell ipc -c mi-shell-KDE call hub open performance
    IpcHandler {
        target: "hub"

        function toggle(): void {
            root.toggleHubTab(root.hubActiveTab || "calendar");
        }

        function open(tab: string): void {
            root.openHubTab(tab || "calendar");
        }

        function close(): void {
            root.closeHub();
        }
    }

    // IPC retrocompatible para el Centro de Ajustes Rápidos (redirige al Hub)
    // Ej: quickshell ipc -c mi-shell-KDE call controlcenter toggle
    IpcHandler {
        target: "controlcenter"

        function toggle(): void {
            root.toggleHubTab("quicksettings");
        }

        function open(): void {
            root.openHubTab("quicksettings");
        }

        function close(): void {
            if (root.hubOpen && root.hubActiveTab === "quicksettings")
                root.closeHub();
        }
    }

    // IPC retrocompatible para Calendario, Música y Rendimiento (redirigen al Hub)
    IpcHandler {
        target: "calendar"

        function toggle(): void {
            root.toggleHubTab("calendar");
        }

        function open(): void {
            root.openHubTab("calendar");
        }

        function close(): void {
            if (root.hubOpen && root.hubActiveTab === "calendar")
                root.closeHub();
        }
    }

    IpcHandler {
        target: "music"

        function toggle(): void {
            root.toggleHubTab("music");
        }

        function open(): void {
            root.openHubTab("music");
        }

        function close(): void {
            if (root.hubOpen && root.hubActiveTab === "music")
                root.closeHub();
        }
    }

    IpcHandler {
        target: "performance"

        function toggle(): void {
            root.toggleHubTab("performance");
        }

        function open(): void {
            root.openHubTab("performance");
        }

        function close(): void {
            if (root.hubOpen && root.hubActiveTab === "performance")
                root.closeHub();
        }
    }

    // IPC para controlar el Panel de Configuración Visual (Fase 5)
    // Ej: quickshell ipc -c mi-shell-KDE call settings toggle
    IpcHandler {
        target: "settings"

        function toggle(): void {
            root.toggleSettings();
        }

        function open(): void {
            if (!Config.enableSettings || !root.hasValidScreen)
                return;
            root.prepareForPopup();
            root.settingsOpen = true;
        }

        function close(): void {
            root.settingsOpen = false;
        }
    }

    // IPC para controlar Notificaciones (Fase 8)
    // Ej: quickshell ipc -c mi-shell-KDE call notifications toggleDnd
    IpcHandler {
        target: "notifications"

        function toggleDnd(): void {
            Config.toggleDoNotDisturb();
        }

        function toggleHistory(): void {
            root.toggleNotificationsHistory();
        }

        function clear(): void {
            NotificationService.clearHistory();
        }
    }

    // IPC para controlar la Isla Dinámica opcional (Fase 8)
    // Ej: quickshell ipc -c mi-shell-KDE call island toggle
    IpcHandler {
        target: "island"

        function toggle(): void {
            Config.setEnableDynamicIsland(!Config.enableDynamicIsland);
        }

        function expand(): void {
            const isl = root.primaryIsland();
            if (isl)
                isl.expand();
        }

        function collapse(): void {
            const isl = root.primaryIsland();
            if (isl)
                isl.collapse();
        }
    }

    // IPC para controlar el menú de sesión (Fase 11B)
    // Ej: quickshell ipc -c mi-shell-KDE call session toggle
    IpcHandler {
        target: "session"

        function toggle(): void {
            root.toggleSessionMenu();
        }

        function close(): void {
            root.sessionOpen = false;
        }
    }

    // IPC para controlar el selector rápido de fondos (unificado en Launcher v1.1.0)
    // Ej: quickshell ipc -c mi-shell-KDE call wallpaper toggle
    IpcHandler {
        target: "wallpaper"

        function toggle(): void {
            root.toggleWallpaperPicker();
        }

        function open(): void {
            root.openLauncherWallpapers();
        }

        function close(): void {
            const launcher = root.primaryLauncher();
            if (launcher && launcher.open && launcher.activeTab === "wallpapers")
                launcher.close();
        }
    }

    // IPC para exportar/importar respaldo de configuración (v1.8.0)
    IpcHandler {
        target: "config"

        function exportConfig(path: string): void {
            Config.exportConfigToPath(path);
        }

        function importConfig(path: string): void {
            Config.importConfigFromPath(path);
        }
    }
}
