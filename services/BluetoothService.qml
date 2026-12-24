pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Estado del adaptador Bluetooth (BlueZ / bluetoothctl)
    property bool available: false
    property bool powered: false
    property string controllerName: ""

    // Dispositivos emparejados: [{ mac, name, connected }]
    property var pairedDevices: []
    property int connectedCount: 0
    property string connectedName: ""
    property bool busy: false
    property string busyMac: ""
    property string lastError: ""

    readonly property string statusSummary: {
        if (!root.available)
            return "Sin adaptador";
        if (!root.powered)
            return "Apagado";
        if (root.connectedCount === 1 && root.connectedName.length > 0)
            return root.connectedName;
        if (root.connectedCount > 1)
            return `${root.connectedCount} conectados`;
        return "Encendido";
    }

    Component.onCompleted: root.refresh()

    // Actualización liviana (solo cada 20s + bajo demanda al abrir Ajustes Rápidos)
    Timer {
        interval: 20000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Timer {
        id: postActionRefresh
        interval: 900
        repeat: false
        onTriggered: root.refresh()
    }

    Process {
        id: statusProcess
        command: [
            "/usr/bin/sh", "-c",
            "bluetoothctl show 2>/dev/null; " +
            "echo '---PAIRED---'; " +
            "bluetoothctl devices Paired 2>/dev/null; " +
            "echo '---CONNECTED---'; " +
            "bluetoothctl devices Connected 2>/dev/null"
        ]
        stdout: StdioCollector {
            onStreamFinished: root._parseStatus(this.text)
        }
    }

    Process {
        id: actionProcess
        stderr: StdioCollector {
            id: actionStderr
        }
        onExited: function(exitCode) {
            root.busy = false;
            root.busyMac = "";
            if (exitCode !== 0) {
                const msg = (actionStderr.text || "").trim();
                root.lastError = msg.length > 0 ? msg.split("\n")[0] : "Error de Bluetooth";
            } else {
                root.lastError = "";
            }
            root.refresh();
            postActionRefresh.restart();
        }
    }

    function _parseStatus(rawText) {
        if (!rawText || rawText.trim().length === 0) {
            root.available = false;
            root.powered = false;
            root.pairedDevices = [];
            root.connectedCount = 0;
            root.connectedName = "";
            return;
        }

        const lines = rawText.replace(/\r/g, "").split("\n");
        let section = "show";
        let hasController = false;
        let isPowered = false;
        let ctrlName = "";
        const pairedMap = [];
        const connectedSet = ({});

        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line === "---PAIRED---") {
                section = "paired";
                continue;
            }
            if (line === "---CONNECTED---") {
                section = "connected";
                continue;
            }
            if (line.length === 0)
                continue;

            if (section === "show") {
                if (line.startsWith("Controller ")) {
                    hasController = true;
                } else if (line.startsWith("Powered:")) {
                    isPowered = line.slice(8).trim().toLowerCase() === "yes";
                } else if (line.startsWith("Alias:")) {
                    ctrlName = line.slice(6).trim();
                } else if (line.startsWith("Name:") && ctrlName.length === 0) {
                    ctrlName = line.slice(5).trim();
                }
            } else if (section === "paired") {
                const m = line.match(/^Device\s+([0-9A-Fa-f:]{17})\s+(.+)$/);
                if (m) {
                    pairedMap.push({
                        mac: m[1],
                        name: m[2].trim()
                    });
                }
            } else if (section === "connected") {
                const m = line.match(/^Device\s+([0-9A-Fa-f:]{17})\s+(.+)$/);
                if (m)
                    connectedSet[m[1]] = true;
            }
        }

        root.available = hasController;
        root.powered = hasController && isPowered;
        root.controllerName = ctrlName;

        const out = [];
        let connCount = 0;
        let firstConn = "";
        for (let j = 0; j < pairedMap.length; j++) {
            const item = pairedMap[j];
            const isConn = root.powered && Boolean(connectedSet[item.mac]);
            if (isConn) {
                connCount++;
                if (firstConn.length === 0)
                    firstConn = item.name;
            }
            out.push({
                mac: item.mac,
                name: item.name,
                connected: isConn
            });
        }

        out.sort(function(a, b) {
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1;
            return a.name.localeCompare(b.name, "es", { sensitivity: "base" });
        });

        root.pairedDevices = out;
        root.connectedCount = connCount;
        root.connectedName = firstConn;
    }

    function refresh() {
        if (!statusProcess.running)
            statusProcess.running = true;
    }

    function togglePower() {
        if (!root.available || root.busy)
            return;
        const target = root.powered ? "off" : "on";
        root.lastError = "";
        root.busy = true;
        root.busyMac = "";
        root.powered = !root.powered;
        actionProcess.command = ["bluetoothctl", "power", target];
        actionProcess.running = true;
    }

    function connectDevice(mac) {
        if (!root.available || !root.powered || root.busy || !mac)
            return;
        root.lastError = "";
        root.busy = true;
        root.busyMac = String(mac);
        actionProcess.command = ["bluetoothctl", "connect", root.busyMac];
        actionProcess.running = true;
    }

    function disconnectDevice(mac) {
        if (!root.available || root.busy || !mac)
            return;
        root.lastError = "";
        root.busy = true;
        root.busyMac = String(mac);
        actionProcess.command = ["bluetoothctl", "disconnect", root.busyMac];
        actionProcess.running = true;
    }

    function toggleDevice(mac, isConnected) {
        if (isConnected)
            root.disconnectDevice(mac);
        else
            root.connectDevice(mac);
    }
}
