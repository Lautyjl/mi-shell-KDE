pragma Singleton

import QtQuick
import Quickshell
import "../config"

Singleton {
    id: root

    property bool connected: false
    property bool recording: false
    property bool paused: false
    property real recordTimeMs: 0
    property real displayTimeMs: 0
    property bool authError: false
    property string errorCode: ""

    readonly property bool isActive: root.recording || root.paused
    readonly property string elapsedText: root.formatDuration(root.displayTimeMs)
    readonly property string statusText: {
        if (!Config.enableObsControl)
            return "Desactivado";
        if (root.authError)
            return "Error de contraseña";
        if (root.connected)
            return "Conectado";
        return "OBS cerrado";
    }

    Component.onCompleted: {
        if (Config.userConfigLoaded && WindowService.bridgeRunning)
            root.syncConfig();
    }

    Connections {
        target: WindowService
        function onObsReceived(data) {
            root._applyState(data);
        }
        function onBridgeStarted() {
            syncDebounceTimer.restart();
        }
    }

    Connections {
        target: Config
        function onUserConfigLoadedChanged() {
            if (Config.userConfigLoaded)
                root.syncConfig();
        }
        function onEnableObsControlChanged() { syncDebounceTimer.restart(); }
        function onObsHostChanged() { syncDebounceTimer.restart(); }
        function onObsPortChanged() { syncDebounceTimer.restart(); }
        function onObsPasswordChanged() { syncDebounceTimer.restart(); }
    }

    Timer {
        id: syncDebounceTimer
        interval: 160
        repeat: false
        onTriggered: root.syncConfig()
    }

    // Reloj local de 1 s para el cronómetro mientras OBS graba sin generar tráfico IPC
    Timer {
        id: elapsedTickTimer
        interval: 1000
        repeat: true
        running: Config.enableObsControl && root.connected && root.recording && !root.paused
        onTriggered: root.displayTimeMs = root.displayTimeMs + 1000
    }

    function _applyState(data) {
        if (!data || typeof data !== "object")
            return;
        root.connected = Boolean(data.connected);
        root.recording = Boolean(data.recording);
        root.paused = Boolean(data.paused);
        const err = String(data.error || "");
        root.errorCode = err;
        root.authError = (err === "auth");
        const ms = Number(data.recordTimeMs);
        const safeMs = (isFinite(ms) && ms >= 0) ? ms : 0;
        root.recordTimeMs = safeMs;
        root.displayTimeMs = safeMs;
    }

    function formatDuration(ms) {
        const totalSec = Math.max(0, Math.floor((Number(ms) || 0) / 1000));
        const hours = Math.floor(totalSec / 3600);
        const minutes = Math.floor((totalSec % 3600) / 60);
        const seconds = totalSec % 60;
        const mm = String(minutes).padStart(2, "0");
        const ss = String(seconds).padStart(2, "0");
        if (hours > 0)
            return `${hours}:${mm}:${ss}`;
        return `${mm}:${ss}`;
    }

    function syncConfig() {
        WindowService.sendObsCommand({
            action: "obs_config",
            host: Config.obsHost,
            port: Config.obsPort,
            password: Config.obsPassword,
            enabled: Config.enableObsControl
        });
    }

    function toggleRecord() {
        if (!Config.enableObsControl || !root.connected)
            return;
        WindowService.sendObsCommand({ action: "obs_toggle_record" });
    }

    function togglePause() {
        if (!Config.enableObsControl || !root.connected)
            return;
        WindowService.sendObsCommand({ action: "obs_toggle_pause" });
    }

    function stopRecord() {
        if (!Config.enableObsControl || !root.connected)
            return;
        WindowService.sendObsCommand({ action: "obs_stop_record" });
    }
}
