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
    property string lastError: ""
    property bool busy: false
    property bool launching: false

    readonly property bool isActive: root.connected && (root.recording || root.paused)
    readonly property string elapsedText: root.formatDuration(root.displayTimeMs)
    readonly property string statusText: {
        if (!Config.enableObsControl)
            return "Desactivado";
        if (root.authError)
            return "Error de contraseña";
        if (root.connected)
            return "Conectado";
        if (root.launching)
            return "Iniciando OBS...";
        return "OBS cerrado";
    }

    // Respaldo aislado en app.slice si no existe el .desktop en AppsService
    readonly property string _launchObsScript:
        "import os, shutil, subprocess, sys, time\n" +
        "cmd = None\n" +
        "obs_bin = shutil.which('obs')\n" +
        "if obs_bin:\n" +
        "    cmd = [obs_bin]\n" +
        "else:\n" +
        "    fp = shutil.which('flatpak')\n" +
        "    if fp:\n" +
        "        rc = subprocess.run([fp, 'info', 'com.obsproject.Studio'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode\n" +
        "        if rc == 0:\n" +
        "            cmd = [fp, 'run', 'com.obsproject.Studio']\n" +
        "if not cmd:\n" +
        "    sys.exit(1)\n" +
        "sr = shutil.which('systemd-run')\n" +
        "xdg_rt = os.environ.get('XDG_RUNTIME_DIR', '')\n" +
        "dbus = os.environ.get('DBUS_SESSION_BUS_ADDRESS', '')\n" +
        "has_sock = bool(xdg_rt and os.path.exists(os.path.join(xdg_rt, 'systemd', 'private')))\n" +
        "if sr and (dbus or has_sock):\n" +
        "    unit = f'app-mi-shell-obs-{int(time.time() * 1000)}-{os.urandom(2).hex()}'\n" +
        "    cmd = [\n" +
        "        sr, '--user', '--scope', '--collect', '--quiet',\n" +
        "        '--slice=app.slice',\n" +
        "        f'--unit={unit}',\n" +
        "        '--description=OBS Studio',\n" +
        "        '--'\n" +
        "    ] + cmd\n" +
        "subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)\n"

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

    Timer {
        id: launchTimeoutTimer
        interval: 15000
        repeat: false
        onTriggered: root.launching = false
    }

    // Evita dobles clics accidentales que envíen dos toggles seguidos
    Timer {
        id: busyTimer
        interval: 350
        repeat: false
        onTriggered: root.busy = false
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
        const nextConnected = Boolean(data.connected);
        const nextRecording = nextConnected && Boolean(data.recording);
        const nextPaused = nextRecording && Boolean(data.paused);
        const err = String(data.error || "");
        const nextLastError = nextConnected ? String(data.lastError || "") : "";
        const ms = Number(data.recordTimeMs);
        const safeMs = (nextRecording && isFinite(ms) && ms >= 0) ? ms : 0;
        const stateChanged = (
            nextConnected !== root.connected
            || nextRecording !== root.recording
            || nextPaused !== root.paused
            || nextLastError !== root.lastError
        );

        root.connected = nextConnected;
        root.recording = nextRecording;
        root.paused = nextPaused;
        root.errorCode = err;
        root.authError = (err === "auth");
        root.lastError = nextLastError;

        if (root.busy && (!nextConnected || stateChanged)) {
            busyTimer.stop();
            root.busy = false;
        }

        if (nextConnected) {
            root.launching = false;
            launchTimeoutTimer.stop();
        }

        if (!nextConnected || !nextRecording) {
            elapsedTickTimer.stop();
            root.recordTimeMs = 0;
            root.displayTimeMs = 0;
            return;
        }

        root.recordTimeMs = safeMs;
        root.displayTimeMs = safeMs;
        if (nextPaused)
            elapsedTickTimer.stop();
        else
            elapsedTickTimer.restart();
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

    function _dispatchControl(action) {
        if (!Config.enableObsControl || !root.connected || root.busy)
            return;
        root.busy = true;
        busyTimer.restart();
        if (!WindowService.sendObsCommand({ action: action })) {
            busyTimer.stop();
            root.busy = false;
        }
    }

    function toggleRecord() {
        root._dispatchControl("obs_toggle_record");
    }

    function togglePause() {
        root._dispatchControl("obs_toggle_pause");
    }

    function launchObs() {
        if (!Config.enableObsControl || root.connected || root.launching)
            return;
        root.launching = true;
        launchTimeoutTimer.restart();

        const obsApp = AppsService.findById("obs") || AppsService.findById("com.obsproject.Studio");
        if (obsApp) {
            AppsService.launch(obsApp);
            return;
        }
        Quickshell.execDetached(["python3", "-c", root._launchObsScript]);
    }

    function stopRecord() {
        if (!Config.enableObsControl || !root.connected)
            return;
        // Detener nunca debe quedar bloqueado por busy ni por el temporizador anti-rebote
        busyTimer.stop();
        root.busy = false;
        WindowService.sendObsCommand({ action: "obs_stop_record" });
    }
}
