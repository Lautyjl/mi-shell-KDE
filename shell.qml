import QtQuick
import Quickshell
import "./config"

ShellRoot {
    id: root

    // Punto de entrada mínimo: en el commit base solo valida config/theme/services.
    readonly property bool _barEnabled: Config.enableBar
}
