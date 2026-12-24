pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Lista de escritorios virtuales reales de KWin: [{ id, name, position }]
    property var desktops: []
    property string currentDesktopId: ""
    readonly property int desktopCount: desktops.length
    readonly property bool available: desktops.length > 0

    Component.onDestruction: monitorProcess.running = false

    // --- Lectura de escritorios y escritorio activo desde KWin vía D-Bus ---
    Process {
        id: desktopsProcess
        command: [
            "busctl", "--user", "--json=short",
            "get-property", "org.kde.KWin", "/VirtualDesktopManager",
            "org.kde.KWin.VirtualDesktopManager", "desktops"
        ]
        stdout: StdioCollector {
            onStreamFinished: root._parseDesktops(this.text)
        }
    }

    Process {
        id: currentDesktopProcess
        command: [
            "busctl", "--user", "--json=short",
            "get-property", "org.kde.KWin", "/VirtualDesktopManager",
            "org.kde.KWin.VirtualDesktopManager", "current"
        ]
        stdout: StdioCollector {
            onStreamFinished: root._parseCurrentDesktop(this.text)
        }
    }

    // Escucha eventos en tiempo real de VirtualDesktopManager (sin polling constante)
    Process {
        id: monitorProcess
        command: [
            "dbus-monitor", "--session",
            "type='signal',interface='org.kde.KWin.VirtualDesktopManager'"
        ]
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                if (line.indexOf("member=currentChanged") !== -1) {
                    root._refreshCurrent();
                } else if (
                    line.indexOf("member=desktopCreated") !== -1 ||
                    line.indexOf("member=desktopRemoved") !== -1 ||
                    line.indexOf("member=desktopDataChanged") !== -1 ||
                    line.indexOf("member=countChanged") !== -1
                ) {
                    root.refresh();
                }
            }
        }
    }

    // Respaldo liviano si dbus-monitor aún no arrancó o KWin reinició
    Timer {
        interval: 4000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!monitorProcess.running)
                monitorProcess.running = true;
            root.refresh();
        }
    }

    function _parseDesktops(rawText) {
        if (!rawText || rawText.trim().length === 0)
            return;
        try {
            const parsed = JSON.parse(rawText);
            const rows = parsed && Array.isArray(parsed.data) ? parsed.data : [];
            const list = [];
            for (let i = 0; i < rows.length; i++) {
                const entry = rows[i];
                if (Array.isArray(entry) && entry.length >= 3) {
                    list.push({
                        position: Number(entry[0]),
                        id: String(entry[1]),
                        name: String(entry[2])
                    });
                }
            }
            list.sort(function(a, b) {
                return a.position - b.position;
            });
            root.desktops = list;
        } catch (err) {
            // Fallback silencioso si KWin aún no responde
        }
    }

    function _parseCurrentDesktop(rawText) {
        if (!rawText || rawText.trim().length === 0)
            return;
        try {
            const parsed = JSON.parse(rawText);
            if (parsed && typeof parsed.data === "string")
                root.currentDesktopId = parsed.data;
        } catch (err) {
            // Fallback silencioso si KWin aún no responde
        }
    }

    function _refreshCurrent() {
        if (!currentDesktopProcess.running)
            currentDesktopProcess.running = true;
    }

    function refresh() {
        if (!desktopsProcess.running)
            desktopsProcess.running = true;
        if (!currentDesktopProcess.running)
            currentDesktopProcess.running = true;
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

    function toggleOverview() {
        Quickshell.execDetached([
            "qdbus-qt6",
            "org.kde.kglobalaccel",
            "/component/kwin",
            "org.kde.kglobalaccel.Component.invokeShortcut",
            "Overview"
        ]);
    }
}
