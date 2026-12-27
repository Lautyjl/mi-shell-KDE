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
    // Referencias a objetos Notification vivos (mientras sigan en historial o toast)
    property var _liveObjects: ({})
    // Estado temporal de auto-cierre por entryId (evita bugs de reciclado de Repeater)
    property var _popupTimers: ({})
    // Cola de acciones post-invocación (foco en KWin + dismiss diferido ~75 ms)
    property var _pendingPostActions: []
    property double _lastTickMs: 0
    property int timerTick: 0

    signal historyToggled(bool isOpen)
    signal notificationActivated(int entryId)

    // Delay breve tras default.invoke() / action.invoke() para que la app emita su cambio
    // de pestaña o ventana antes de garantizar el foco en KWin y enviar NotificationClosed.
    Timer {
        id: postActionTimer
        interval: 75
        repeat: false
        onTriggered: root._flushPendingPostActions()
    }

    // Tick liviano solo mientras haya toasts activos (0% CPU en reposo)
    Timer {
        id: popupTickTimer
        interval: 100
        repeat: true
        running: root.popups.length > 0
        onTriggered: root._tickPopupTimers()
    }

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
                root._clearAllPopups();
                root._releaseAllLiveObjects("dismiss");
            }
        }

        function onDoNotDisturbChanged() {
            if (Config.doNotDisturb && root.popups.length > 0)
                root._clearAllPopups();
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
                bodyHyperlinksSupported: true
                bodyImagesSupported: false
                actionsSupported: true
                actionIconsSupported: true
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

    function _extractActionsInfo(notification) {
        const visibleActions = [];
        let hasDefaultAction = false;
        const rawActions = notification && notification.actions ? notification.actions : [];
        for (let i = 0; i < rawActions.length; i++) {
            const act = rawActions[i];
            if (!act)
                continue;
            const label = String(act.text || "").trim();
            const id = String(act.identifier || "").trim();
            if (id.length === 0)
                continue;
            if (id === "default") {
                hasDefaultAction = true;
                continue;
            }
            if (label.length === 0)
                continue;
            visibleActions.push({
                identifier: id,
                text: label
            });
        }
        return {
            hasDefaultAction: hasDefaultAction,
            actions: visibleActions
        };
    }

    function _resolveTimeoutMs(rawExpireTimeout, urgency) {
        const defaultMs = 5000;
        if (urgency === "critical")
            return 15000;
        const raw = Number(rawExpireTimeout);
        if (!isFinite(raw) || raw <= 0) {
            const cfg = Number(Config.notificationTimeoutMs);
            if (isFinite(cfg) && cfg > 0)
                return Math.round(Math.max(3000, Math.min(15000, cfg)));
            return defaultMs;
        }
        // Normaliza valores en segundos (ej. 5) o milisegundos (ej. 5000) a [3000, 15000] ms
        const asMs = raw < 100 ? raw * 1000 : raw;
        return Math.round(Math.max(3000, Math.min(15000, asMs)));
    }

    function _tickPopupTimers() {
        const now = Date.now();
        const elapsed = root._lastTickMs > 0 ? Math.max(0, Math.min(1000, now - root._lastTickMs)) : 100;
        root._lastTickMs = now;

        const timers = root._popupTimers;
        const expired = [];
        let changed = false;

        for (let i = 0; i < root.popups.length; i++) {
            const id = root.popups[i].entryId;
            const st = timers[id];
            if (!st || st.totalMs <= 0 || st.paused)
                continue;
            st.remainingMs = Math.max(0, st.remainingMs - elapsed);
            changed = true;
            if (st.remainingMs <= 0)
                expired.push(id);
        }

        if (changed)
            root.timerTick = root.timerTick + 1;

        for (let j = 0; j < expired.length; j++)
            root.expirePopup(expired[j]);
    }

    function setPopupHovered(entryId, hovered) {
        const st = root._popupTimers[entryId];
        if (!st)
            return;
        const nextPaused = Boolean(hovered);
        if (st.paused === nextPaused)
            return;
        st.paused = nextPaused;
        if (!nextPaused) {
            root._lastTickMs = Date.now();
            if (!popupTickTimer.running && root.popups.length > 0)
                popupTickTimer.restart();
        }
        root.timerTick = root.timerTick + 1;
    }

    function popupRemainingMs(entryId) {
        const st = root._popupTimers[entryId];
        if (!st || st.totalMs <= 0)
            return 0;
        if (st.paused)
            return Math.max(0, Math.round(st.remainingMs));
        const sinceLastTick = root._lastTickMs > 0 ? Math.max(0, Date.now() - root._lastTickMs) : 0;
        return Math.max(0, Math.round(st.remainingMs - sinceLastTick));
    }

    function popupProgress(entryId) {
        const _tick = root.timerTick;
        const st = root._popupTimers[entryId];
        if (!st || st.totalMs <= 0)
            return 0.0;
        return Math.max(0.0, Math.min(1.0, st.remainingMs / st.totalMs));
    }

    function popupIsHovered(entryId) {
        const _tick = root.timerTick;
        const st = root._popupTimers[entryId];
        return Boolean(st && st.paused);
    }

    function _ingestNotification(n) {
        if (!n)
            return;

        root.daemonActive = true;
        root.conflictOwner = "";

        const entryId = root._nextEntryId++;
        const now = new Date();
        const appName = String(n.appName || "").trim() || "Sistema";
        const desktopEntry = String(n.desktopEntry || "").trim();
        const appIcon = String(n.appIcon || "").trim();
        const summary = String(n.summary || "").trim() || appName;
        const body = String(n.body || "").trim();
        const urgency = root._urgencyKey(n.urgency);
        const iconSource = root._resolveIcon(n.image, appIcon, desktopEntry);
        const actionInfo = root._extractActionsInfo(n);
        const timeoutMs = root._resolveTimeoutMs(n.expireTimeout, urgency);

        const entry = {
            id: entryId,
            entryId: entryId,
            notifId: Number(n.id || 0),
            appName: appName,
            desktopEntry: desktopEntry,
            appIcon: appIcon,
            iconSource: iconSource,
            initial: appName.charAt(0).toUpperCase(),
            summary: summary,
            body: body,
            urgency: urgency,
            timestamp: now.getTime(),
            timeText: root._formatClock(now),
            read: root.historyOpen,
            hasDefaultAction: actionInfo.hasDefaultAction,
            actions: actionInfo.actions,
            timeoutMs: timeoutMs,
            resident: Boolean(n.resident),
            alive: true
        };

        // Mantener vivo el objeto D-Bus mientras permanezca en el historial
        // (permite invocar default/acciones al hacer clic desde el Hub incluso tras expirar el toast).
        n.tracked = true;
        const liveMap = Object.assign({}, root._liveObjects);
        liveMap[entryId] = n;
        root._liveObjects = liveMap;

        n.closed.connect(function() {
            root._handleNotificationClosed(entryId);
        });

        // Guardar siempre en el historial y liberar solo los que excedan el máximo
        const nextHistory = [entry].concat(root.history);
        const maxHist = Math.max(10, Config.notificationMaxHistory);
        const evicted = [];
        while (nextHistory.length > maxHist)
            evicted.push(nextHistory.pop());
        root.history = nextHistory;
        for (let e = 0; e < evicted.length; e++) {
            const drop = evicted[e];
            if (!drop)
                continue;
            if (!drop.read && root.unreadCount > 0)
                root.unreadCount = root.unreadCount - 1;
            root._removePopupOnly(drop.entryId);
            root._releaseLiveObject(drop.entryId, "dismiss");
        }

        if (!root.historyOpen)
            root.unreadCount = root.unreadCount + 1;

        // Si No molestar está activo, silenciar popup pero mantener viva en el historial
        if (Config.doNotDisturb)
            return;

        root._popupTimers[entryId] = {
            totalMs: timeoutMs,
            remainingMs: timeoutMs,
            paused: false
        };
        if (root.popups.length === 0 || root._lastTickMs <= 0)
            root._lastTickMs = Date.now();

        const nextPopups = [entry].concat(root.popups);
        const maxVis = Math.max(1, Config.notificationMaxVisible);
        while (nextPopups.length > maxVis) {
            const dropped = nextPopups.pop();
            delete root._popupTimers[dropped.entryId];
            // No matamos la notificación viva: sigue disponible en el historial del Hub
        }
        root.popups = nextPopups;
        root.timerTick = root.timerTick + 1;
        if (!popupTickTimer.running)
            popupTickTimer.restart();
    }

    function _findEntry(entryId) {
        for (let i = 0; i < root.history.length; i++) {
            if (root.history[i].entryId === entryId)
                return root.history[i];
        }
        for (let j = 0; j < root.popups.length; j++) {
            if (root.popups[j].entryId === entryId)
                return root.popups[j];
        }
        return null;
    }

    function _handleNotificationClosed(entryId) {
        root._removePopupOnly(entryId);
        if (root._liveObjects[entryId]) {
            const nextMap = Object.assign({}, root._liveObjects);
            delete nextMap[entryId];
            root._liveObjects = nextMap;
        }
        // Si sigue en el historial (cerrada externamente por la app), ocultar acciones muertas
        let updated = false;
        const nextHistory = [];
        for (let i = 0; i < root.history.length; i++) {
            const item = root.history[i];
            if (item.entryId === entryId && (item.alive || item.hasDefaultAction || (item.actions && item.actions.length > 0))) {
                nextHistory.push(Object.assign({}, item, {
                    alive: false,
                    hasDefaultAction: false,
                    actions: []
                }));
                updated = true;
            } else {
                nextHistory.push(item);
            }
        }
        if (updated)
            root.history = nextHistory;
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

    function _releaseAllLiveObjects(mode) {
        const keys = Object.keys(root._liveObjects);
        for (let i = 0; i < keys.length; i++)
            root._releaseLiveObject(Number(keys[i]), mode);
    }

    function _removePopupOnly(entryId) {
        if (root._popupTimers[entryId])
            delete root._popupTimers[entryId];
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
        if (root.popups.length === 0) {
            root._lastTickMs = 0;
            popupTickTimer.stop();
        }
    }

    function _removeHistoryEntryOnly(entryId) {
        const next = [];
        let foundUnread = false;
        let found = false;
        for (let i = 0; i < root.history.length; i++) {
            const item = root.history[i];
            if (item.entryId === entryId) {
                found = true;
                if (!item.read)
                    foundUnread = true;
                continue;
            }
            next.push(item);
        }
        if (found) {
            root.history = next;
            if (foundUnread && root.unreadCount > 0)
                root.unreadCount = root.unreadCount - 1;
        }
    }

    function _clearAllPopups() {
        root._popupTimers = ({});
        root._lastTickMs = 0;
        popupTickTimer.stop();
        root.popups = [];
    }

    function _shouldFocusForAction(actionIdentifier, actionText) {
        const idNorm = String(actionIdentifier || "").trim().toLowerCase();
        const txtNorm = String(actionText || "").trim().toLowerCase();
        const noFocusTokens = [
            "copy", "copiar", "dismiss", "descartar", "close", "cerrar",
            "delete", "borrar", "eliminar", "mark-read", "mark_read", "markread",
            "read", "leido", "leído", "mute", "silenciar", "snooze", "posponer",
            "ignore", "ignorar", "archive", "archivar", "cancel", "cancelar",
            "decline", "rechazar"
        ];
        for (let i = 0; i < noFocusTokens.length; i++) {
            const tok = noFocusTokens[i];
            if (idNorm === tok || txtNorm === tok)
                return false;
            if (idNorm.indexOf(tok) !== -1 && (tok === "mark" || tok === "copy" || tok === "dismiss" || tok === "delete" || tok === "archive" || tok === "snooze" || tok === "mute"))
                return false;
        }
        return true;
    }

    function _focusOrLaunchForMeta(meta, allowLaunchFallback) {
        if (!meta)
            return;
        const focused = WindowService.activateWindowForNotification(
            meta.desktopEntry,
            meta.appName,
            meta.summary,
            meta.appIcon
        );
        if (!focused && allowLaunchFallback) {
            const app = WindowService.findAppForNotification(
                meta.desktopEntry,
                meta.appName,
                meta.summary,
                meta.appIcon
            );
            if (app)
                AppsService.launch(app);
        }
    }

    function _schedulePostAction(task) {
        const queue = root._pendingPostActions.slice();
        queue.push(task);
        root._pendingPostActions = queue;
        postActionTimer.restart();
    }

    function _flushPendingPostActions() {
        const queue = root._pendingPostActions;
        root._pendingPostActions = [];
        for (let i = 0; i < queue.length; i++) {
            const task = queue[i];
            if (!task)
                continue;
            if (task.focusWindow)
                root._focusOrLaunchForMeta(task.meta, Boolean(task.allowLaunchFallback));
            if (task.dismissAfter)
                root._releaseLiveObject(task.entryId, "dismiss");
        }
    }

    // Oculta el toast sin matar el objeto vivo (el historial del Hub sigue pudiendo invocar acciones)
    function expirePopup(entryId) {
        root._removePopupOnly(entryId);
    }

    // Cierre explícito de toast por el usuario (ej. botón ×)
    function dismissPopup(entryId) {
        root._removePopupOnly(entryId);
        root._removeHistoryEntryOnly(entryId);
        root._releaseLiveObject(entryId, "dismiss");
    }

    // Activación en cascada (toast o historial):
    // 1) Acción nativa "default" si sigue viva
    // 2) Foco garantizado en KWin (delay ~75 ms si hubo default.invoke(), inmediato si no)
    // 3) Fallback: lanzar app vía AppsService si no había default ni ventana abierta
    // 4) Limpieza post-clic y señal notificationActivated para cerrar el Hub
    function activateNotification(entryId) {
        const entry = root._findEntry(entryId);
        const live = root._liveObjects[entryId];
        if (!entry && !live)
            return;

        const meta = {
            entryId: entryId,
            desktopEntry: entry ? String(entry.desktopEntry || "") : String(live.desktopEntry || ""),
            appName: entry ? String(entry.appName || "") : String(live.appName || ""),
            summary: entry ? String(entry.summary || "") : String(live.summary || ""),
            appIcon: entry ? String(entry.appIcon || "") : String(live.appIcon || "")
        };

        let invokedDefault = false;
        if (live && live.actions) {
            for (let i = 0; i < live.actions.length; i++) {
                const act = live.actions[i];
                if (act && String(act.identifier || "").trim() === "default") {
                    try {
                        act.invoke();
                        invokedDefault = true;
                    } catch (err) {
                        // Ignorar errores si la app emisora ya cerró la notificación
                    }
                    break;
                }
            }
        }

        root._removePopupOnly(entryId);
        root._removeHistoryEntryOnly(entryId);
        root.notificationActivated(entryId);

        if (invokedDefault) {
            root._schedulePostAction({
                entryId: entryId,
                meta: meta,
                focusWindow: true,
                allowLaunchFallback: false,
                dismissAfter: true
            });
        } else {
            root._focusOrLaunchForMeta(meta, true);
            root._releaseLiveObject(entryId, "dismiss");
        }
    }

    function invokeAction(entryId, actionIdentifier) {
        const targetId = String(actionIdentifier || "").trim();
        if (targetId === "default") {
            root.activateNotification(entryId);
            return;
        }

        const entry = root._findEntry(entryId);
        const live = root._liveObjects[entryId];
        const meta = {
            entryId: entryId,
            desktopEntry: entry ? String(entry.desktopEntry || "") : (live ? String(live.desktopEntry || "") : ""),
            appName: entry ? String(entry.appName || "") : (live ? String(live.appName || "") : ""),
            summary: entry ? String(entry.summary || "") : (live ? String(live.summary || "") : ""),
            appIcon: entry ? String(entry.appIcon || "") : (live ? String(live.appIcon || "") : "")
        };

        let actionText = "";
        let invoked = false;
        if (live && live.actions) {
            for (let i = 0; i < live.actions.length; i++) {
                const act = live.actions[i];
                if (act && String(act.identifier || "").trim() === targetId) {
                    actionText = String(act.text || "");
                    try {
                        act.invoke();
                        invoked = true;
                    } catch (err) {
                        // Ignorar errores si la app ya se cerró
                    }
                    break;
                }
            }
        }
        if (actionText.length === 0 && entry && entry.actions) {
            for (let j = 0; j < entry.actions.length; j++) {
                if (String(entry.actions[j].identifier || "").trim() === targetId) {
                    actionText = String(entry.actions[j].text || "");
                    break;
                }
            }
        }

        const shouldFocus = root._shouldFocusForAction(targetId, actionText);
        root._removePopupOnly(entryId);
        root._removeHistoryEntryOnly(entryId);
        if (shouldFocus)
            root.notificationActivated(entryId);

        if (invoked) {
            root._schedulePostAction({
                entryId: entryId,
                meta: meta,
                focusWindow: shouldFocus,
                allowLaunchFallback: false,
                dismissAfter: true
            });
        } else {
            if (shouldFocus)
                root._focusOrLaunchForMeta(meta, true);
            root._releaseLiveObject(entryId, "dismiss");
        }
    }

    function removeHistoryItem(entryId) {
        root._removePopupOnly(entryId);
        root._removeHistoryEntryOnly(entryId);
        root._releaseLiveObject(entryId, "dismiss");
    }

    function clearHistory() {
        root.history = [];
        root.unreadCount = 0;
        root._clearAllPopups();
        root._releaseAllLiveObjects("dismiss");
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
