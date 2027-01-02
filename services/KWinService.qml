pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Escritorios virtuales reales de KWin consumidos reactivamente desde WindowService (bridge Rust)
    readonly property var desktops: WindowService.desktops
    property string currentDesktopId: ""
    readonly property int desktopCount: desktops.length
    readonly property bool available: desktops.length > 0

    Component.onCompleted: {
        if (WindowService.currentDesktopId.length > 0)
            root.currentDesktopId = WindowService.currentDesktopId;
    }

    Connections {
        target: WindowService
        function onCurrentDesktopIdChanged() {
            root.currentDesktopId = WindowService.currentDesktopId;
        }
    }

    function refresh() {
        WindowService.refreshDesktops();
    }

    function currentIndex() {
        for (let i = 0; i < root.desktops.length; i++) {
            if (root.desktops[i].id === root.currentDesktopId)
                return i;
        }
        return -1;
    }

    function switchDesktop(desktopId) {
        if (!desktopId || desktopId.length === 0)
            return;
        root.currentDesktopId = desktopId;
        Quickshell.execDetached([
            "qdbus-qt6",
            "org.kde.KWin",
            "/VirtualDesktopManager",
            "org.kde.KWin.VirtualDesktopManager.current",
            desktopId
        ]);
    }

    function cycleDesktop(delta) {
        const count = root.desktops.length;
        if (count <= 1)
            return;
        const idx = root.currentIndex();
        const base = idx >= 0 ? idx : 0;
        const nextIdx = (base + (delta >= 0 ? 1 : -1) + count) % count;
        root.switchDesktop(root.desktops[nextIdx].id);
    }

    Process {
        id: showDesktopProcess
        command: [
            "/usr/bin/sh", "-c",
            "if command -v qdbus6 >/dev/null 2>&1; then exec qdbus6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut \"Show Desktop\"; else exec qdbus-qt6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut \"Show Desktop\"; fi"
        ]
    }

    function toggleOverview() {
        Quickshell.execDetached([
            "qdbus-qt6",
            "org.kde.kglobalaccel",
            "/component/kwin",
            "org.kde.kglobalaccel.Component.invokeShortcut",
            "Overview"
        ]);
    }

    function toggleShowDesktop() {
        if (showDesktopProcess.running)
            return;
        showDesktopProcess.running = true;
    }
}
