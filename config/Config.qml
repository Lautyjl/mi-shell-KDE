pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    // Interruptores de módulos (solo los activos se cargan desde shell.qml)
    property bool enableBar: true
    property bool enableDock: false
    property bool enableLauncher: false
    property bool enableControlCenter: false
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

    // Intervalos de actualización (en ms)
    property int statsIntervalMs: 2000

    // Paso de volumen con la rueda del ratón (0.05 = 5%)
    property real volumeStep: 0.05
    property real maxVolume: 1.0

    // Texto alternativo si KWin no expone título de ventana por Wayland
    property string fallbackWindowTitle: "Escritorio"

    // Configuración del launcher (Fase 2)
    property int clipboardMaxItems: 50
}
