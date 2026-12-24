pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Singleton {
    id: root

    readonly property int barCount: 16
    readonly property int miniBarCount: 5
    readonly property int framerate: 35

    property bool available: false
    property bool checkCompleted: false
    property var levels: root._zeroArray(root.barCount)
    property var miniLevels: root._zeroArray(root.miniBarCount)
    property int _retryCount: 0
    readonly property int _maxRetries: 3

    readonly property string configPath: {
        const xdg = Quickshell.env("XDG_RUNTIME_DIR");
        const base = (xdg && xdg.length > 0) ? xdg : "/tmp";
        return base + "/mi-shell-kde-cava.conf";
    }

    readonly property bool shouldRun: (
        root.available
        && Config.enableMusicVisualizer
        && MediaService.isPlaying
    )
    readonly property bool active: root.shouldRun && cavaProcess.running

    function _zeroArray(count) {
        const out = [];
        for (let i = 0; i < count; i++)
            out.push(0.0);
        return out;
    }

    function _resetLevels() {
        root.levels = root._zeroArray(root.barCount);
        root.miniLevels = root._zeroArray(root.miniBarCount);
    }

    function _computeMiniLevels(fullLevels) {
        const out = [];
        const srcLen = fullLevels.length;
        const dstLen = root.miniBarCount;
        if (srcLen === 0)
            return root._zeroArray(dstLen);
        // Tomar bandas útiles (evitando extremos casi vacíos)
        const start = Math.floor(srcLen * 0.06);
        const end = Math.max(start + dstLen, Math.floor(srcLen * 0.90));
        const span = Math.max(1, end - start);
        for (let i = 0; i < dstLen; i++) {
            const from = start + Math.floor((i * span) / dstLen);
            const to = Math.max(from + 1, start + Math.floor(((i + 1) * span) / dstLen));
            let sum = 0;
            let count = 0;
            for (let j = from; j < to && j < srcLen; j++) {
                sum += fullLevels[j];
                count += 1;
            }
            const avg = count > 0 ? (sum / count) : 0;
            out.push(Math.max(0.0, Math.min(1.0, avg)));
        }
        return out;
    }

    function _parseLine(rawLine) {
        const line = String(rawLine || "").trim();
        if (line.length === 0)
            return;
        const parts = line.split(";");
        const next = [];
        for (let i = 0; i < root.barCount; i++) {
            const val = i < parts.length ? Number(parts[i]) : 0;
            if (!Number.isFinite(val))
                next.push(0.0);
            else
                next.push(Math.max(0.0, Math.min(1.0, val / 100.0)));
        }
        root.levels = next;
        root.miniLevels = root._computeMiniLevels(next);
    }

    function _syncProcess() {
        if (root.shouldRun) {
            if (!cavaProcess.running && !writeConfigProcess.running)
                root._prepareAndStart();
        } else {
            retryTimer.stop();
            root._retryCount = 0;
            if (writeConfigProcess.running)
                writeConfigProcess.running = false;
            if (cavaProcess.running)
                cavaProcess.running = false;
            root._resetLevels();
        }
    }

    function _prepareAndStart() {
        const cfg = [
            "[general]",
            "framerate = " + root.framerate,
            "bars = " + root.barCount,
            "autosens = 1",
            "sensitivity = 100",
            "[output]",
            "method = raw",
            "raw_target = /dev/stdout",
            "data_format = ascii",
            "ascii_max_range = 100",
            "bar_delimiter = 59",
            "frame_delimiter = 10",
            "[smoothing]",
            "integral = 65",
            ""
        ].join("\n");

        writeConfigProcess.command = [
            "/usr/bin/sh", "-c",
            "printf '%s' \"$2\" > \"$1\"",
            "--",
            root.configPath,
            cfg
        ];
        writeConfigProcess.running = true;
    }

    Component.onCompleted: {
        detectProcess.running = true;
    }

    Component.onDestruction: {
        retryTimer.stop();
        if (writeConfigProcess.running)
            writeConfigProcess.running = false;
        if (cavaProcess.running)
            cavaProcess.running = false;
    }

    onShouldRunChanged: root._syncProcess()

    Process {
        id: detectProcess
        command: ["/usr/bin/sh", "-c", "command -v cava >/dev/null 2>&1"]
        onExited: function(exitCode) {
            root.available = (exitCode === 0);
            root.checkCompleted = true;
            root._syncProcess();
        }
    }

    Process {
        id: writeConfigProcess
        onExited: function(exitCode) {
            if (exitCode === 0 && root.shouldRun && !cavaProcess.running) {
                cavaProcess.command = ["cava", "-p", root.configPath];
                cavaProcess.running = true;
            }
        }
    }

    Process {
        id: cavaProcess
        stdout: SplitParser {
            onRead: function(line) {
                if (root.shouldRun)
                    root._parseLine(line);
            }
        }
        onExited: function() {
            root._resetLevels();
            if (root.shouldRun && root._retryCount < root._maxRetries) {
                root._retryCount += 1;
                retryTimer.restart();
            }
        }
    }

    Timer {
        id: retryTimer
        interval: 1500
        repeat: false
        onTriggered: root._syncProcess()
    }
}
