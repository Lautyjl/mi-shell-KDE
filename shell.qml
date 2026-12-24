import QtQuick
import Quickshell
import Quickshell.Io
import "./config"
import "./services"
import "./modules/bar"
import "./modules/dock"
import "./modules/launcher"

ShellRoot {
    id: root

    function toggleLauncher() {
        if (Config.enableLauncher && launcherLoader.item) {
            launcherLoader.item.toggle();
        } else {
            SystemService.openLauncher();
        }
    }

    // Barra principal minimalista (Fase 1)
    Loader {
        id: barLoader
        active: Config.enableBar
        sourceComponent: Bar {
            onLauncherRequested: root.toggleLauncher()
        }
    }

    // Dock flotante configurable + widget de música MPRIS (Fase 3)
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

    // IPC para controlar el launcher desde atajos de teclado de KDE
    // Ej: quickshell ipc -c mi-shell-KDE call launcher toggle
    IpcHandler {
        target: "launcher"

        function toggle(): void {
            root.toggleLauncher();
        }

        function open(): void {
            if (Config.enableLauncher && launcherLoader.item)
                launcherLoader.item.openLauncher();
            else
                SystemService.openLauncher();
        }

        function openClipboard(): void {
            if (Config.enableLauncher && launcherLoader.item)
                launcherLoader.item.openClipboard();
        }

        function close(): void {
            if (launcherLoader.item)
                launcherLoader.item.close();
        }
    }

    // Módulos planificados (ver ROADMAP.md):
    // - Fase 4: Loader { active: Config.enableControlCenter; ... }
}
