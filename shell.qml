import QtQuick
import Quickshell
import Quickshell.Io
import "./config"
import "./services"
import "./modules/bar"
import "./modules/dock"
import "./modules/launcher"
import "./modules/controlcenter"

ShellRoot {
    id: root

    property bool controlCenterOpen: false

    function toggleLauncher() {
        root.controlCenterOpen = false;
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
        if (launcherLoader.item)
            launcherLoader.item.close();
        if (barLoader.item)
            barLoader.item.closeLocalPopups();
        root.controlCenterOpen = !root.controlCenterOpen;
    }

    // Barra única principal minimalista (Fase 1 + apps ancladas y música MPRIS)
    Loader {
        id: barLoader
        active: Config.enableBar
        sourceComponent: Bar {
            controlCenterOpen: root.controlCenterOpen
            onLauncherRequested: root.toggleLauncher()
            onControlCenterRequested: root.toggleControlCenter()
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
            root.controlCenterOpen = false;
            if (barLoader.item)
                barLoader.item.closeLocalPopups();
            if (Config.enableLauncher && launcherLoader.item)
                launcherLoader.item.openLauncher();
            else
                SystemService.openLauncher();
        }

        function openClipboard(): void {
            root.controlCenterOpen = false;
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
}
