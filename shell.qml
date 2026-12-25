import QtQuick
import Quickshell
import Quickshell.Io
import "./config"
import "./services"
import "./modules/bar"
import "./modules/dock"
import "./modules/launcher"
import "./modules/controlcenter"
import "./modules/settings"
import "./modules/osd"
import "./modules/notifications"
import "./modules/island"

ShellRoot {
    id: root

    property bool controlCenterOpen: false
    property bool settingsOpen: false
    property bool sessionOpen: false

    Component.onCompleted: {
        // Garantiza que el monitor nativo de portapapeles (wl-paste) arranque con la shell
        ClipboardService.refresh();
    }

    function toggleLauncher() {
        root.controlCenterOpen = false;
        root.settingsOpen = false;
        root.sessionOpen = false;
        NotificationService.closeHistory();
        if (barLoader.item)
            barLoader.item.closeLocalPopups();
        if (Config.enableLauncher && launcherLoader.item) {
            launcherLoader.item.toggle();
        } else {
            SystemService.openLauncher();
        }
    }

    function toggleControlCenter() {
        if (!Config.enableControlCenter)
            return;
        root.settingsOpen = false;
        root.sessionOpen = false;
        NotificationService.closeHistory();
        if (launcherLoader.item)
            launcherLoader.item.close();
        if (barLoader.item)
            barLoader.item.closeLocalPopups();
        root.controlCenterOpen = !root.controlCenterOpen;
    }

    function toggleSettings() {
        if (!Config.enableSettings)
            return;
        root.controlCenterOpen = false;
        root.sessionOpen = false;
        NotificationService.closeHistory();
        if (launcherLoader.item)
            launcherLoader.item.close();
        if (barLoader.item)
            barLoader.item.closeLocalPopups();
        root.settingsOpen = !root.settingsOpen;
    }

    function toggleSessionMenu() {
        root.controlCenterOpen = false;
        root.settingsOpen = false;
        NotificationService.closeHistory();
        if (launcherLoader.item)
            launcherLoader.item.close();
        if (barLoader.item)
            barLoader.item.closeLocalPopups();
        root.sessionOpen = !root.sessionOpen;
    }

    function toggleNotificationsHistory() {
        if (!Config.enableNotifications)
            return;
        root.controlCenterOpen = false;
        root.settingsOpen = false;
        root.sessionOpen = false;
        if (launcherLoader.item)
            launcherLoader.item.close();
        if (barLoader.item) {
            barLoader.item.toggleHubNotifications();
        } else {
            NotificationService.toggleHistory();
        }
    }

    // Barra única principal minimalista (Fase 1 + apps ancladas y música MPRIS)
    Loader {
        id: barLoader
        active: Config.enableBar
        sourceComponent: Bar {
            controlCenterOpen: root.controlCenterOpen
            sessionOpen: root.sessionOpen
            onLauncherRequested: root.toggleLauncher()
            onControlCenterRequested: root.toggleControlCenter()
            onSettingsRequested: root.toggleSettings()
            onNotificationsHistoryRequested: root.toggleNotificationsHistory()
            onSessionRequested: root.toggleSessionMenu()
        }
    }

    // Dock flotante opcional (apagado por defecto en Config.qml)
    Loader {
        id: dockLoader
        active: Config.enableDock
        sourceComponent: Dock {}
    }

    // Launcher modular de aplicaciones y portapapeles (Fase 2)
    Loader {
        id: launcherLoader
        active: Config.enableLauncher
        sourceComponent: Launcher {}
    }

    // Centro de Ajustes Rápidos (Fase 4)
    Loader {
        id: controlCenterLoader
        active: Config.enableControlCenter
        sourceComponent: ControlCenter {
            barWindow: barLoader.item
            anchorItem: barLoader.item ? barLoader.item.controlCenterAnchor : null
            open: root.controlCenterOpen
            onCloseRequested: root.controlCenterOpen = false
            onSettingsRequested: {
                root.controlCenterOpen = false;
                if (Config.enableSettings)
                    root.settingsOpen = true;
            }
        }
    }

    // Panel de Configuración Visual (Fase 5)
    Loader {
        id: settingsLoader
        active: Config.enableSettings
        sourceComponent: Settings {
            barWindow: barLoader.item
            open: root.settingsOpen
            onCloseRequested: root.settingsOpen = false
        }
    }

    // OSD en pantalla (Fase 8; se oculta si la Isla Dinámica está activa para no duplicar)
    Loader {
        id: osdLoader
        active: Config.enableOsd && !Config.enableDynamicIsland
        sourceComponent: Osd {
            barWindow: barLoader.item
        }
    }

    // Popups de notificaciones (Fase 8; el historial vive integrado en el Hub Central de CalendarPopup)
    Loader {
        id: notifPopupsLoader
        active: Config.enableNotifications
        sourceComponent: NotificationPopups {
            barWindow: barLoader.item
        }
    }

    // Isla Dinámica opcional (Fase 8, apagada por defecto)
    Loader {
        id: islandLoader
        active: Config.enableDynamicIsland
        sourceComponent: DynamicIsland {
            barWindow: barLoader.item
        }
    }

    // Menú de sesión (Compacto o Pantalla completa según Config.sessionMenuStyle)
    SessionPopup {
        barWindow: barLoader.item
        anchorItem: barLoader.item ? barLoader.item.sessionAnchor : null
        open: root.sessionOpen
        onCloseRequested: root.sessionOpen = false
    }

    // IPC para controlar el launcher desde atajos de teclado de KDE
    // Ej: quickshell ipc -c mi-shell-KDE call launcher toggle
    IpcHandler {
        target: "launcher"

        function toggle(): void {
            root.toggleLauncher();
        }

        function open(): void {
            root.controlCenterOpen = false;
            root.settingsOpen = false;
            root.sessionOpen = false;
            if (barLoader.item)
                barLoader.item.closeLocalPopups();
            if (Config.enableLauncher && launcherLoader.item)
                launcherLoader.item.openLauncher();
            else
                SystemService.openLauncher();
        }

        function openClipboard(): void {
            root.controlCenterOpen = false;
            root.settingsOpen = false;
            root.sessionOpen = false;
            if (barLoader.item)
                barLoader.item.closeLocalPopups();
            if (Config.enableLauncher && launcherLoader.item)
                launcherLoader.item.openClipboard();
        }

        function close(): void {
            if (launcherLoader.item)
                launcherLoader.item.close();
        }
    }

    // IPC para controlar el Centro de Ajustes Rápidos
    // Ej: quickshell ipc -c mi-shell-KDE call controlcenter toggle
    IpcHandler {
        target: "controlcenter"

        function toggle(): void {
            root.toggleControlCenter();
        }

        function open(): void {
            if (!Config.enableControlCenter)
                return;
            root.settingsOpen = false;
            if (launcherLoader.item)
                launcherLoader.item.close();
            if (barLoader.item)
                barLoader.item.closeLocalPopups();
            root.controlCenterOpen = true;
        }

        function close(): void {
            root.controlCenterOpen = false;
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
            if (!Config.enableSettings)
                return;
            root.controlCenterOpen = false;
            if (launcherLoader.item)
                launcherLoader.item.close();
            if (barLoader.item)
                barLoader.item.closeLocalPopups();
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
            if (islandLoader.item)
                islandLoader.item.expand();
        }

        function collapse(): void {
            if (islandLoader.item)
                islandLoader.item.collapse();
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
}
