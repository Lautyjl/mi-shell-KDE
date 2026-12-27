pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // --- Perfiles de energía (tuned-ppd / UPower PowerProfiles vía D-Bus) ---
    property bool powerProfilesAvailable: false
    property var powerProfiles: []
    property string activePowerProfile: ""
    property bool powerBusy: false

    readonly property string activePowerProfileLabel: root.powerProfileLabel(root.activePowerProfile)

    // --- Luz nocturna de KDE Plasma (KWin D-Bus + kwriteconfig6) ---
    property bool nightLightAvailable: false
    property bool nightLightEnabled: false
    property bool nightLightRunning: false
    property int nightLightTemperature: 0
    property bool nightLightBusy: false

    // --- Mantener despierto (systemd-inhibit limpio) ---
    property bool keepAwake: false

    Component.onCompleted: root.refresh()
    Component.onDestruction: root.setKeepAwake(false)

    // Refresco liviano solo cada 30s + al abrir Ajustes Rápidos
    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    // Refresco de confirmación por si KWin tarda en aplicar la transición
    Timer {
        id: nightLightRefreshTimer
        interval: 450
        repeat: false
        onTriggered: {
            root.refreshNightLight();
            if (root.nightLightBusy)
                root.nightLightBusy = false;
        }
    }

    Timer {
        id: powerRefreshTimer
        interval: 250
        repeat: false
        onTriggered: root.refreshPowerProfile()
    }

    // Perfiles de energía vía D-Bus estándar (funciona con tuned-ppd en Fedora 45)
    Process {
        id: powerGetProcess
        command: [
            "busctl", "--system", "--json=short",
            "call", "org.freedesktop.UPower.PowerProfiles",
            "/org/freedesktop/UPower/PowerProfiles",
            "org.freedesktop.DBus.Properties", "GetAll",
            "s", "org.freedesktop.UPower.PowerProfiles"
        ]
        stdout: StdioCollector {
            onStreamFinished: root._parsePowerProfiles(this.text)
        }
        onExited: function(exitCode) {
            if (exitCode !== 0) {
                root.powerProfilesAvailable = false;
                root.powerProfiles = [];
            }
        }
    }

    Process {
        id: powerSetProcess
        onExited: function() {
            root.powerBusy = false;
            powerRefreshTimer.restart();
        }
    }

    // Estado de Luz nocturna desde KWin
    Process {
        id: nightLightGetProcess
        command: [
            "busctl", "--user", "--json=short",
            "call", "org.kde.KWin",
            "/org/kde/KWin/NightLight",
            "org.freedesktop.DBus.Properties", "GetAll",
            "s", "org.kde.KWin.NightLight"
        ]
        stdout: StdioCollector {
            onStreamFinished: root._parseNightLight(this.text)
        }
        onExited: function(exitCode) {
            if (exitCode !== 0)
                root.nightLightAvailable = false;
        }
    }

    Process {
        id: nightLightToggleProcess
        onExited: function() {
            nightLightRefreshTimer.restart();
        }
    }

    // Inhibición de suspensión/inactividad (se libera al desactivar o cerrar la shell)
    Process {
        id: inhibitProcess
        command: [
            "systemd-inhibit",
            "--what=idle:sleep",
            "--who=mi-shell-KDE",
            "--why=Mantener despierto activo desde Ajustes Rápidos",
            "--mode=block",
            "sleep", "infinity"
        ]
        onExited: function(exitCode, exitStatus) {
            if (root.keepAwake && exitStatus === 0 && exitCode !== 0) // QProcess::NormalExit
                root.keepAwake = false;
        }
    }

    function powerProfileLabel(profile) {
        switch (String(profile || "")) {
        case "power-saver":
            return "Ahorro";
        case "balanced":
            return "Equilibrado";
        case "performance":
            return "Rendimiento";
        default:
            return root.powerProfilesAvailable ? "Equilibrado" : "No disponible";
        }
    }

    function _parsePowerProfiles(rawText) {
        if (!rawText || rawText.trim().length === 0) {
            root.powerProfilesAvailable = false;
            return;
        }
        try {
            const parsed = JSON.parse(rawText);
            const props = (parsed && Array.isArray(parsed.data) && parsed.data.length > 0)
                ? parsed.data[0]
                : null;
            if (!props) {
                root.powerProfilesAvailable = false;
                return;
            }

            const activeObj = props.ActiveProfile;
            if (activeObj && typeof activeObj.data === "string")
                root.activePowerProfile = activeObj.data;

            const list = [];
            const profilesObj = props.Profiles;
            if (profilesObj && Array.isArray(profilesObj.data)) {
                for (let i = 0; i < profilesObj.data.length; i++) {
                    const entry = profilesObj.data[i];
                    if (entry && entry.Profile && typeof entry.Profile.data === "string")
                        list.push(entry.Profile.data);
                }
            }

            root.powerProfiles = list;
            root.powerProfilesAvailable = list.length > 0;
        } catch (err) {
            root.powerProfilesAvailable = false;
        }
    }

    function _parseNightLight(rawText) {
        if (!rawText || rawText.trim().length === 0) {
            root.nightLightAvailable = false;
            return;
        }
        try {
            const parsed = JSON.parse(rawText);
            const props = (parsed && Array.isArray(parsed.data) && parsed.data.length > 0)
                ? parsed.data[0]
                : null;
            if (!props) {
                root.nightLightAvailable = false;
                return;
            }

            root.nightLightAvailable = props.available ? Boolean(props.available.data) : false;
            root.nightLightEnabled = props.enabled ? Boolean(props.enabled.data) : false;
            root.nightLightRunning = props.running ? Boolean(props.running.data) : false;
            root.nightLightTemperature = props.currentTemperature
                ? (Number(props.currentTemperature.data) || 0)
                : 0;
        } catch (err) {
            root.nightLightAvailable = false;
        }
    }

    function refreshPowerProfile() {
        if (!powerGetProcess.running)
            powerGetProcess.running = true;
    }

    function refreshNightLight() {
        if (!nightLightGetProcess.running)
            nightLightGetProcess.running = true;
    }

    function refresh() {
        root.refreshPowerProfile();
        root.refreshNightLight();
    }

    function setPowerProfile(profile) {
        if (!root.powerProfilesAvailable || root.powerBusy || !profile)
            return;
        const target = String(profile);
        root.powerBusy = true;
        root.activePowerProfile = target;
        powerSetProcess.command = [
            "busctl", "--system", "set-property",
            "org.freedesktop.UPower.PowerProfiles",
            "/org/freedesktop/UPower/PowerProfiles",
            "org.freedesktop.UPower.PowerProfiles",
            "ActiveProfile", "s", target
        ];
        powerSetProcess.running = true;
    }

    function cyclePowerProfile() {
        const list = root.powerProfiles;
        if (!root.powerProfilesAvailable || list.length <= 1 || root.powerBusy)
            return;
        const idx = list.indexOf(root.activePowerProfile);
        const nextIdx = (idx >= 0 ? idx + 1 : 0) % list.length;
        root.setPowerProfile(list[nextIdx]);
    }

    function toggleNightLight() {
        if (!root.nightLightAvailable || root.nightLightBusy)
            return;
        const next = !root.nightLightEnabled;
        root.nightLightBusy = true;
        root.nightLightEnabled = next;

        // KWin 6.8.4 recarga NightLight vía KConfigWatcher (señal D-Bus de kwriteconfig6 --notify),
        // no con `qdbus-qt6 org.kde.KWin /KWin reconfigure`.
        // Además, kwriteconfig6 --notify solo emite si el valor cambia en kwinrc, por eso
        // forzamos cambio real si kwinrc quedó desincronizado respecto a KWin en ejecución.
        const script = next
            ? "DAY=$(kreadconfig6 --file kwinrc --group NightColor --key DayTemperature); " +
              "NIGHT=$(kreadconfig6 --file kwinrc --group NightColor --key NightTemperature); " +
              "CUR=$(kreadconfig6 --file kwinrc --group NightColor --key Active); " +
              "case \"$DAY\" in ''|*[!0-9]*) DAY=6500;; esac; " +
              "case \"$NIGHT\" in ''|*[!0-9]*) NIGHT=0;; esac; " +
              "if [ \"$NIGHT\" -le 0 ] || [ \"$NIGHT\" -ge \"$DAY\" ]; then " +
              "  kwriteconfig6 --file kwinrc --group NightColor --key NightTemperature --type int --notify 3800; " +
              "fi; " +
              "kwriteconfig6 --file kwinrc --group NightColor --key Mode --notify Constant; " +
              "if [ \"$CUR\" = \"true\" ]; then " +
              "  kwriteconfig6 --file kwinrc --group NightColor --key Active --type bool --notify false; " +
              "  sleep 0.05; " +
              "fi; " +
              "kwriteconfig6 --file kwinrc --group NightColor --key Active --type bool --notify true"
            : "CUR=$(kreadconfig6 --file kwinrc --group NightColor --key Active); " +
              "if [ \"$CUR\" = \"false\" ]; then " +
              "  kwriteconfig6 --file kwinrc --group NightColor --key Active --type bool --notify true; " +
              "  sleep 0.05; " +
              "fi; " +
              "kwriteconfig6 --file kwinrc --group NightColor --key Active --type bool --notify false";

        nightLightToggleProcess.command = ["/usr/bin/sh", "-c", script];
        nightLightToggleProcess.running = true;
    }

    function setKeepAwake(enabled) {
        const next = Boolean(enabled);
        root.keepAwake = next;
        if (next) {
            if (!inhibitProcess.running)
                inhibitProcess.running = true;
        } else {
            if (inhibitProcess.running)
                inhibitProcess.running = false;
        }
    }

    function toggleKeepAwake() {
        root.setKeepAwake(!root.keepAwake);
    }
}
