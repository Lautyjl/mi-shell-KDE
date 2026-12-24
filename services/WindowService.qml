pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Ventanas reales reportadas por KWin 6.8.4 Wayland vía scripts/kwin-window-bridge.py
    // Formato: [{ id, title, resourceClass, resourceName, desktopFileName, active, minimized, pid }]
    property var windows: []
    property string activeWindowId: ""
    property bool available: false

    // Orden estable de aparición para ciclar de forma predecible entre ventanas de una misma app
    property var _windowOrder: ({})
    property int _orderSeq: 0

    // Resuelve la ruta real del script incluso a través del symlink de ~/.config/quickshell
    readonly property string _bridgePath: Quickshell.shellDir + "/scripts/kwin-window-bridge.py"

    Component.onDestruction: {
        if (bridgeProcess.running) {
            bridgeProcess.write("{\"action\":\"quit\"}\n");
            bridgeProcess.running = false;
        }
    }

    Process {
        id: bridgeProcess
        command: ["python3", "-u", root._bridgePath]
        stdinEnabled: true
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                root._handleBridgeLine(line);
            }
        }
        onExited: function() {
            root.available = false;
        }
    }

    // Reintento liviano solo si el puente terminó inesperadamente (ej. reinicio de KWin)
    Timer {
        interval: 4000
        running: !bridgeProcess.running
        repeat: true
        onTriggered: {
            if (!bridgeProcess.running)
                bridgeProcess.running = true;
        }
    }

    function _handleBridgeLine(line) {
        if (!line || line.trim().length === 0)
            return;
        try {
            const msg = JSON.parse(line);
            if (!msg || typeof msg !== "object")
                return;
            if (msg.type === "status") {
                root.available = Boolean(msg.available);
                return;
            }
            if (msg.type === "windows" && Array.isArray(msg.windows)) {
                root.available = true;
                const order = Object.assign({}, root._windowOrder);
                let seq = root._orderSeq;
                const alive = ({});
                let activeId = "";

                for (let i = 0; i < msg.windows.length; i++) {
                    const w = msg.windows[i];
                    const id = String(w.id || "");
                    if (!id)
                        continue;
                    alive[id] = true;
                    if (order[id] === undefined) {
                        seq += 1;
                        order[id] = seq;
                    }
                    if (w.active)
                        activeId = id;
                }

                // Limpia IDs cerrados del mapa de orden
                const keys = Object.keys(order);
                for (let j = 0; j < keys.length; j++) {
                    if (!alive[keys[j]])
                        delete order[keys[j]];
                }

                root._windowOrder = order;
                root._orderSeq = seq;
                root.activeWindowId = activeId;

                const sorted = msg.windows.slice();
                sorted.sort(function(a, b) {
                    const oa = order[String(a.id || "")] || 0;
                    const ob = order[String(b.id || "")] || 0;
                    return oa - ob;
                });
                root.windows = sorted;
            }
        } catch (err) {
            // Ignora líneas malformadas sin ensuciar logs
        }
    }

    function _sendCommand(obj) {
        if (!bridgeProcess.running)
            return false;
        bridgeProcess.write(JSON.stringify(obj) + "\n");
        return true;
    }

    function _stripDesktopExt(id) {
        const raw = String(id || "").trim().toLowerCase();
        return raw.endsWith(".desktop") ? raw.slice(0, -8) : raw;
    }

    function _resolveAppForWindow(win) {
        if (!win)
            return null;
        const candidates = [];
        const desktopName = String(win.desktopFileName || "").trim();
        const resClass = String(win.resourceClass || "").trim();
        const resName = String(win.resourceName || "").trim();

        if (desktopName.length > 0)
            candidates.push(desktopName);
        if (resClass.length > 0 && resClass.toLowerCase() !== desktopName.toLowerCase())
            candidates.push(resClass);
        if (resName.length > 0 && resName.toLowerCase() !== resClass.toLowerCase())
            candidates.push(resName);

        for (let i = 0; i < candidates.length; i++) {
            const found = AppsService.findById(candidates[i]);
            if (found)
                return found;
        }

        // Búsqueda secundaria insensible a mayúsculas en AppsService.apps
        const apps = AppsService.apps || [];
        for (let c = 0; c < candidates.length; c++) {
            const target = root._stripDesktopExt(candidates[c]);
            if (target.length === 0)
                continue;
            for (let j = 0; j < apps.length; j++) {
                const a = apps[j];
                const aid = root._stripDesktopExt(a.id);
                if (aid === target)
                    return a;
            }
        }
        return null;
    }

    function _canonicalWindowKey(win, resolvedApp) {
        if (resolvedApp && resolvedApp.id)
            return root._stripDesktopExt(resolvedApp.id);
        const desktopName = root._stripDesktopExt(win ? win.desktopFileName : "");
        if (desktopName.length > 0)
            return desktopName;
        const resClass = root._stripDesktopExt(win ? win.resourceClass : "");
        if (resClass.length > 0)
            return resClass;
        const resName = root._stripDesktopExt(win ? win.resourceName : "");
        if (resName.length > 0)
            return resName;
        return String(win ? win.id : "");
    }

    function _fallbackNameForWindow(win) {
        const resClass = String(win && win.resourceClass ? win.resourceClass : "").trim();
        const title = String(win && win.title ? win.title : "").trim();
        if (title.length > 0 && (resClass.length === 0 || title.length <= 28))
            return title;
        if (resClass.length > 0)
            return resClass;
        return title.length > 0 ? title : "Aplicación";
    }

    // Construye la lista unificada para la barra de tareas:
    // todas las apps ancladas + apps abiertas no ancladas (agrupadas sin duplicar)
    function buildTaskbarItems(pinnedIds, allApps, openWindows) {
        const _appsRef = allApps || [];
        const pins = pinnedIds || [];
        const wins = openWindows || [];

        const byKey = ({});
        const items = [];

        // 1) Apps ancladas en orden de configuración
        for (let i = 0; i < pins.length; i++) {
            const rawId = String(pins[i] || "").trim();
            if (rawId.length === 0)
                continue;
            const app = AppsService.findById(rawId);
            if (!app)
                continue;
            const key = root._stripDesktopExt(app.id);
            if (byKey[key])
                continue;
            const item = {
                key: key,
                appId: app.id.endsWith(".desktop") ? app.id : (app.id + ".desktop"),
                app: app,
                name: app.name,
                iconSource: app.iconSource,
                initial: app.initial,
                isPinned: true,
                windows: [],
                windowCount: 0,
                isRunning: false,
                isActive: false,
                allMinimized: false
            };
            byKey[key] = item;
            items.push(item);
        }

        // 2) Asociar ventanas abiertas (agrupar en ancladas o crear entrada para no ancladas)
        for (let j = 0; j < wins.length; j++) {
            const win = wins[j];
            const resolved = root._resolveAppForWindow(win);
            const key = root._canonicalWindowKey(win, resolved);
            if (key.length === 0)
                continue;

            let item = byKey[key];
            if (!item) {
                const fallbackName = root._fallbackNameForWindow(win);
                const appId = resolved
                    ? (resolved.id.endsWith(".desktop") ? resolved.id : (resolved.id + ".desktop"))
                    : "";
                item = {
                    key: key,
                    appId: appId,
                    app: resolved,
                    name: resolved ? resolved.name : fallbackName,
                    iconSource: resolved ? resolved.iconSource : "",
                    initial: (resolved ? resolved.name : fallbackName).charAt(0).toUpperCase(),
                    isPinned: false,
                    windows: [],
                    windowCount: 0,
                    isRunning: false,
                    isActive: false,
                    allMinimized: false
                };
                byKey[key] = item;
                items.push(item);
            }

            item.windows.push(win);
            item.windowCount = item.windows.length;
            item.isRunning = true;
            if (win.active)
                item.isActive = true;
        }

        // 3) Calcular si todas las ventanas de cada app están minimizadas
        for (let k = 0; k < items.length; k++) {
            const it = items[k];
            if (it.windows.length > 0) {
                let allMin = true;
                for (let m = 0; m < it.windows.length; m++) {
                    if (!it.windows[m].minimized) {
                        allMin = false;
                        break;
                    }
                }
                it.allMinimized = allMin;
            }
        }

        return items;
    }

    function refresh() {
        root._sendCommand({ action: "refresh" });
    }

    function activateWindow(winId) {
        if (!winId)
            return;
        root._sendCommand({ action: "activate", id: String(winId) });
    }

    function minimizeWindow(winId) {
        if (!winId)
            return;
        root._sendCommand({ action: "minimize", id: String(winId) });
    }

    function closeWindow(winId) {
        if (!winId)
            return;
        root._sendCommand({ action: "close", id: String(winId) });
    }

    // Clic izquierdo inteligente:
    // - Sin ventanas abiertas: lanza la app
    // - 1 ventana abierta: minimiza si ya es la activa visible; si no, la enfoca/desminimiza
    // - 2+ ventanas abiertas: cicla entre ellas (o enfoca la primera si ninguna estaba activa)
    function handleTaskClick(item) {
        if (!item)
            return;
        const wins = item.windows || [];
        if (wins.length === 0) {
            if (item.app)
                AppsService.launch(item.app);
            return;
        }

        if (wins.length === 1) {
            const w = wins[0];
            if (w.active && !w.minimized)
                root.minimizeWindow(w.id);
            else
                root.activateWindow(w.id);
            return;
        }

        let activeIdx = -1;
        for (let i = 0; i < wins.length; i++) {
            if (wins[i].active) {
                activeIdx = i;
                break;
            }
        }

        if (activeIdx >= 0) {
            const nextIdx = (activeIdx + 1) % wins.length;
            root.activateWindow(wins[nextIdx].id);
            return;
        }

        // Ninguna activa: prioriza una ventana no minimizada; si todas están minimizadas, abre la primera
        for (let j = 0; j < wins.length; j++) {
            if (!wins[j].minimized) {
                root.activateWindow(wins[j].id);
                return;
            }
        }
        root.activateWindow(wins[0].id);
    }

    function closeTaskWindow(item) {
        if (!item)
            return;
        const wins = item.windows || [];
        if (wins.length === 0)
            return;
        for (let i = 0; i < wins.length; i++) {
            if (wins[i].active) {
                root.closeWindow(wins[i].id);
                return;
            }
        }
        root.closeWindow(wins[0].id);
    }
}
