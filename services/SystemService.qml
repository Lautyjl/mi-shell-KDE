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

    // --- Audio (PipeWire): salida y micrófono ---
    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property bool audioAvailable: audioSink !== null && audioSink.audio !== null
    readonly property real volume: audioAvailable ? audioSink.audio.volume : 0
    readonly property int volumePercent: Math.round(Math.max(0, Math.min(Config.maxVolume, volume)) * 100)
    readonly property bool isMuted: audioAvailable ? audioSink.audio.muted : false
    readonly property string audioSinkLabel: root._nodeLabel(root.audioSink, "Sin salida")

    readonly property var audioSource: Pipewire.defaultAudioSource
    readonly property bool micAvailable: audioSource !== null && audioSource.audio !== null
    readonly property real micVolume: micAvailable ? audioSource.audio.volume : 0
    readonly property int micVolumePercent: Math.round(Math.max(0, Math.min(Config.maxVolume, micVolume)) * 100)
    readonly property bool isMicMuted: micAvailable ? audioSource.audio.muted : false
    readonly property string audioSourceLabel: root._nodeLabel(root.audioSource, "Sin micrófono")

    readonly property var _allNodes: Pipewire.nodes.values || []

    readonly property var outputDevices: {
        const nodes = root._allNodes;
        const defaultId = root.audioSink ? root.audioSink.id : -1;
        const out = [];
        for (let i = 0; i < nodes.length; i++) {
            const node = nodes[i];
            if (!node || node.isStream || !node.isSink || node.audio === null)
                continue;
            const nodeName = String(node.name || "");
            if (nodeName.endsWith(".monitor"))
                continue;
            out.push({
                id: node.id,
                name: nodeName,
                label: root._nodeLabel(node, "Salida de audio"),
                isDefault: node.id === defaultId,
                node: node
            });
        }
        return out;
    }

    readonly property var inputDevices: {
        const nodes = root._allNodes;
        const defaultId = root.audioSource ? root.audioSource.id : -1;
        const out = [];
        for (let i = 0; i < nodes.length; i++) {
            const node = nodes[i];
            if (!node || node.isStream || node.isSink || node.audio === null)
                continue;
            const nodeName = String(node.name || "");
            if (nodeName.endsWith(".monitor"))
                continue;
            out.push({
                id: node.id,
                name: nodeName,
                label: root._nodeLabel(node, "Entrada de audio"),
                isDefault: node.id === defaultId,
                node: node
            });
        }
        return out;
    }

    readonly property var _trackedAudioNodes: {
        const list = [];
        if (root.audioSink)
            list.push(root.audioSink);
        if (root.audioSource && root.audioSource !== root.audioSink)
            list.push(root.audioSource);
        return list;
    }

    PwObjectTracker {
        objects: root._trackedAudioNodes
    }

    function _nodeLabel(node, fallback) {
        if (!node)
            return fallback;
        const desc = String(node.description || "").trim();
        if (desc.length > 0)
            return desc;
        const nick = String(node.nickname || "").trim();
        if (nick.length > 0)
            return nick;
        const name = String(node.name || "").trim();
        return name.length > 0 ? name : fallback;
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

    // --- Controles de audio (salida y micrófono) ---
    function toggleMute() {
        if (root.audioAvailable) {
            root.audioSink.audio.muted = !root.audioSink.audio.muted;
        } else {
            Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
        }
    }

    function setVolume(value) {
        const clamped = Math.max(0, Math.min(Config.maxVolume, Number(value) || 0));
        if (root.audioAvailable) {
            root.audioSink.audio.volume = clamped;
            if (clamped > 0 && root.audioSink.audio.muted)
                root.audioSink.audio.muted = false;
        } else {
            const pct = Math.round(clamped * 100);
            Quickshell.execDetached(["wpctl", "set-volume", "-l", String(Config.maxVolume), "@DEFAULT_AUDIO_SINK@", `${pct}%`]);
        }
    }

    function adjustVolume(delta) {
        if (root.audioAvailable) {
            const raw = root.audioSink.audio.volume + delta;
            const rounded = Math.round(raw * 100) / 100;
            root.setVolume(rounded);
        } else {
            const pct = Math.round(Math.abs(delta) * 100);
            const dir = delta >= 0 ? "+" : "-";
            Quickshell.execDetached(["wpctl", "set-volume", "-l", String(Config.maxVolume), "@DEFAULT_AUDIO_SINK@", `${pct}%${dir}`]);
        }
    }

    function toggleMicMute() {
        if (root.micAvailable) {
            root.audioSource.audio.muted = !root.audioSource.audio.muted;
        } else {
            Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]);
        }
    }

    function setMicVolume(value) {
        const clamped = Math.max(0, Math.min(Config.maxVolume, Number(value) || 0));
        if (root.micAvailable) {
            root.audioSource.audio.volume = clamped;
            if (clamped > 0 && root.audioSource.audio.muted)
                root.audioSource.audio.muted = false;
        } else {
            const pct = Math.round(clamped * 100);
            Quickshell.execDetached(["wpctl", "set-volume", "-l", String(Config.maxVolume), "@DEFAULT_AUDIO_SOURCE@", `${pct}%`]);
        }
    }

    function adjustMicVolume(delta) {
        if (root.micAvailable) {
            root.setMicVolume(root.audioSource.audio.volume + delta);
        } else {
            const pct = Math.round(Math.abs(delta) * 100);
            const dir = delta >= 0 ? "+" : "-";
            Quickshell.execDetached(["wpctl", "set-volume", "-l", String(Config.maxVolume), "@DEFAULT_AUDIO_SOURCE@", `${pct}%${dir}`]);
        }
    }

    function setDefaultOutput(node) {
        if (!node)
            return;
        Pipewire.preferredDefaultAudioSink = node;
    }

    function setDefaultInput(node) {
        if (!node)
            return;
        Pipewire.preferredDefaultAudioSource = node;
    }

    // --- Acciones de escritorio y sesión ---
    function openLauncher() {
        Quickshell.execDetached(["qdbus-qt6", "org.kde.krunner", "/App", "display"]);
    }

    function openKdeEffects() {
        Quickshell.execDetached(["kcmshell6", "kcm_kwin_effects"]);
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
