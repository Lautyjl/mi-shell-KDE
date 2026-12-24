import QtQuick
import Quickshell
import "./config"
import "./modules/bar"

ShellRoot {
    id: root

    // Barra superior minimalista (Fase 1)
    Loader {
        id: barLoader
        active: Config.enableBar
        sourceComponent: Bar {}
    }

    // Módulos planificados (ver ROADMAP.md):
    // - Fase 2: Loader { active: Config.enableLauncher; ... }
    // - Fase 3: Loader { active: Config.enableDock; ... }
    // - Fase 4: Loader { active: Config.enableControlCenter; ... }
}
