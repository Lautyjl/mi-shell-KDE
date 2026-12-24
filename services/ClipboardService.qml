pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Singleton {
    id: root

    // Elementos del historial de Klipper: [{ index, text, preview, lineCount, charCount }]
    property var items: []
    property bool available: true
    property bool loading: false
    readonly property int count: items.length

    Component.onCompleted: root.refresh()
    Component.onDestruction: monitorProcess.running = false

    Process {
        id: historyProcess
        command: [
            "busctl", "--user", "--json=short",
            "call", "org.kde.klipper", "/klipper",
            "org.kde.klipper.klipper", "getClipboardHistoryMenu"
        ]
        stdout: StdioCollector {
            onStreamFinished: root._parseHistory(this.text)
        }
        onExited: function(exitCode) {
            root.loading = false;
            if (exitCode !== 0)
                root.available = false;
        }
    }

    // Actualización instantánea cuando cambia el portapapeles en KDE Klipper
    Process {
        id: monitorProcess
        command: [
            "dbus-monitor", "--session",
            "type='signal',interface='org.kde.klipper.klipper',member='clipboardHistoryUpdated'"
        ]
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                if (line.indexOf("member=clipboardHistoryUpdated") !== -1)
                    root.refresh();
            }
        }
    }

    Timer {
        id: postCopyRefreshTimer
        interval: 150
        repeat: false
        onTriggered: root.refresh()
    }

    function _normalize(str) {
        if (!str)
            return "";
        return String(str)
            .toLowerCase()
            .normalize("NFD")
            .replace(/[\u0300-\u036f]/g, "")
            .trim();
    }

    function _buildPreview(text) {
        return text
            .replace(/\r\n/g, "\n")
            .replace(/\n+/g, " ↵ ")
            .replace(/\s+/g, " ")
            .trim();
    }

    function _parseHistory(rawText) {
        if (!rawText || rawText.trim().length === 0) {
            root.items = [];
            return;
        }
        try {
            const parsed = JSON.parse(rawText);
            const outer = parsed && Array.isArray(parsed.data) ? parsed.data : [];
            const rawList = (outer.length > 0 && Array.isArray(outer[0])) ? outer[0] : [];
            const limit = Math.max(1, Config.clipboardMaxItems);
            const out = [];

            for (let i = 0; i < rawList.length && out.length < limit; i++) {
                const value = String(rawList[i] || "");
                if (value.trim().length === 0)
                    continue;
                const lines = value.replace(/\r\n/g, "\n").split("\n").length;
                out.push({
                    index: i,
                    text: value,
                    textNorm: root._normalize(value),
                    preview: root._buildPreview(value),
                    lineCount: lines,
                    charCount: value.length
                });
            }

            root.items = out;
            root.available = true;
        } catch (err) {
            root.available = false;
        }
    }

    function refresh() {
        if (!monitorProcess.running)
            monitorProcess.running = true;
        if (historyProcess.running)
            return;
        root.loading = true;
        historyProcess.running = true;
    }

    function filter(query) {
        const q = root._normalize(query);
        if (q.length === 0)
            return root.items;
        const out = [];
        for (let i = 0; i < root.items.length; i++) {
            if (root.items[i].textNorm.indexOf(q) !== -1)
                out.push(root.items[i]);
        }
        return out;
    }

    function copyItem(text) {
        if (!text || text.length === 0)
            return;
        // "--" evita que textos que empiezan con "-" se interpreten como flags
        Quickshell.execDetached([
            "busctl", "--user", "call", "--",
            "org.kde.klipper", "/klipper",
            "org.kde.klipper.klipper", "setClipboardContents",
            "s", text
        ]);
        postCopyRefreshTimer.restart();
    }

    function clearHistory() {
        Quickshell.execDetached([
            "qdbus-qt6",
            "org.kde.klipper", "/klipper",
            "org.kde.klipper.klipper.clearClipboardHistory"
        ]);
        root.items = [];
        postCopyRefreshTimer.restart();
    }
}
