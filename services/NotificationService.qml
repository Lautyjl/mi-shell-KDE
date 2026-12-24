pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "../config"

Singleton {
    id: root

    // Estado real del servidor D-Bus org.freedesktop.Notifications
    property bool daemonActive: false
    property string conflictOwner: ""
    property bool checkingBus: false
    property bool _canMountServer: false

    // Listas inmutables (se reemplazan para disparar bindings reactivos en QML)
    property var popups: []
    property var history: []
    property int unreadCount: 0
    property bool historyOpen: false

    property int _nextEntryId: 1
    // Referencias a objetos Notification vivos solo mientras su toast está activo
    property var _liveObjects: ({})

    signal historyToggled(bool isOpen)

    Component.onCompleted: {
        if (Config.enableNotifications)
            root.refreshDaemonStatus();
    }

    Connections {
        target: Config

        function onEnableNotificationsChanged() {
            if (Config.enableNotifications) {
                root.refreshDaemonStatus();
            } else {
                root._canMountServer = false;
                root.daemonActive = false;
                root.conflictOwner = "";
                root.historyOpen = false;
                root._clearAllPopups(false);
            }
        }

        function onDoNotDisturbChanged() {
            if (Config.doNotDisturb && root.popups.length > 0)
                root._clearAllPopups(false);
        }
    }

    // Verificación previa de dueño en D-Bus para evitar colgar o llenar logs
    // si plasmashell (u otro daemon) ya reclama org.freedesktop.Notifications.
    Process {
        id: checkBusProcess
        command: [
            "/usr/bin/sh", "-c",
            "BUS=$(busctl --user --json=short call org.freedesktop.DBus /org/freedesktop/DBus " +
            "org.freedesktop.DBus GetNameOwner s org.freedesktop.Notifications 2>/dev/null) || { echo FREE; exit 0; }; " +
            "UNIQUE=$(printf '%s' \"$BUS\" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d[\"data\"][0])' 2>/dev/null); " +
            "if [ -z \"$UNIQUE\" ]; then echo FREE; exit 0; fi; " +
            "PIDJSON=$(busctl --user --json=short call org.freedesktop.DBus /org/freedesktop/DBus " +
            "org.freedesktop.DBus GetConnectionUnixProcessID s \"$UNIQUE\" 2>/dev/null) || { echo CONFLICT:otro-servicio; exit 0; }; " +
            "OWNER_PID=$(printf '%s' \"$PIDJSON\" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d[\"data\"][0])' 2>/dev/null); " +
            "if [ -n \"$OWNER_PID\" ] && [ \"$OWNER_PID\" = \"$PPID\" ]; then echo SELF; exit 0; fi; " +
            "COMM=$(cat \"/proc/$OWNER_PID/comm\" 2>/dev/null | tr -d '\\n'); " +
            "if [ -z \"$COMM\" ]; then COMM=desconocido; fi; " +
            "echo \"CONFLICT:$COMM\""
        ]
        stdout: StdioCollector {
            onStreamFinished: root._handleBusCheckResult(this.text)
        }
        onExited: function() {
            root.checkingBus = false;
        }
    }

    // Verificación posterior para confirmar que NotificationServer tomó efectivamente el bus
    Timer {
        id: confirmDaemonTimer
        interval: 350
        repeat: false
        onTriggered: {
            if (Config.enableNotifications && root._canMountServer && serverLoader.item) {
                root._verifyPostMount();
            }
        }
    }

    Process {
        id: verifyMountProcess
        command: [
            "/usr/bin/sh", "-c",
            "BUS=$(busctl --user --json=short call org.freedesktop.DBus /org/freedesktop/DBus " +
            "org.freedesktop.DBus GetNameOwner s org.freedesktop.Notifications 2>/dev/null) || { echo FREE; exit 0; }; " +
            "UNIQUE=$(printf '%s' \"$BUS\" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d[\"data\"][0])' 2>/dev/null); " +
            "if [ -z \"$UNIQUE\" ]; then echo FREE; exit 0; fi; " +
            "PIDJSON=$(busctl --user --json=short call org.freedesktop.DBus /org/freedesktop/DBus " +
            "org.freedesktop.DBus GetConnectionUnixProcessID s \"$UNIQUE\" 2>/dev/null) || { echo CONFLICT:otro-servicio; exit 0; }; " +
            "OWNER_PID=$(printf '%s' \"$PIDJSON\" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d[\"data\"][0])' 2>/dev/null); " +
            "if [ -n \"$OWNER_PID\" ] && [ \"$OWNER_PID\" = \"$PPID\" ]; then echo SELF; exit 0; fi; " +
            "COMM=$(cat \"/proc/$OWNER_PID/comm\" 2>/dev/null | tr -d '\\n'); " +
            "if [ -z \"$COMM\" ]; then COMM=desconocido; fi; " +
            "echo \"CONFLICT:$COMM\""
        ]
        stdout: StdioCollector {
            onStreamFinished: root._handleVerifyResult(this.text)
        }
    }

    function _handleBusCheckResult(rawText) {
        const res = String(rawText || "").trim();
        if (!Config.enableNotifications) {
            root._canMountServer = false;
            root.daemonActive = false;
            root.conflictOwner = "";
            return;
        }
        if (res === "SELF") {
            root.conflictOwner = "";
            root._canMountServer = true;
            root.daemonActive = true;
            return;
        }
        if (res === "FREE" || res.length === 0) {
            root.conflictOwner = "";
            root._canMountServer = true;
            confirmDaemonTimer.restart();
            return;
        }
        if (res.startsWith("CONFLICT:")) {
            const owner = res.slice("CONFLICT:".length).trim() || "desconocido";
            root._canMountServer = false;
            root.daemonActive = false;
            root.conflictOwner = owner;
            return;
        }
        root._canMountServer = false;
        root.daemonActive = false;
        root.conflictOwner = "desconocido";
    }

    function _handleVerifyResult(rawText) {
        const res = String(rawText || "").trim();
        if (!Config.enableNotifications) {
            root.daemonActive = false;
            return;
        }
        if (res === "SELF") {
            root.daemonActive = true;
            root.conflictOwner = "";
        } else if (res.startsWith("CONFLICT:")) {
            root.daemonActive = false;
            root.conflictOwner = res.slice("CONFLICT:".length).trim() || "desconocido";
            root._canMountServer = false;
        } else {
            root.daemonActive = Boolean(serverLoader.item);
            root.conflictOwner = "";
        }
    }

    function _verifyPostMount() {
        if (!verifyMountProcess.running)
            verifyMountProcess.running = true;
    }

    function refreshDaemonStatus() {
        if (!Config.enableNotifications) {
            root._canMountServer = false;
            root.daemonActive = false;
            root.conflictOwner = "";
            return;
        }
        if (checkBusProcess.running)
            return;
        root.checkingBus = true;
        checkBusProcess.running = true;
    }

    Loader {
        id: serverLoader
        active: Config.enableNotifications && root._canMountServer
        onLoaded: {
            confirmDaemonTimer.restart();
        }
        sourceComponent: Component {
            NotificationServer {
                keepOnReload: true
                persistenceSupported: true
                bodySupported: true
                bodyMarkupSupported: false
                bodyHyperlinksSupported: false
                bodyImagesSupported: false
                actionsSupported: true
                actionIconsSupported: false
                imageSupported: true
                inlineReplySupported: false

                onNotification: function(notification) {
                    root._ingestNotification(notification);
                }
            }
        }
    }

    function _resolveIcon(imagePath, appIcon, desktopEntry) {
        const img = String(imagePath || "").trim();
        if (img.length > 0)
            return img;

        const candidates = [];
        const icon = String(appIcon || "").trim();
        if (icon.length > 0)
            candidates.push(icon);
        const desk = String(desktopEntry || "").trim();
        if (desk.length > 0)
            candidates.push(desk.endsWith(".desktop") ? desk.slice(0, -8) : desk);

        for (let i = 0; i < candidates.length; i++) {
            const c = candidates[i];
            if (c.startsWith("/") || c.startsWith("file://") || c.startsWith("image://"))
                return c;
            const resolved = Quickshell.iconPath(c, true);
            if (resolved && String(resolved).length > 0)
                return String(resolved);
        }
        return "";
    }

    function _urgencyKey(urgencyEnum) {
        if (urgencyEnum === NotificationUrgency.Critical)
            return "critical";
        if (urgencyEnum === NotificationUrgency.Low)
            return "low";
        return "normal";
    }

    function _formatClock(dateObj) {
        const hh = String(dateObj.getHours()).padStart(2, "0");
        const mm = String(dateObj.getMinutes()).padStart(2, "0");
        return hh + ":" + mm;
    }

    function _extractActions(notification) {
        const out = [];
        const rawActions = notification && notification.actions ? notification.actions : [];
        for (let i = 0; i < rawActions.length; i++) {
            const act = rawActions[i];
            if (!act)
                continue;
            const label = String(act.text || "").trim();
            const id = String(act.identifier || "").trim();
            if (id.length === 0 || label.length === 0)
                continue;
            if (id === "default")
                continue;
            out.push({
                identifier: id,
                text: label
            });
        }
        return out;
    }

    function _ingestNotification(n) {
        if (!n)
            return;

        root.daemonActive = true;
        root.conflictOwner = "";

        const entryId = root._nextEntryId++;
        const now = new Date();
        const appName = String(n.appName || "").trim() || "Sistema";
        const summary = String(n.summary || "").trim() || appName;
        const body = String(n.body || "").trim();
        const urgency = root._urgencyKey(n.urgency);
        const iconSource = root._resolveIcon(n.image, n.appIcon, n.desktopEntry);
        const actions = root._extractActions(n);
        const timeoutMs = (n.expireTimeout > 0)
            ? Math.round(n.expireTimeout * 1000)
            : (urgency === "critical" ? 0 : Math.max(1500, Config.notificationTimeoutMs));

        const entry = {
            entryId: entryId,
            notifId: Number(n.id || 0),
            appName: appName,
            iconSource: iconSource,
            initial: appName.charAt(0).toUpperCase(),
            summary: summary,
            body: body,
            urgency: urgency,
            timestamp: now.getTime(),
            timeText: root._formatClock(now),
            read: root.historyOpen,
            actions: actions,
            timeoutMs: timeoutMs,
            resident: Boolean(n.resident)
        };

        // Guardar siempre en el historial (si no es puramente transitoria sin texto)
        const nextHistory = [entry].concat(root.history);
        const maxHist = Math.max(10, Config.notificationMaxHistory);
        if (nextHistory.length > maxHist)
            nextHistory.length = maxHist;
        root.history = nextHistory;

        if (!root.historyOpen)
            root.unreadCount = root.unreadCount + 1;

        // Si No molestar está activo, silenciar popup pero mantener en historial
        if (Config.doNotDisturb) {
            try {
                n.expire();
            } catch (err) {
                // Ignorar si ya estaba cerrada
            }
            return;
        }

        // Mostrar toast y rastrear el objeto vivo para acciones / cierre real
        n.tracked = true;
        const liveMap = Object.assign({}, root._liveObjects);
        liveMap[entryId] = n;
        root._liveObjects = liveMap;

        n.closed.connect(function() {
            root._removePopupOnly(entryId);
        });

        const nextPopups = [entry].concat(root.popups);
        const maxVis = Math.max(1, Config.notificationMaxVisible);
        while (nextPopups.length > maxVis) {
            const dropped = nextPopups.pop();
            root._releaseLiveObject(dropped.entryId, "expire");
        }
        root.popups = nextPopups;
    }

    function _releaseLiveObject(entryId, mode) {
        const map = root._liveObjects;
        const live = map[entryId];
        if (!live)
            return;
        const nextMap = Object.assign({}, map);
        delete nextMap[entryId];
        root._liveObjects = nextMap;
        try {
            if (mode === "dismiss")
                live.dismiss();
            else if (mode === "expire")
                live.expire();
        } catch (err) {
            // La notificación ya pudo haber sido cerrada por la app emisora
        }
    }

    function _removePopupOnly(entryId) {
        const list = root.popups;
        let found = false;
        const next = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].entryId === entryId) {
                found = true;
                continue;
            }
            next.push(list[i]);
        }
        if (found)
            root.popups = next;
        if (root._liveObjects[entryId]) {
            const nextMap = Object.assign({}, root._liveObjects);
            delete nextMap[entryId];
            root._liveObjects = nextMap;
        }
    }

    function _clearAllPopups(dismissLive) {
        const list = root.popups;
        root.popups = [];
        for (let i = 0; i < list.length; i++) {
            root._releaseLiveObject(list[i].entryId, dismissLive ? "dismiss" : "expire");
        }
    }

    function dismissPopup(entryId) {
        root._releaseLiveObject(entryId, "dismiss");
        root._removePopupOnly(entryId);
    }

    function expirePopup(entryId) {
        root._releaseLiveObject(entryId, "expire");
        root._removePopupOnly(entryId);
    }

    function invokeAction(entryId, actionIdentifier) {
        const live = root._liveObjects[entryId];
        if (live && live.actions) {
            for (let i = 0; i < live.actions.length; i++) {
                const act = live.actions[i];
                if (act && String(act.identifier) === String(actionIdentifier)) {
                    try {
                        act.invoke();
                    } catch (err) {
                        // Ignorar errores si la app ya se cerró
                    }
                    break;
                }
            }
        }
        root.dismissPopup(entryId);
    }

    function removeHistoryItem(entryId) {
        const next = [];
        for (let i = 0; i < root.history.length; i++) {
            if (root.history[i].entryId !== entryId)
                next.push(root.history[i]);
        }
        root.history = next;
    }

    function clearHistory() {
        root.history = [];
        root.unreadCount = 0;
        root._clearAllPopups(true);
    }

    function markAllRead() {
        if (root.unreadCount === 0)
            return;
        const next = [];
        for (let i = 0; i < root.history.length; i++) {
            next.push(Object.assign({}, root.history[i], { read: true }));
        }
        root.history = next;
        root.unreadCount = 0;
    }

    function openHistory() {
        root.historyOpen = true;
        root.markAllRead();
        root.historyToggled(true);
    }

    function closeHistory() {
        if (!root.historyOpen)
            return;
        root.historyOpen = false;
        root.historyToggled(false);
    }

    function toggleHistory() {
        if (root.historyOpen)
            root.closeHistory();
        else
            root.openHistory();
    }
}
