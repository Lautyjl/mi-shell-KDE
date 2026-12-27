pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Singleton {
    id: root

    // Ventanas reales reportadas por KWin 6.8.4 Wayland vía el binario nativo en Rust
    // Formato: [{ id, title, resourceClass, resourceName, desktopFileName, active, minimized, pid }]
    property var windows: []
    property string activeWindowId: ""
    property bool available: false

    // Escritorios virtuales reales reportados reactivamente por el mismo bridge en Rust
    // Formato: [{ position, id, name }]
    property var desktops: []
    property string currentDesktopId: ""
    property bool desktopsAvailable: false

    // Telemetría de hardware emitida cada 2 s por el bridge en Rust (consumida por SystemService)
    signal telemetryReceived(var data)

    // Estado de OBS Studio WebSocket v5 emitido por el bridge en Rust (consumido por ObsService)
    readonly property bool bridgeRunning: bridgeProcess.running
    signal obsReceived(var data)
    signal bridgeStarted()

    // Motor propio de Tiling dinámico estilo Hyprland (Dwindle en KWin 6, v1.7.0)
    readonly property bool tilingEnabled: Config.tilingEnabled
    property var floatingWindowIds: []
    property int tilingFloatingCount: 0
    readonly property bool activeWindowIsFloating: {
        const id = String(root.activeWindowId || "");
        if (!id)
            return false;
        const list = root.floatingWindowIds || [];
        return list.indexOf(id) !== -1;
    }

    // Orden estable de aparición para ciclar de forma predecible entre ventanas de una misma app
    property var _windowOrder: ({})
    property int _orderSeq: 0

    // Binario nativo instalado por scripts/build-native.sh fuera del repositorio
    readonly property string _bridgePath: Quickshell.env("HOME") + "/.local/bin/mi-shell-kde-window-bridge"

    Component.onCompleted: {
        if (Config.userConfigLoaded && bridgeProcess.running)
            root.syncTiling();
    }

    Component.onDestruction: {
        if (bridgeProcess.running) {
            bridgeProcess.write("{\"action\":\"quit\"}\n");
            bridgeProcess.running = false;
        }
    }

    Connections {
        target: Config
        function onUserConfigLoadedChanged() {
            if (Config.userConfigLoaded && bridgeProcess.running)
                root.syncTiling();
        }
        function onTilingEnabledChanged() {
            tilingSyncTimer.stop();
            if (Config.userConfigLoaded)
                root.syncTiling();
        }
        function onTilingInnerGapChanged() {
            if (Config.userConfigLoaded && Config.tilingEnabled)
                tilingSyncTimer.restart();
        }
        function onTilingOuterGapChanged() {
            if (Config.userConfigLoaded && Config.tilingEnabled)
                tilingSyncTimer.restart();
        }
        function onTilingMasterRatioChanged() {
            if (Config.userConfigLoaded && Config.tilingEnabled)
                tilingSyncTimer.restart();
        }
        function onTilingExcludedClassesChanged() {
            if (Config.userConfigLoaded && Config.tilingEnabled)
                tilingSyncTimer.restart();
        }
    }

    Timer {
        id: tilingSyncTimer
        interval: 120
        repeat: false
        onTriggered: root.syncTiling()
    }

    Process {
        id: bridgeProcess
        command: [root._bridgePath]
        stdinEnabled: true
        running: true
        onRunningChanged: {
            if (running) {
                root.bridgeStarted();
                if (Config.userConfigLoaded)
                    tilingSyncTimer.restart();
            }
        }
        stdout: SplitParser {
            onRead: function(line) {
                root._handleBridgeLine(line);
            }
        }
        onExited: function() {
            root.available = false;
            root.desktopsAvailable = false;
            root.floatingWindowIds = [];
            root.tilingFloatingCount = 0;
            root.obsReceived({
                connected: false,
                recording: false,
                paused: false,
                recordTimeMs: 0,
                error: "",
                lastError: ""
            });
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
            if (msg.type === "desktops" && Array.isArray(msg.desktops)) {
                root.desktops = msg.desktops;
                if (typeof msg.current === "string")
                    root.currentDesktopId = msg.current;
                root.desktopsAvailable = msg.desktops.length > 0;
                return;
            }
            if (msg.type === "currentDesktop" && typeof msg.current === "string") {
                root.currentDesktopId = msg.current;
                return;
            }
            if (msg.type === "telemetry") {
                root.telemetryReceived(msg);
                return;
            }
            if (msg.type === "obs") {
                root.obsReceived(msg);
                return;
            }
            if (msg.type === "tiling") {
                if (Array.isArray(msg.floatingWindowIds))
                    root.floatingWindowIds = msg.floatingWindowIds;
                const fc = Number(msg.floatingCount);
                root.tilingFloatingCount = isFinite(fc) && fc >= 0 ? Math.round(fc) : root.floatingWindowIds.length;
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
        if (!bridgeProcess.running || !obj || typeof obj !== "object")
            return false;
        let line = "";
        try {
            line = JSON.stringify(obj);
        } catch (err) {
            return false;
        }
        if (!line || line.length === 0)
            return false;
        bridgeProcess.write(line.endsWith("\n") ? line : (line + "\n"));
        return true;
    }

    function sendObsCommand(obj) {
        return root._sendCommand(obj);
    }

    function syncTiling() {
        return root._sendCommand({
            action: "tiling_sync",
            enabled: Boolean(Config.tilingEnabled),
            innerGap: Config.tilingInnerGap,
            outerGap: Config.tilingOuterGap,
            masterRatio: Config.tilingMasterRatio,
            excludedClasses: Config.tilingExcludedClasses || []
        });
    }

    function toggleTiling() {
        Config.toggleTilingEnabled();
    }

    function retile() {
        if (!Config.tilingEnabled)
            return false;
        return root._sendCommand({ action: "tiling_retile" });
    }

    function toggleFloatActive() {
        if (!Config.tilingEnabled)
            return false;
        return root._sendCommand({ action: "tiling_toggle_float_active" });
    }

    function swapMaster() {
        if (!Config.tilingEnabled)
            return false;
        return root._sendCommand({ action: "tiling_swap_master" });
    }

    function _stripDesktopExt(id) {
        const raw = String(id || "").trim().toLowerCase();
        return raw.endsWith(".desktop") ? raw.slice(0, -8) : raw;
    }

    function _compactKey(str) {
        let s = root._stripDesktopExt(str);
        if (s.endsWith(".appimage"))
            s = s.slice(0, -9);
        return s.replace(/[^a-z0-9]+/g, "");
    }

    function _normalizeText(str) {
        return String(str || "")
            .toLowerCase()
            .normalize("NFD")
            .replace(/[\u0300-\u036f]/g, "")
            .trim();
    }

    readonly property var _appAliasGroups: [
        ["brave", "brave-browser", "brave-origin", "brave-browser-beta", "brave-browser-nightly"],
        ["chrome", "google-chrome", "google-chrome-stable", "google-chrome-beta", "google-chrome-unstable"],
        ["chromium", "chromium-browser", "org.chromium.Chromium"],
        ["firefox", "org.mozilla.firefox", "firefox-esr"],
        ["code", "vscode", "code-oss", "visual-studio-code", "com.visualstudio.code"],
        ["zed", "dev.zed.Zed"],
        ["kitty", "kitty-terminal"],
        ["konsole", "org.kde.konsole"],
        ["dolphin", "org.kde.dolphin"],
        ["obsidian", "md.obsidian.Obsidian"],
        ["discord", "com.discordapp.Discord", "vesktop", "dev.vencord.Vesktop"],
        ["telegram", "telegram-desktop", "org.telegram.desktop"],
        ["slack", "com.slack.Slack"],
        ["spotify", "com.spotify.Client"],
        ["steam", "com.valvesoftware.Steam"],
        ["signal", "org.signal.Signal"],
        ["thunderbird", "org.mozilla.Thunderbird"],
        ["whatsapp", "whatsapp-web", "whatsapp-for-linux", "com.rtosta.zapzap"],
        ["vlc", "org.videolan.VLC"],
        ["obs", "obs-studio", "com.obsproject.Studio"]
    ]

    readonly property var _genericNotifNames: ({
        "sistema": true,
        "system": true,
        "notification": true,
        "notifications": true,
        "notificacion": true,
        "notificaciones": true,
        "notifysend": true,
        "desktop": true,
        "escritorio": true,
        "app": true,
        "application": true,
        "aplicacion": true,
        "linux": true
    })

    function _expandAppAliases(rawCandidates) {
        const directKeys = ({});
        const aliasKeys = ({});
        const directStripped = ({});
        const list = rawCandidates || [];

        for (let i = 0; i < list.length; i++) {
            const raw = String(list[i] || "").trim();
            if (raw.length === 0)
                continue;
            const stripped = root._stripDesktopExt(raw);
            const compact = root._compactKey(raw);
            if (compact.length < 2 || root._genericNotifNames[compact])
                continue;
            directStripped[stripped] = true;
            directKeys[compact] = true;

            // Si tiene formato inverso (ej. org.kde.dolphin / com.spotify.Client), añadir último segmento
            const parts = stripped.split(".");
            if (parts.length >= 2) {
                const lastCompact = root._compactKey(parts[parts.length - 1]);
                if (lastCompact.length >= 3 && !root._genericNotifNames[lastCompact])
                    aliasKeys[lastCompact] = true;
            }
        }

        const groups = root._appAliasGroups;
        for (let g = 0; g < groups.length; g++) {
            const grp = groups[g];
            let matched = false;
            for (let m = 0; m < grp.length; m++) {
                const gk = root._compactKey(grp[m]);
                if (directKeys[gk] || aliasKeys[gk]) {
                    matched = true;
                    break;
                }
            }
            if (!matched)
                continue;
            for (let n = 0; n < grp.length; n++) {
                const gk = root._compactKey(grp[n]);
                if (gk.length >= 2 && !directKeys[gk])
                    aliasKeys[gk] = true;
            }
        }

        return {
            directStripped: directStripped,
            directKeys: directKeys,
            aliasKeys: aliasKeys
        };
    }

    function _isTokenMatch(needle, haystack) {
        if (!needle || !haystack || needle.length < 4 || haystack.length < 4)
            return false;
        const hNorm = root._stripDesktopExt(haystack);
        const tokens = hNorm.split(/[^a-z0-9]+/);
        for (let i = 0; i < tokens.length; i++) {
            if (tokens[i] === needle)
                return true;
        }
        return false;
    }

    function findAppForNotification(desktopEntry, appName, appIcon) {
        const desk = String(desktopEntry || "").trim();
        const name = String(appName || "").trim();
        const icon = String(appIcon || "").trim();

        const rawCandidates = [];
        if (desk.length > 0)
            rawCandidates.push(desk);
        if (name.length > 0)
            rawCandidates.push(name);
        if (icon.length > 0 && !icon.startsWith("/") && !icon.startsWith("file://") && !icon.startsWith("image://"))
            rawCandidates.push(icon);

        for (let i = 0; i < rawCandidates.length; i++) {
            const cKey = root._compactKey(rawCandidates[i]);
            if (cKey.length < 2 || root._genericNotifNames[cKey])
                continue;
            const exact = AppsService.findById(rawCandidates[i]);
            if (exact)
                return exact;
        }

        const expanded = root._expandAppAliases(rawCandidates);
        const apps = AppsService.apps || [];
        const nameNorm = root._normalizeText(name);
        const nameIsGeneric = nameNorm.length < 2 || Boolean(root._genericNotifNames[root._compactKey(name)]);

        let bestApp = null;
        let bestScore = 0;

        for (let a = 0; a < apps.length; a++) {
            const app = apps[a];
            const aidStripped = root._stripDesktopExt(app.id || "");
            const aidCompact = root._compactKey(app.id || "");
            const wmCompact = root._compactKey(app.startupClass || "");
            const execCompact = root._compactKey(app.execBasename || "");
            const appNameNorm = app.nameNorm || root._normalizeText(app.name || "");
            let score = 0;

            if (expanded.directStripped[aidStripped])
                score = Math.max(score, 120);
            if (expanded.directKeys[aidCompact] || (wmCompact.length >= 2 && expanded.directKeys[wmCompact]))
                score = Math.max(score, 105);
            if (execCompact.length >= 3 && expanded.directKeys[execCompact])
                score = Math.max(score, 95);
            if (!nameIsGeneric && appNameNorm === nameNorm)
                score = Math.max(score, 100);
            if (expanded.aliasKeys[aidCompact] || (wmCompact.length >= 2 && expanded.aliasKeys[wmCompact]) || (execCompact.length >= 3 && expanded.aliasKeys[execCompact]))
                score = Math.max(score, 85);
            if (!nameIsGeneric && nameNorm.length >= 4 && (appNameNorm.startsWith(nameNorm) || root._isTokenMatch(root._compactKey(nameNorm), app.id || "")))
                score = Math.max(score, 70);

            if (score > bestScore) {
                bestScore = score;
                bestApp = app;
            }
        }

        return bestScore >= 70 ? bestApp : null;
    }

    function findWindowForNotification(desktopEntry, appName, summary, appIcon) {
        const wins = root.windows || [];
        if (wins.length === 0)
            return null;

        const desk = String(desktopEntry || "").trim();
        const name = String(appName || "").trim();
        const sum = String(summary || "").trim();
        const icon = String(appIcon || "").trim();

        const rawCandidates = [];
        if (desk.length > 0)
            rawCandidates.push(desk);
        if (name.length > 0)
            rawCandidates.push(name);
        if (icon.length > 0 && !icon.startsWith("/") && !icon.startsWith("file://") && !icon.startsWith("image://"))
            rawCandidates.push(icon);

        const deskStripped = root._stripDesktopExt(desk);
        const expanded = root._expandAppAliases(rawCandidates);
        const targetApp = root.findAppForNotification(desk, name, icon);
        const targetAppKey = targetApp && targetApp.id ? root._stripDesktopExt(targetApp.id) : "";

        const directKeyList = Object.keys(expanded.directKeys);
        const aliasKeyList = Object.keys(expanded.aliasKeys);
        const sumNorm = root._normalizeText(sum);
        const nameNorm = root._normalizeText(name);
        const nameIsGeneric = nameNorm.length < 2 || Boolean(root._genericNotifNames[root._compactKey(name)]);
        const sumIsGeneric = sumNorm.length < 3 || Boolean(root._genericNotifNames[root._compactKey(sum)]);

        let bestWin = null;
        let bestScore = 0;

        for (let i = 0; i < wins.length; i++) {
            const w = wins[i];
            if (!w || !w.id)
                continue;

            const wDesk = root._stripDesktopExt(w.desktopFileName || "");
            const wClass = root._stripDesktopExt(w.resourceClass || "");
            const wName = root._stripDesktopExt(w.resourceName || "");
            const wDeskCompact = root._compactKey(wDesk);
            const wClassCompact = root._compactKey(wClass);
            const wNameCompact = root._compactKey(wName);
            const wTitleNorm = root._normalizeText(w.title || "");
            const wResolved = root._resolveAppForWindow(w);
            const wResolvedKey = wResolved && wResolved.id ? root._stripDesktopExt(wResolved.id) : "";

            let appScore = 0;

            if (deskStripped.length > 0 && wDesk.length > 0 && wDesk === deskStripped)
                appScore = Math.max(appScore, 120);
            if (targetAppKey.length > 0 && wResolvedKey.length > 0 && wResolvedKey === targetAppKey)
                appScore = Math.max(appScore, 110);
            if ((wClass.length > 0 && expanded.directStripped[wClass]) || (wName.length > 0 && expanded.directStripped[wName]))
                appScore = Math.max(appScore, 95);
            if (
                (wDeskCompact.length >= 2 && expanded.directKeys[wDeskCompact])
                || (wClassCompact.length >= 2 && expanded.directKeys[wClassCompact])
                || (wNameCompact.length >= 2 && expanded.directKeys[wNameCompact])
            ) {
                appScore = Math.max(appScore, 85);
            }
            if (
                (wDeskCompact.length >= 2 && expanded.aliasKeys[wDeskCompact])
                || (wClassCompact.length >= 2 && expanded.aliasKeys[wClassCompact])
                || (wNameCompact.length >= 2 && expanded.aliasKeys[wNameCompact])
            ) {
                appScore = Math.max(appScore, 75);
            }

            if (appScore === 0) {
                for (let d = 0; d < directKeyList.length; d++) {
                    const dk = directKeyList[d];
                    if (
                        root._isTokenMatch(dk, wDesk)
                        || root._isTokenMatch(dk, wClass)
                        || root._isTokenMatch(dk, wName)
                    ) {
                        appScore = Math.max(appScore, 60);
                        break;
                    }
                }
            }
            if (appScore === 0) {
                for (let al = 0; al < aliasKeyList.length; al++) {
                    const ak = aliasKeyList[al];
                    if (
                        root._isTokenMatch(ak, wDesk)
                        || root._isTokenMatch(ak, wClass)
                        || root._isTokenMatch(ak, wName)
                    ) {
                        appScore = Math.max(appScore, 55);
                        break;
                    }
                }
            }

            let score = appScore;
            if (appScore > 0) {
                if (!sumIsGeneric && sumNorm.length >= 3 && wTitleNorm.indexOf(sumNorm) !== -1)
                    score += 25;
                if (!nameIsGeneric && nameNorm.length >= 3 && wTitleNorm.indexOf(nameNorm) !== -1)
                    score += 15;
            } else {
                // Fallback para web apps / PWAs cuando no coincide desktopEntry ni resourceClass
                if (!nameIsGeneric && nameNorm.length >= 4 && wTitleNorm.indexOf(nameNorm) !== -1)
                    score = 40;
                else if (!sumIsGeneric && sumNorm.length >= 5 && wTitleNorm.indexOf(sumNorm) !== -1)
                    score = 35;
            }

            if (score <= 0)
                continue;

            // Desempate sutil: priorizar ventanas visibles o ya activas
            if (!w.minimized)
                score += 2;
            if (w.active)
                score += 1;

            if (score > bestScore) {
                bestScore = score;
                bestWin = w;
            }
        }

        return bestWin;
    }

    function activateWindowForNotification(desktopEntry, appName, summary, appIcon) {
        const win = root.findWindowForNotification(desktopEntry, appName, summary, appIcon);
        if (!win || !win.id)
            return false;
        root.activateWindow(win.id);
        return true;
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

        // Búsqueda secundaria insensible a mayúsculas por id y StartupWMClass
        const apps = AppsService.apps || [];
        for (let c = 0; c < candidates.length; c++) {
            const target = root._stripDesktopExt(candidates[c]);
            if (target.length === 0)
                continue;
            for (let j = 0; j < apps.length; j++) {
                const a = apps[j];
                const aid = root._stripDesktopExt(a.id);
                const wm = root._stripDesktopExt(a.startupClass || "");
                if (aid === target || (wm.length > 0 && wm === target))
                    return a;
            }
        }

        // Búsqueda compacta (ignora guiones, espacios y .AppImage) en id y StartupWMClass
        for (let k = 0; k < candidates.length; k++) {
            const ckey = root._compactKey(candidates[k]);
            if (ckey.length < 3)
                continue;
            for (let m = 0; m < apps.length; m++) {
                const a = apps[m];
                const aidCompact = root._compactKey(a.id);
                const wmCompact = root._compactKey(a.startupClass || "");
                if (aidCompact === ckey || (wmCompact.length >= 3 && wmCompact === ckey))
                    return a;
            }
        }

        // Respaldo único por nombre base del ejecutable / .AppImage (excluye lanzadores genéricos)
        const genericRunners = {
            "steam": true, "lutris": true, "love": true, "flatpak": true,
            "python": true, "python3": true, "java": true, "wine": true,
            "bash": true, "electron": true, "chromium": true, "chrome": true,
            "firefox": true, "quickshell": true
        };
        for (let p = 0; p < candidates.length; p++) {
            const ckey = root._compactKey(candidates[p]);
            if (ckey.length < 4 || genericRunners[ckey])
                continue;
            let matched = null;
            let ambiguous = false;
            for (let q = 0; q < apps.length; q++) {
                const a = apps[q];
                const execCompact = root._compactKey(a.execBasename || "");
                if (execCompact.length < 4 || genericRunners[execCompact])
                    continue;
                if (execCompact === ckey) {
                    if (matched) {
                        ambiguous = true;
                        break;
                    }
                    matched = a;
                }
            }
            if (matched && !ambiguous)
                return matched;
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

    function refreshDesktops() {
        root._sendCommand({ action: "refresh_desktops" });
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

    function closeAppWindow(app) {
        if (!app || !app.id)
            return;
        const targetKey = root._stripDesktopExt(app.id);
        const wins = root.windows || [];
        let fallbackId = "";
        for (let i = 0; i < wins.length; i++) {
            const w = wins[i];
            const resolved = root._resolveAppForWindow(w);
            const key = root._canonicalWindowKey(w, resolved);
            if (key !== targetKey)
                continue;
            if (w.active) {
                root.closeWindow(w.id);
                return;
            }
            if (fallbackId.length === 0)
                fallbackId = String(w.id || "");
        }
        if (fallbackId.length > 0)
            root.closeWindow(fallbackId);
    }
}
