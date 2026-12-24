pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Estado general de red (NetworkManager / nmcli)
    property bool available: true
    property bool wifiAvailable: false
    property bool wifiEnabled: false
    property bool connected: false
    // "wifi" | "ethernet" | "other" | "none"
    property string connectionType: "none"
    property string activeName: ""
    property int activeSignal: 0
    property string wifiDevice: ""

    // Lista de redes Wi-Fi cercanas: [{ ssid, signal, security, inUse }]
    property var networks: []
    property bool busy: false
    property bool scanning: false
    property string connectingSsid: ""
    property string lastError: ""

    readonly property string statusSummary: {
        if (!root.available)
            return "No disponible";
        if (root.connectionType === "wifi" && root.activeName.length > 0)
            return root.activeName;
        if (root.connectionType === "ethernet")
            return root.activeName.length > 0 ? root.activeName : "Ethernet";
        if (root.connected && root.activeName.length > 0)
            return root.activeName;
        if (root.wifiAvailable && !root.wifiEnabled)
            return "Wi-Fi apagado";
        if (root.wifiAvailable)
            return "Desconectado";
        return "Sin red";
    }

    Component.onCompleted: root.refresh()

    // Actualización liviana de estado (sin polling agresivo ni procesos persistentes)
    Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Timer {
        id: postActionRefresh
        interval: 1200
        repeat: false
        onTriggered: root.refresh()
    }

    // Divide una línea `nmcli -t` respetando escapes `\:` y `\\`
    function _splitTerse(line) {
        const fields = [];
        let cur = "";
        for (let i = 0; i < line.length; i++) {
            const ch = line.charAt(i);
            if (ch === "\\" && i + 1 < line.length) {
                cur += line.charAt(i + 1);
                i++;
            } else if (ch === ":") {
                fields.push(cur);
                cur = "";
            } else {
                cur += ch;
            }
        }
        fields.push(cur);
        return fields;
    }

    // Consulta estado de radio Wi-Fi y dispositivos activos en una sola llamada
    Process {
        id: statusProcess
        command: [
            "/usr/bin/sh", "-c",
            "printf 'RADIO:'; nmcli radio wifi 2>/dev/null || echo 'missing'; " +
            "echo '---DEVICES---'; " +
            "nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device status 2>/dev/null"
        ]
        stdout: StdioCollector {
            onStreamFinished: root._parseStatus(this.text)
        }
        onExited: function(exitCode) {
            if (exitCode !== 0 && !root.wifiAvailable && !root.connected)
                root.available = false;
        }
    }

    // Lista redes Wi-Fi cercanas bajo demanda
    Process {
        id: wifiListProcess
        stdout: StdioCollector {
            onStreamFinished: root._parseNetworks(this.text)
        }
        onExited: {
            root.scanning = false;
        }
    }

    // Acciones (toggle Wi-Fi, conectar, desconectar)
    Process {
        id: actionProcess
        property string mode: ""
        stderr: StdioCollector {
            id: actionStderr
        }
        onExited: function(exitCode) {
            root.busy = false;
            root.connectingSsid = "";
            if (exitCode !== 0) {
                const msg = (actionStderr.text || "").trim();
                root.lastError = msg.length > 0 ? msg.split("\n")[0] : "Error de red";
            } else {
                root.lastError = "";
            }
            const wasToggle = actionProcess.mode === "toggle";
            actionProcess.mode = "";
            root.refresh();
            if (wasToggle)
                postActionRefresh.restart();
        }
    }

    function _parseStatus(rawText) {
        if (!rawText || rawText.trim().length === 0) {
            root.available = false;
            return;
        }

        const lines = rawText.replace(/\r/g, "").split("\n");
        let inDevices = false;
        let hasWifiDevice = false;
        let foundWifiDev = "";
        let foundType = "none";
        let foundName = "";
        let isConnected = false;

        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line.length === 0)
                continue;
            if (line.startsWith("RADIO:")) {
                const val = line.slice(6).trim().toLowerCase();
                if (val === "missing") {
                    root.available = false;
                    return;
                }
                root.available = true;
                root.wifiEnabled = (val === "enabled");
                continue;
            }
            if (line === "---DEVICES---") {
                inDevices = true;
                continue;
            }
            if (!inDevices)
                continue;

            const parts = root._splitTerse(line);
            if (parts.length < 4)
                continue;
            const dev = parts[0];
            const type = parts[1];
            const state = parts[2];
            const conn = parts[3];

            if (type === "wifi") {
                hasWifiDevice = true;
                if (foundWifiDev.length === 0)
                    foundWifiDev = dev;
            }

            if (type === "loopback")
                continue;

            if (state === "connected") {
                if (type === "ethernet" && foundType !== "ethernet") {
                    isConnected = true;
                    foundType = "ethernet";
                    foundName = conn;
                } else if (type === "wifi" && foundType !== "ethernet") {
                    isConnected = true;
                    foundType = "wifi";
                    foundName = conn;
                    foundWifiDev = dev;
                } else if (!isConnected) {
                    isConnected = true;
                    foundType = "other";
                    foundName = conn;
                }
            }
        }

        root.wifiAvailable = hasWifiDevice;
        root.wifiDevice = foundWifiDev;
        root.connected = isConnected;
        root.connectionType = foundType;
        root.activeName = foundName;
        if (foundType !== "wifi")
            root.activeSignal = 0;
    }

    function _parseNetworks(rawText) {
        if (!rawText || rawText.trim().length === 0) {
            root.networks = [];
            return;
        }

        const lines = rawText.replace(/\r/g, "").split("\n");
        const bestBySsid = ({});

        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line.trim().length === 0)
                continue;
            const parts = root._splitTerse(line);
            if (parts.length < 4)
                continue;

            const inUse = parts[0].trim() === "*";
            const ssid = parts[1].trim();
            if (ssid.length === 0)
                continue;
            const signal = Math.max(0, Math.min(100, parseInt(parts[2], 10) || 0));
            const security = parts[3].trim();

            if (inUse) {
                root.activeSignal = signal;
                if (root.activeName.length === 0)
                    root.activeName = ssid;
            }

            const prev = bestBySsid[ssid];
            if (!prev || (inUse && !prev.inUse) || (inUse === prev.inUse && signal > prev.signal)) {
                bestBySsid[ssid] = {
                    ssid: ssid,
                    signal: signal,
                    security: security,
                    secured: security.length > 0 && security !== "--",
                    inUse: inUse
                };
            }
        }

        const list = [];
        for (const key in bestBySsid)
            list.push(bestBySsid[key]);

        list.sort(function(a, b) {
            if (a.inUse !== b.inUse)
                return a.inUse ? -1 : 1;
            if (b.signal !== a.signal)
                return b.signal - a.signal;
            return a.ssid.localeCompare(b.ssid, "es", { sensitivity: "base" });
        });

        root.networks = list.slice(0, 12);
    }

    function refresh() {
        if (!statusProcess.running)
            statusProcess.running = true;
    }

    function refreshNetworks(rescan) {
        if (!root.available || !root.wifiAvailable || !root.wifiEnabled) {
            root.networks = [];
            return;
        }
        if (wifiListProcess.running)
            return;
        wifiListProcess.command = [
            "nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY",
            "device", "wifi", "list", "--rescan",
            rescan ? "yes" : "auto"
        ];
        root.scanning = true;
        wifiListProcess.running = true;
    }

    function toggleWifi() {
        if (!root.available || !root.wifiAvailable || root.busy)
            return;
        const target = root.wifiEnabled ? "off" : "on";
        root.lastError = "";
        root.busy = true;
        root.wifiEnabled = !root.wifiEnabled;
        if (!root.wifiEnabled)
            root.networks = [];
        actionProcess.mode = "toggle";
        actionProcess.command = ["nmcli", "radio", "wifi", target];
        actionProcess.running = true;
    }

    function connectWifi(ssid) {
        if (!root.available || !root.wifiEnabled || root.busy || !ssid)
            return;
        const name = String(ssid).trim();
        if (name.length === 0)
            return;
        root.lastError = "";
        root.busy = true;
        root.connectingSsid = name;
        actionProcess.mode = "connect";
        actionProcess.command = ["nmcli", "device", "wifi", "connect", name];
        actionProcess.running = true;
    }

    function disconnectWifi() {
        if (!root.available || root.busy || root.wifiDevice.length === 0)
            return;
        root.lastError = "";
        root.busy = true;
        actionProcess.mode = "disconnect";
        actionProcess.command = ["nmcli", "device", "disconnect", root.wifiDevice];
        actionProcess.running = true;
    }
}
