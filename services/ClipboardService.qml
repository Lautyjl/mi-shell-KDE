pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Singleton {
    id: root

    // Elementos del historial nativo (wl-clipboard):
    // [{ index, text, textNorm, preview, lineCount, charCount }]
    property var items: []
    property bool available: true
    property bool loading: false
    readonly property int count: items.length

    readonly property string cacheDir: {
        const xdg = Quickshell.env("XDG_CACHE_HOME");
        const base = (xdg && xdg.length > 0) ? xdg : (Quickshell.env("HOME") + "/.cache");
        return base + "/mi-shell-KDE";
    }
    readonly property string historyPath: root.cacheDir + "/clipboard-history.json"

    property bool _historyLoaded: false
    property bool _pendingSave: false
    property bool _shuttingDown: false
    property int _watchRetryMs: 1500
    property string _pendingWriteLine: ""
    property string _internalCopyText: ""
    property double _internalCopyTimestamp: 0
    property var _earlyCaptured: []

    readonly property string _watchScript:
        "import os, sys, json; " +
        "st = os.environ.get('CLIPBOARD_STATE', ''); " +
        "raw = sys.stdin.buffer.read(); " +
        "sys.stdout.write(json.dumps({'state': st, 'text': raw.decode('utf-8', 'replace')}) + '\\n'); " +
        "sys.stdout.flush()"

    readonly property string _saveScript:
        "import os, sys, tempfile\n" +
        "p = sys.argv[1]\n" +
        "line = sys.stdin.readline()\n" +
        "if not line:\n" +
        "    sys.exit(0)\n" +
        "d = os.path.dirname(p)\n" +
        "os.makedirs(d, exist_ok=True)\n" +
        "fd, tmp = tempfile.mkstemp(prefix='.clipboard-history-', dir=d)\n" +
        "os.write(fd, line.encode('utf-8'))\n" +
        "os.close(fd)\n" +
        "os.replace(tmp, p)\n"

    Component.onCompleted: {
        root._loadHistory();
        root._startWatcher();
    }

    Component.onDestruction: {
        root._shuttingDown = true;
        watchRetryTimer.stop();
        watchStabilityTimer.stop();
        watchProcess.running = false;
    }

    Connections {
        target: Config
        function onClipboardMaxItemsChanged() {
            const limit = root._maxItems();
            if (root.items.length > limit) {
                root.items = root._reindex(root.items.slice(0, limit));
                root._saveHistory();
            }
        }
    }

    // Monitor nativo en tiempo real sin polling mediante wl-clipboard
    Process {
        id: watchProcess
        command: [
            "wl-paste", "--type", "text", "--no-newline", "--watch",
            "python3", "-c", root._watchScript
        ]
        running: false
        stdout: SplitParser {
            onRead: function(line) {
                root._handleWatchLine(line);
            }
        }
        onStarted: {
            root.available = true;
            watchRetryTimer.stop();
            watchStabilityTimer.restart();
        }
        onExited: function() {
            watchStabilityTimer.stop();
            if (!root._shuttingDown) {
                root.available = false;
                watchRetryTimer.interval = root._watchRetryMs;
                watchRetryTimer.restart();
                root._watchRetryMs = Math.min(10000, Math.round(root._watchRetryMs * 1.5));
            }
        }
    }

    // Resetea el backoff solo si wl-paste permanece estable al menos 5 s
    Timer {
        id: watchStabilityTimer
        interval: 5000
        repeat: false
        onTriggered: {
            if (watchProcess.running && !root._shuttingDown)
                root._watchRetryMs = 1500;
        }
    }

    // Reintento automático ante arranque temprano de Wayland o caída inesperada de wl-paste
    Timer {
        id: watchRetryTimer
        interval: 1500
        repeat: false
        onTriggered: root._startWatcher()
    }

    Process {
        id: loadHistoryProcess
        command: [
            "/usr/bin/sh", "-c",
            "if [ -f \"$1\" ]; then cat \"$1\"; fi",
            "--",
            root.historyPath
        ]
        stdout: StdioCollector {
            onStreamFinished: root._applyHistoryJson(this.text)
        }
        onExited: function() {
            root._historyLoaded = true;
            root.loading = false;
            if (root._earlyCaptured.length > 0) {
                const pending = root._earlyCaptured.slice();
                root._earlyCaptured = [];
                for (let i = 0; i < pending.length; i++)
                    root._recordText(pending[i], false);
                root._saveHistory();
            } else if (root._pendingSave) {
                root._pendingSave = false;
                root._saveHistory();
            }
        }
    }

    Process {
        id: saveHistoryProcess
        command: ["python3", "-c", root._saveScript, root.historyPath]
        stdinEnabled: true
        onStarted: {
            if (root._pendingWriteLine.length > 0) {
                saveHistoryProcess.write(root._pendingWriteLine);
                root._pendingWriteLine = "";
            }
        }
        onExited: function() {
            if (root._pendingSave) {
                root._pendingSave = false;
                root._saveHistory();
            }
        }
    }

    function _maxItems() {
        return Math.max(1, Number(Config.clipboardMaxItems) || 50);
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

    function _makeEntry(text, index) {
        const value = String(text || "");
        const lines = value.replace(/\r\n/g, "\n").split("\n").length;
        return {
            index: index,
            text: value,
            textNorm: root._normalize(value),
            preview: root._buildPreview(value),
            lineCount: lines,
            charCount: value.length
        };
    }

    function _reindex(list) {
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            out.push({
                index: i,
                text: it.text,
                textNorm: it.textNorm,
                preview: it.preview,
                lineCount: it.lineCount,
                charCount: it.charCount
            });
        }
        return out;
    }

    function _loadHistory() {
        if (loadHistoryProcess.running)
            return;
        root.loading = true;
        loadHistoryProcess.running = true;
    }

    function _applyHistoryJson(rawText) {
        if (!rawText || rawText.trim().length === 0) {
            root.items = [];
            return;
        }
        try {
            const parsed = JSON.parse(rawText);
            const rawList = Array.isArray(parsed)
                ? parsed
                : (parsed && Array.isArray(parsed.items) ? parsed.items : []);
            const limit = root._maxItems();
            const out = [];
            let prev = null;

            for (let i = 0; i < rawList.length && out.length < limit; i++) {
                const value = String(rawList[i] !== undefined && rawList[i] !== null ? rawList[i] : "");
                if (value.trim().length === 0)
                    continue;
                if (prev !== null && value === prev)
                    continue;
                prev = value;
                out.push(root._makeEntry(value, out.length));
            }

            root.items = out;
        } catch (err) {
            // Si el JSON está corrupto, iniciar con historial vacío sin romper la shell
            root.items = [];
        }
    }

    function _saveHistory() {
        if (!root._historyLoaded) {
            root._pendingSave = true;
            return;
        }
        if (saveHistoryProcess.running) {
            root._pendingSave = true;
            return;
        }
        const texts = [];
        for (let i = 0; i < root.items.length; i++)
            texts.push(root.items[i].text);
        root._pendingWriteLine = JSON.stringify(texts) + "\n";
        saveHistoryProcess.running = true;
    }

    function _handleWatchLine(line) {
        if (!line || line.trim().length === 0)
            return;
        try {
            const msg = JSON.parse(line);
            if (!msg || typeof msg !== "object")
                return;
            if (msg.state === "nil" || msg.state === "sensitive")
                return;
            const value = String(msg.text || "");
            if (value.trim().length === 0)
                return;

            // Ignorar el eco de wl-copy disparado desde el propio Launcher
            if (root._internalCopyText.length > 0 && value === root._internalCopyText) {
                const elapsed = Date.now() - root._internalCopyTimestamp;
                if (elapsed < 3000) {
                    root._internalCopyText = "";
                    return;
                }
            }

            if (!root._historyLoaded) {
                const ec = root._earlyCaptured.slice();
                if (ec.length === 0 || ec[ec.length - 1] !== value) {
                    ec.push(value);
                    root._earlyCaptured = ec;
                }
                return;
            }

            root._recordText(value, true);
        } catch (err) {
            // Ignora líneas malformadas sin ensuciar logs
        }
    }

    function _recordText(value, persist) {
        if (!value || value.trim().length === 0)
            return false;

        // Ignorar duplicado consecutivo
        if (root.items.length > 0 && root.items[0].text === value)
            return false;

        const limit = root._maxItems();
        const next = [root._makeEntry(value, 0)];
        for (let i = 0; i < root.items.length && next.length < limit; i++)
            next.push(root.items[i]);

        root.items = root._reindex(next);
        if (persist)
            root._saveHistory();
        return true;
    }

    function _startWatcher() {
        if (root._shuttingDown || watchProcess.running)
            return;
        const waylandDisplay = String(Quickshell.env("WAYLAND_DISPLAY") || "").trim();
        if (waylandDisplay.length === 0) {
            root.available = false;
            watchRetryTimer.interval = root._watchRetryMs;
            watchRetryTimer.restart();
            return;
        }
        watchProcess.running = true;
    }

    function refresh() {
        root._watchRetryMs = 1500;
        watchRetryTimer.stop();
        root._startWatcher();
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
        const value = String(text);
        root._internalCopyText = value;
        root._internalCopyTimestamp = Date.now();

        // Promover al inicio sin duplicar la entrada en el historial
        const limit = root._maxItems();
        const next = [root._makeEntry(value, 0)];
        for (let i = 0; i < root.items.length && next.length < limit; i++) {
            if (root.items[i].text === value)
                continue;
            next.push(root.items[i]);
        }
        root.items = root._reindex(next);
        root._saveHistory();

        // "--" evita que textos que empiezan con "-" se interpreten como flags
        Quickshell.execDetached(["wl-copy", "--", value]);
    }

    // Copia directa con wl-copy sin contaminar el historial (usado por selector de emojis)
    function copyEphemeral(text) {
        if (!text || text.length === 0)
            return;
        const value = String(text);
        root._internalCopyText = value;
        root._internalCopyTimestamp = Date.now();
        Quickshell.execDetached(["wl-copy", "--", value]);
    }

    function removeItem(index) {
        const idx = Number(index);
        if (!isFinite(idx) || idx < 0 || idx >= root.items.length)
            return;
        const next = [];
        for (let i = 0; i < root.items.length; i++) {
            if (i !== idx)
                next.push(root.items[i]);
        }
        root.items = root._reindex(next);
        root._saveHistory();
    }

    function clearHistory() {
        root._internalCopyText = "";
        root.items = [];
        root._earlyCaptured = [];
        root._saveHistory();
        Quickshell.execDetached(["wl-copy", "--clear"]);
    }
}
