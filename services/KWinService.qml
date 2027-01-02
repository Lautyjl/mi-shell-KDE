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

    property string _showDesktopState: ""

    Process {
        id: showDesktopReadProcess
        command: [
            "qdbus-qt6",
            "org.kde.KWin",
            "/KWin",
            "org.kde.KWin.showingDesktop"
        ]
        stdout: StdioCollector {
            id: showDesktopStdout
            onStreamFinished: {
                root._showDesktopState = String(this.text || "").trim().toLowerCase();
            }
        }
        onExited: function(exitCode) {
            const raw = String(root._showDesktopState || showDesktopStdout.text || "").trim().toLowerCase();
            root._showDesktopState = "";
            if (exitCode !== 0 || (raw !== "true" && raw !== "false"))
                return;
            const nextState = raw === "true" ? "false" : "true";
            Quickshell.execDetached([
                "qdbus-qt6",
                "org.kde.KWin",
                "/KWin",
                "org.kde.KWin.showDesktop",
                nextState
            ]);
        }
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
        if (showDesktopReadProcess.running)
            return;
        root._showDesktopState = "";
        showDesktopReadProcess.running = true;
    }
}
