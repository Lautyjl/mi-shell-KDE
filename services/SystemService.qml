pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import "../config"
import "../theme"

Singleton {
    id: root

    // --- Métricas de hardware (recibidas desde el bridge nativo en Rust, cero polling en QML) ---
    property bool telemetryAvailable: false
    property int cpuUsage: 0
    property bool hasCpuTemp: false
    property real cpuTempC: 0

    property int ramUsage: 0
    property real ramUsedMb: 0
    property real ramTotalMb: 0
    property real ramUsedGb: 0
    property real ramTotalGb: 0

    property bool gpuAvailable: false
    property bool hasGpuUsage: false
    property int gpuUsage: 0
    property bool hasGpuTempEdge: false
    property real gpuTempEdgeC: 0
    property bool hasGpuTempJunction: false
    property real gpuTempJunctionC: 0
    property bool hasGpuFanRpm: false
    property int gpuFanRpm: 0

    property bool vramAvailable: false
    property int vramUsage: 0
    property real vramUsedMb: 0
    property real vramTotalMb: 0
    property real vramUsedGb: 0
    property real vramTotalGb: 0

    // Historial en tiempo real (~30 muestras) para gráficos livianos en HardwarePopup y Hub
    readonly property int maxHistorySamples: Theme.hardwareHistoryMaxSamples
    property var cpuHistory: []
    property var ramHistory: []
    property var gpuHistory: []
    property var vramHistory: []
    property int historyVersion: 0

    // --- Tiempo de actividad (lectura liviana directa de /proc/uptime sin subprocesos) ---
    property int uptimeSeconds: 0
    readonly property string uptimeText: {
        const totalSec = Math.max(0, Math.floor(root.uptimeSeconds));
        const totalMin = Math.floor(totalSec / 60);
        const days = Math.floor(totalMin / 1440);
        const hours = Math.floor((totalMin % 1440) / 60);
        const mins = totalMin % 60;
        if (days > 0)
            return `Activo ${days} d ${hours} h`;
        if (hours > 0)
            return `Activo ${hours} h ${mins} min`;
        return `Activo ${mins} min`;
    }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        preload: true
        printErrors: false
        onLoaded: root._parseUptime(uptimeFile.text())
    }

    function _parseUptime(rawText) {
        const s = String(rawText || "").trim();
        if (s.length === 0)
            return;
        const first = s.split(/\s+/)[0];
        const val = parseFloat(first);
        if (isFinite(val) && val >= 0)
            root.uptimeSeconds = Math.floor(val);
    }

    function refreshUptime() {
        uptimeFile.reload();
    }

    Connections {
        target: WindowService
        function onTelemetryReceived(data) {
            root._applyTelemetry(data);
        }
    }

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

    function _pushHistorySample(arr, value) {
        const clamped = Math.max(0, Math.min(100, Number(value) || 0));
        const next = arr ? arr.slice() : [];
        next.push(clamped);
        const cap = Math.max(10, root.maxHistorySamples);
        if (next.length > cap)
            next.splice(0, next.length - cap);
        return next;
    }

    function _applyTelemetry(data) {
        if (!data || typeof data !== "object")
            return;

        root.telemetryAvailable = true;

        if (typeof data.cpuUsage === "number")
            root.cpuUsage = Math.max(0, Math.min(100, Math.round(data.cpuUsage)));
        if (typeof data.cpuTempC === "number" && isFinite(data.cpuTempC) && data.cpuTempC > 0) {
            root.cpuTempC = data.cpuTempC;
            root.hasCpuTemp = true;
        } else {
            root.hasCpuTemp = false;
        }

        if (typeof data.ramUsage === "number")
            root.ramUsage = Math.max(0, Math.min(100, Math.round(data.ramUsage)));
        if (typeof data.ramUsedMb === "number")
            root.ramUsedMb = data.ramUsedMb;
        if (typeof data.ramTotalMb === "number")
            root.ramTotalMb = data.ramTotalMb;
        if (typeof data.ramUsedGb === "number")
            root.ramUsedGb = data.ramUsedGb;
        if (typeof data.ramTotalGb === "number")
            root.ramTotalGb = data.ramTotalGb;

        root.gpuAvailable = Boolean(data.gpuAvailable);
        if (typeof data.gpuUsage === "number" && isFinite(data.gpuUsage)) {
            root.gpuUsage = Math.max(0, Math.min(100, Math.round(data.gpuUsage)));
            root.hasGpuUsage = true;
        } else {
            root.gpuUsage = 0;
            root.hasGpuUsage = false;
        }
        if (typeof data.gpuTempEdgeC === "number" && isFinite(data.gpuTempEdgeC) && data.gpuTempEdgeC > 0) {
            root.gpuTempEdgeC = data.gpuTempEdgeC;
            root.hasGpuTempEdge = true;
        } else {
            root.hasGpuTempEdge = false;
        }
        if (typeof data.gpuTempJunctionC === "number" && isFinite(data.gpuTempJunctionC) && data.gpuTempJunctionC > 0) {
            root.gpuTempJunctionC = data.gpuTempJunctionC;
            root.hasGpuTempJunction = true;
        } else {
            root.hasGpuTempJunction = false;
        }
        if (typeof data.gpuFanRpm === "number" && isFinite(data.gpuFanRpm) && data.gpuFanRpm >= 0) {
            root.gpuFanRpm = Math.round(data.gpuFanRpm);
            root.hasGpuFanRpm = true;
        } else {
            root.hasGpuFanRpm = false;
        }

        root.vramAvailable = Boolean(data.vramAvailable);
        if (root.vramAvailable) {
            if (typeof data.vramUsage === "number")
                root.vramUsage = Math.max(0, Math.min(100, Math.round(data.vramUsage)));
            if (typeof data.vramUsedMb === "number")
                root.vramUsedMb = data.vramUsedMb;
            if (typeof data.vramTotalMb === "number")
                root.vramTotalMb = data.vramTotalMb;
            if (typeof data.vramUsedGb === "number")
                root.vramUsedGb = data.vramUsedGb;
            if (typeof data.vramTotalGb === "number")
                root.vramTotalGb = data.vramTotalGb;
        } else {
            root.vramUsage = 0;
            root.vramUsedMb = 0;
            root.vramTotalMb = 0;
            root.vramUsedGb = 0;
            root.vramTotalGb = 0;
        }

        root.cpuHistory = root._pushHistorySample(root.cpuHistory, root.cpuUsage);
        root.ramHistory = root._pushHistorySample(root.ramHistory, root.ramUsage);
        if (root.hasGpuUsage)
            root.gpuHistory = root._pushHistorySample(root.gpuHistory, root.gpuUsage);
        if (root.vramAvailable)
            root.vramHistory = root._pushHistorySample(root.vramHistory, root.vramUsage);
        root.historyVersion = root.historyVersion + 1;
    }

    function formatMemoryPair(usedMb, totalMb, usedGb, totalGb) {
        if (totalGb >= 1.0)
            return `${usedGb.toFixed(1)} / ${totalGb.toFixed(1)} GiB`;
        if (totalMb > 0)
            return `${Math.round(usedMb)} / ${Math.round(totalMb)} MiB`;
        return "--";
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

    function logoutSession() {
        Quickshell.execDetached(["qdbus-qt6", "org.kde.Shutdown", "/Shutdown", "logout"]);
    }

    function rebootSystem() {
        Quickshell.execDetached(["systemctl", "reboot"]);
    }

    function powerOffSystem() {
        Quickshell.execDetached(["systemctl", "poweroff"]);
    }
}
