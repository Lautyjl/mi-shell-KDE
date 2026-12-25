pragma Singleton

import QtQuick
import Quickshell
import "../config"

Singleton {
    id: root

    // Estado público compartido entre OSD flotante e Isla Dinámica
    property bool active: false
    // "volume" | "mic" | "nightlight"
    property string kind: ""
    property string iconName: "volume_high"
    property string label: ""
    property real value: 0.0
    property bool muted: false
    property bool showPercent: true
    property string valueText: ""
    property int eventSerial: 0

    // Bandera para ignorar las lecturas iniciales al arrancar la shell
    property bool _ready: false

    property bool _lastAudioAvail: false
    property int _lastVolPct: -1
    property bool _lastMuted: false

    property bool _lastMicAvail: false
    property int _lastMicPct: -1
    property bool _lastMicMuted: false

    property bool _lastNightAvail: false
    property bool _lastNightEnabled: false

    Timer {
        id: warmupTimer
        interval: 1200
        running: true
        repeat: false
        onTriggered: {
            root._snapshotAll();
            root._ready = true;
        }
    }

    Timer {
        id: hideTimer
        interval: Math.max(800, Config.osdTimeoutMs)
        repeat: false
        onTriggered: root.active = false
    }

    function _snapshotAll() {
        root._lastAudioAvail = Boolean(SystemService.audioAvailable);
        root._lastVolPct = SystemService.volumePercent;
        root._lastMuted = Boolean(SystemService.isMuted);

        root._lastMicAvail = Boolean(SystemService.micAvailable);
        root._lastMicPct = SystemService.micVolumePercent;
        root._lastMicMuted = Boolean(SystemService.isMicMuted);

        root._lastNightAvail = Boolean(ControlService.nightLightAvailable);
        root._lastNightEnabled = Boolean(ControlService.nightLightEnabled);
    }

    function _volumeIconName(percent, isMuted) {
        if (isMuted || percent <= 0)
            return "volume_muted";
        if (percent < 45)
            return "volume_low";
        return "volume_high";
    }

    function show(kind, iconName, label, value, muted, showPercent, valueText) {
        root.kind = String(kind || "");
        root.iconName = String(iconName || "volume_high");
        root.label = String(label || "");
        root.value = Math.max(0.0, Math.min(1.0, Number(value) || 0.0));
        root.muted = Boolean(muted);
        root.showPercent = Boolean(showPercent);
        root.valueText = String(valueText || "");
        root.eventSerial += 1;
        root.active = true;
        hideTimer.restart();
    }

    function dismiss() {
        hideTimer.stop();
        root.active = false;
    }

    function showVolumeFeedback() {
        if (!Config.enableOsd && !Config.enableDynamicIsland)
            return;
        if (!SystemService.audioAvailable)
            return;
        const pct = SystemService.volumePercent;
        const muted = Boolean(SystemService.isMuted);
        root._lastVolPct = pct;
        root._lastMuted = muted;
        const icon = root._volumeIconName(pct, muted);
        const label = muted ? "Silenciado" : "Volumen";
        const valText = muted ? "Mute" : (pct + "%");
        root.show("volume", icon, label, muted ? 0.0 : (pct / 100.0), muted, true, valText);
    }

    function _checkVolumeChange() {
        const avail = Boolean(SystemService.audioAvailable);
        const pct = SystemService.volumePercent;
        const muted = Boolean(SystemService.isMuted);

        if (!root._ready || !avail || !root._lastAudioAvail) {
            root._lastAudioAvail = avail;
            root._lastVolPct = pct;
            root._lastMuted = muted;
            return;
        }

        if (pct === root._lastVolPct && muted === root._lastMuted)
            return;

        root._lastVolPct = pct;
        root._lastMuted = muted;

        if (!Config.enableOsd && !Config.enableDynamicIsland)
            return;

        const icon = root._volumeIconName(pct, muted);
        const label = muted ? "Silenciado" : "Volumen";
        const valText = muted ? "Mute" : (pct + "%");
        root.show("volume", icon, label, muted ? 0.0 : (pct / 100.0), muted, true, valText);
    }

    function _checkMicChange() {
        const avail = Boolean(SystemService.micAvailable);
        const pct = SystemService.micVolumePercent;
        const muted = Boolean(SystemService.isMicMuted);

        if (!root._ready || !avail || !root._lastMicAvail) {
            root._lastMicAvail = avail;
            root._lastMicPct = pct;
            root._lastMicMuted = muted;
            return;
        }

        if (pct === root._lastMicPct && muted === root._lastMicMuted)
            return;

        root._lastMicPct = pct;
        root._lastMicMuted = muted;

        if (!Config.enableOsd && !Config.enableDynamicIsland)
            return;

        const icon = muted ? "mic_muted" : "mic";
        const label = muted ? "Mic. silenciado" : "Micrófono";
        const valText = muted ? "Mute" : (pct + "%");
        root.show("mic", icon, label, muted ? 0.0 : (pct / 100.0), muted, true, valText);
    }

    function _checkNightLightChange() {
        const avail = Boolean(ControlService.nightLightAvailable);
        const enabled = Boolean(ControlService.nightLightEnabled);

        if (!root._ready || !avail || !root._lastNightAvail) {
            root._lastNightAvail = avail;
            root._lastNightEnabled = enabled;
            return;
        }

        if (enabled === root._lastNightEnabled)
            return;

        root._lastNightEnabled = enabled;

        if (!Config.enableOsd && !Config.enableDynamicIsland)
            return;

        root.show(
            "nightlight",
            "nightlight",
            "Luz nocturna",
            enabled ? 1.0 : 0.0,
            !enabled,
            false,
            enabled ? "Activa" : "Apagada"
        );
    }

    Connections {
        target: SystemService

        function onAudioAvailableChanged() {
            root._checkVolumeChange();
        }
        function onVolumePercentChanged() {
            root._checkVolumeChange();
        }
        function onIsMutedChanged() {
            root._checkVolumeChange();
        }
        function onMicAvailableChanged() {
            root._checkMicChange();
        }
        function onMicVolumePercentChanged() {
            root._checkMicChange();
        }
        function onIsMicMutedChanged() {
            root._checkMicChange();
        }
    }

    Connections {
        target: ControlService

        function onNightLightAvailableChanged() {
            root._checkNightLightChange();
        }
        function onNightLightEnabledChanged() {
            root._checkNightLightChange();
        }
    }
}
