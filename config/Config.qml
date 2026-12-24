pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    // Interruptores de módulos (solo los activos se cargan desde shell.qml)
    property bool enableBar: true
    property bool enableDock: false
    property bool enableLauncher: true
    property bool enableControlCenter: true
    property bool enableNotifications: false

    // Posición y escala general
    // Valores soportados para barPosition: "top" | "bottom"
    property string barPosition: "top"
    property real uiScale: 1.0

    // Comportamiento de la barra
    property bool barFloating: true
    property bool barReserveSpace: true
    property bool showSeconds: false
    property bool showCpuRam: true
    property bool showVirtualDesktops: true
    property bool showOverviewButton: true
    property bool showActiveWindow: false
    property bool showDate: true
    property bool barShowPinnedApps: true
    property bool barShowMedia: true

    // Intervalos de actualización (en ms)
    property int statsIntervalMs: 2000

    // Paso de volumen con la rueda del ratón (0.05 = 5%)
    property real volumeStep: 0.05
    property real maxVolume: 1.0

    // Texto alternativo si KWin no expone título de ventana por Wayland
    property string fallbackWindowTitle: "Escritorio"

    // Configuración del launcher (Fase 2)
    property int clipboardMaxItems: 50

    // Aplicaciones ancladas compartidas (barra única y dock opcional)
    // IDs .desktop reales instalados en Fedora
    property var pinnedApps: [
        "brave-origin.desktop",          // Navegador (alternativa: "org.mozilla.firefox.desktop")
        "kitty.desktop",                 // Terminal (alternativa: "org.kde.konsole.desktop")
        "org.kde.dolphin.desktop",       // Gestor de archivos
        "dev.zed.Zed.desktop",           // Editor de texto/código (Zed)
        "md.obsidian.Obsidian.desktop",  // Notas (Flatpak)
        "systemsettings.desktop"         // Preferencias del sistema
    ]

    // Alias de compatibilidad para el módulo dock opcional (Fase 3)
    property alias dockPinnedApps: root.pinnedApps

    // Configuración del dock flotante opcional (Fase 3)
    // Valores soportados para dockPosition: "bottom" | "left" | "right"
    property string dockPosition: "bottom"
    property bool dockAutoHide: false
    // Margen inferior en px (bajar a 8 cuando se oculte el panel nativo de KDE para evitar superposición)
    property int dockBottomOffset: 56
}
