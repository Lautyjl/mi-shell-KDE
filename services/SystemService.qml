pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import "../config"

Singleton {
    id: root

    // --- Métricas de sistema (CPU y RAM) ---
    property int cpuUsage: 0
    property int ramUsage: 0
    property real ramUsedGb: 0
    property real ramTotalGb: 0

    property double _prevCpuTotal: 0
    property double _prevCpuIdle: 0

    // --- Audio (PipeWire) ---
    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property bool audioAvailable: audioSink !== null && audioSink.audio !== null
    readonly property real volume: audioAvailable ? audioSink.audio.volume : 0
    readonly property int volumePercent: Math.round(Math.max(0, Math.min(Config.maxVolume, volume)) * 100)
    readonly property bool isMuted: audioAvailable ? audioSink.audio.muted : false

    PwObjectTracker {
        objects: root.audioSink ? [root.audioSink] : []
    }

    // --- Ventana activa (Wayland Toplevel con fallback limpio para KWin) ---
    readonly property var activeToplevel: ToplevelManager.activeToplevel
    readonly property string activeWindowTitle: {
        if (!activeToplevel)
            return Config.fallbackWindowTitle;
        const title = (activeToplevel.title || "").trim();
        if (title.length > 0)
            return title;
        const appId = (activeToplevel.appId || "").trim();
        if (appId.length > 0)
            return appId;
        return Config.fallbackWindowTitle;
    }
    readonly property bool hasLiveWindowTitle: activeToplevel !== null && ((activeToplevel.title || "").trim().length > 0 || (activeToplevel.appId || "").trim().length > 0)

    // --- Lectura periódica de CPU (/proc/stat) y RAM (/proc/meminfo) ---
    Process {
        id: statsProcess
        command: ["/usr/bin/sh", "-c", "head -n 1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: root._parseStats(this.text)
        }
    }

    Timer {
        interval: Math.max(500, Config.statsIntervalMs)
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!statsProcess.running)
                statsProcess.running = true;
        }
    }

    function _parseStats(rawText) {
        if (!rawText)
            return;
        const lines = rawText.trim().split("\n");
        let memTotalKb = 0;
        let memAvailableKb = 0;

        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line.startsWith("cpu ")) {
                const parts = line.split(/\s+/);
                if (parts.length >= 5) {
                    const user = Number(parts[1]) || 0;
                    const nice = Number(parts[2]) || 0;
                    const sys = Number(parts[3]) || 0;
                    const idle = Number(parts[4]) || 0;
                    const iowait = Number(parts[5]) || 0;
                    const irq = Number(parts[6]) || 0;
                    const softirq = Number(parts[7]) || 0;
                    const steal = Number(parts[8]) || 0;

                    const idleAll = idle + iowait;
                    const total = user + nice + sys + idleAll + irq + softirq + steal;

                    if (root._prevCpuTotal > 0 && total > root._prevCpuTotal) {
                        const diffTotal = total - root._prevCpuTotal;
                        const diffIdle = idleAll - root._prevCpuIdle;
                        const usage = (1.0 - (diffIdle / diffTotal)) * 100.0;
                        root.cpuUsage = Math.max(0, Math.min(100, Math.round(usage)));
                    }

                    root._prevCpuTotal = total;
                    root._prevCpuIdle = idleAll;
                }
            } else if (line.startsWith("MemTotal:")) {
                const match = line.match(/\d+/);
                if (match)
                    memTotalKb = Number(match[0]);
            } else if (line.startsWith("MemAvailable:")) {
                const match = line.match(/\d+/);
                if (match)
                    memAvailableKb = Number(match[0]);
            }
        }

        if (memTotalKb > 0) {
            const usedKb = Math.max(0, memTotalKb - memAvailableKb);
            root.ramTotalGb = memTotalKb / 1048576.0;
            root.ramUsedGb = usedKb / 1048576.0;
            root.ramUsage = Math.max(0, Math.min(100, Math.round((usedKb / memTotalKb) * 100)));
        }
    }

    // --- Controles de audio ---
    function toggleMute() {
        if (root.audioAvailable) {
            root.audioSink.audio.muted = !root.audioSink.audio.muted;
        } else {
            Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
        }
    }

    function adjustVolume(delta) {
        if (root.audioAvailable) {
            const next = Math.max(0, Math.min(Config.maxVolume, root.audioSink.audio.volume + delta));
            root.audioSink.audio.volume = next;
            if (next > 0 && root.audioSink.audio.muted)
                root.audioSink.audio.muted = false;
        } else {
            const pct = Math.round(Math.abs(delta) * 100);
            const dir = delta >= 0 ? "+" : "-";
            Quickshell.execDetached(["wpctl", "set-volume", "-l", String(Config.maxVolume), "@DEFAULT_AUDIO_SINK@", `${pct}%${dir}`]);
        }
    }

    // --- Acciones de escritorio y sesión ---
    function openLauncher() {
        Quickshell.execDetached(["qdbus-qt6", "org.kde.krunner", "/App", "display"]);
    }

    function lockSession() {
        Quickshell.execDetached(["loginctl", "lock-session"]);
    }

    function rebootSystem() {
        Quickshell.execDetached(["systemctl", "reboot"]);
    }

    function powerOffSystem() {
        Quickshell.execDetached(["systemctl", "poweroff"]);
    }
}
