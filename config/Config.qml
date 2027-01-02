pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Ruta de configuración persistente de usuario (fuera del repositorio Git)
    readonly property string configDir: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        const base = (xdg && xdg.length > 0) ? xdg : (Quickshell.env("HOME") + "/.config");
        return base + "/mi-shell-KDE";
    }
    readonly property string userConfigPath: root.configDir + "/user-config.json"
    property bool userConfigLoaded: false
    property bool _pendingSave: false
    property bool backupBusy: exportConfigProcess.running || importConfigProcess.running
    property string _importBuffer: ""
    property string _exportTargetPath: ""
    property string _importSourcePath: ""

    signal configExportFinished(bool ok, string message)
    signal configImportFinished(bool ok, string message)

    // Valores por defecto persistentes (usados al iniciar y en resetToDefaults)
    readonly property string defaultBarPosition: "top"
    readonly property string defaultBarStyle: "docked"
    readonly property int defaultBarFloatingMargin: 6
    readonly property real defaultUiScale: 1.0
    readonly property real defaultBarOpacity: 0.92
    readonly property real defaultPanelOpacity: 0.82
    readonly property string defaultColorPreset: "monochrome"
    readonly property string defaultAnimationPreset: "smooth"
    readonly property bool defaultBarShowPinnedApps: true
    readonly property string defaultTaskbarMiddleClickAction: "new-instance"
    readonly property bool defaultBarShowMedia: true
    readonly property bool defaultBarShowTray: true
    readonly property bool defaultEnableMusicVisualizer: true
    readonly property bool defaultEnableDock: false
    readonly property bool defaultDockAutoHide: false
    readonly property int defaultDockBottomOffset: 56
    readonly property bool defaultSyncKdeAccent: false
    readonly property bool defaultEnableOsd: true
    readonly property bool defaultEnableNotifications: true
    readonly property bool defaultDoNotDisturb: false
    readonly property bool defaultEnableDynamicIsland: false
    readonly property bool defaultEnableWeather: true
    readonly property string defaultWeatherCity: "Quilmes"
    readonly property real defaultWeatherLat: -34.7206
    readonly property real defaultWeatherLon: -58.2546
    readonly property bool defaultEnableCalendarEvents: true
    readonly property string defaultIcalUrl: ""
    readonly property bool defaultShowHubProfile: true
    readonly property string defaultProfileName: ""
    readonly property string defaultProfileAvatarPath: ""
    readonly property bool defaultEnableObsControl: true
    readonly property string defaultObsHost: "127.0.0.1"
    readonly property int defaultObsPort: 4455
    readonly property string defaultObsPassword: ""
    readonly property string defaultMusicPopupMode: "classic"
    readonly property string defaultSessionMenuStyle: "compact"
    readonly property string defaultLauncherLayout: "grid"
    readonly property string defaultLauncherStyle: "center"
    readonly property var defaultRecentApps: []
    readonly property var defaultHiddenApps: []
    readonly property var defaultRecentEmojis: []
    readonly property bool defaultEnableWallpaperPicker: true
    readonly property string defaultWallpaperVideoDir: "~/Vídeos/fondos animados"
    readonly property string defaultWallpaperImageDir: "~/Imágenes"
    readonly property var defaultWallpaperDirectories: [
        root.defaultWallpaperVideoDir,
        root.defaultWallpaperImageDir
    ]
    readonly property var defaultPinnedApps: [
        "brave-origin.desktop",          // Navegador (alternativa: "org.mozilla.firefox.desktop")
        "kitty.desktop",                 // Terminal (alternativa: "org.kde.konsole.desktop")
        "org.kde.dolphin.desktop",       // Gestor de archivos
        "dev.zed.Zed.desktop",           // Editor de texto/código (Zed)
        "md.obsidian.Obsidian.desktop",  // Notas (Flatpak)
        "systemsettings.desktop"         // Preferencias del sistema
    ]

    // Interruptores de módulos (solo los activos se cargan desde shell.qml)
    property bool enableBar: true
    property bool enableHub: true
    property bool enableDock: root.defaultEnableDock
    property bool enableLauncher: true
    property bool enableControlCenter: true
    property bool enableSettings: true
    property bool enableOsd: root.defaultEnableOsd
    property bool enableNotifications: root.defaultEnableNotifications
    property bool doNotDisturb: root.defaultDoNotDisturb
    property bool enableDynamicIsland: root.defaultEnableDynamicIsland
    property bool enableWeather: root.defaultEnableWeather
    property bool enableCalendarEvents: root.defaultEnableCalendarEvents
    property bool enableObsControl: root.defaultEnableObsControl
    property bool enableWallpaperPicker: root.defaultEnableWallpaperPicker

    // Posición, escala y estilo general
    // Valores soportados para barPosition: "top" | "bottom"
    property string barPosition: root.defaultBarPosition
    // Valores soportados para barStyle: "docked" | "floating"
    property string barStyle: root.defaultBarStyle
    property int barFloatingMargin: root.defaultBarFloatingMargin
    property real uiScale: root.defaultUiScale
    property real barOpacity: root.defaultBarOpacity
    property real panelOpacity: root.defaultPanelOpacity
    // Valores soportados para colorPreset: "monochrome" | "tokyo-night" | "catppuccin-mocha" | "nord" | "gruvbox-dark" | "dynamic"
    property string colorPreset: root.defaultColorPreset
    // Valores soportados para animationPreset: "smooth" | "snappy" | "none"
    property string animationPreset: root.defaultAnimationPreset
    property bool syncKdeAccent: root.defaultSyncKdeAccent

    // Comportamiento de la barra
    readonly property bool barFloating: root.barStyle === "floating"
    property bool barReserveSpace: true
    property bool showSeconds: false
    property bool showCpuRam: true
    property bool showVirtualDesktops: true
    property bool showOverviewButton: true
    property bool showActiveWindow: false
    property bool showDate: true
    property bool barShowPinnedApps: root.defaultBarShowPinnedApps
    // Valores soportados para taskbarMiddleClickAction: "new-instance" | "close"
    property string taskbarMiddleClickAction: root.defaultTaskbarMiddleClickAction
    property bool barShowMedia: root.defaultBarShowMedia
    property bool barShowTray: root.defaultBarShowTray
    property bool enableMusicVisualizer: root.defaultEnableMusicVisualizer

    // Intervalos de actualización (en ms)
    property int statsIntervalMs: 2000

    // Paso de volumen con la rueda del ratón (0.05 = 5%)
    property real volumeStep: 0.05
    property real maxVolume: 1.0

    // Texto alternativo si KWin no expone título de ventana por Wayland
    property string fallbackWindowTitle: "Escritorio"

    // Configuración del launcher (v1.3.0: tarjeta flotante "grid" | "list")
    // Valores soportados para launcherLayout: "grid" | "list" (migra "fullscreen" -> "grid", "compact" -> "list")
    property string launcherLayout: root.defaultLauncherLayout
    // Valores soportados para launcherStyle: "center" | "kde"
    property string launcherStyle: root.defaultLauncherStyle
    property int clipboardMaxItems: 50
    property int emojiRecentMaxItems: 18
    property int recentAppsMaxItems: 10
    property var recentApps: root.defaultRecentApps.slice()
    property var hiddenApps: root.defaultHiddenApps.slice()
    property var recentEmojis: root.defaultRecentEmojis.slice()

    // Selector rápido de fondos (v1.0.0; carpetas dedicadas de imagen y video en v1.9.0)
    property string wallpaperVideoDir: root.defaultWallpaperVideoDir
    property string wallpaperImageDir: root.defaultWallpaperImageDir
    property var wallpaperDirectories: root.defaultWallpaperDirectories.slice()

    // Configuración de OSD, notificaciones e Isla Dinámica (Fase 8)
    property int osdTimeoutMs: 1800
    property int notificationTimeoutMs: 5000
    property int notificationMaxVisible: 4
    property int notificationMaxHistory: 60

    // Configuración de clima en calendario (Fase 9 - Open-Meteo)
    property string weatherCity: root.defaultWeatherCity
    property real weatherLat: root.defaultWeatherLat
    property real weatherLon: root.defaultWeatherLon
    property int weatherRefreshIntervalMs: 30 * 60 * 1000

    // Configuración de eventos iCal en Hub Central (Fase 11A)
    property string icalUrl: root.defaultIcalUrl
    property int calendarEventsRefreshIntervalMs: 30 * 60 * 1000

    // Perfil personalizable en el Hub Central (v1.6.0)
    property bool showHubProfile: root.defaultShowHubProfile
    property string profileName: root.defaultProfileName
    property string profileAvatarPath: root.defaultProfileAvatarPath

    // Configuración de OBS Studio WebSocket v5 (Fase 11B)
    property string obsHost: root.defaultObsHost
    property int obsPort: root.defaultObsPort
    property string obsPassword: root.defaultObsPassword

    // Modos visuales de música y menú de sesión (Fase 11B)
    // Valores soportados para musicPopupMode: "classic" | "waves"
    property string musicPopupMode: root.defaultMusicPopupMode
    // Valores soportados para sessionMenuStyle: "compact" | "fullscreen"
    property string sessionMenuStyle: root.defaultSessionMenuStyle

    // Aplicaciones ancladas compartidas (barra única y dock opcional)
    // IDs .desktop reales instalados en Fedora
    property var pinnedApps: root.defaultPinnedApps.slice()

    // Alias de compatibilidad para el módulo dock opcional (Fase 3)
    property alias dockPinnedApps: root.pinnedApps

    // Configuración del dock flotante opcional (Fase 3)
    // Valores soportados para dockPosition: "bottom" | "left" | "right"
    property string dockPosition: "bottom"
    property bool dockAutoHide: root.defaultDockAutoHide
    // Margen inferior en px (bajar a 8 cuando se oculte el panel nativo de KDE para evitar superposición)
    property int dockBottomOffset: root.defaultDockBottomOffset

    Component.onCompleted: root.loadUserConfig()

    // --- Persistencia de preferencias de usuario (~/.config/mi-shell-KDE/user-config.json) ---
    Process {
        id: loadConfigProcess
        command: [
            "/usr/bin/sh", "-c",
            "if [ -f \"$1\" ]; then cat \"$1\"; fi",
            "--",
            root.userConfigPath
        ]
        stdout: StdioCollector {
            onStreamFinished: root._applyUserConfigJson(this.text)
        }
        onExited: function() {
            root.userConfigLoaded = true;
            if (root._pendingSave) {
                root._pendingSave = false;
                root.saveUserConfig();
            }
        }
    }

    Process {
        id: saveConfigProcess
        onExited: function() {
            if (root._pendingSave) {
                root._pendingSave = false;
                root.saveUserConfig();
            }
        }
    }

    Process {
        id: exportConfigProcess
        stderr: StdioCollector {
            id: exportStderr
        }
        onExited: function(exitCode) {
            if (exitCode === 0) {
                root.configExportFinished(true, "Configuración exportada en " + root._exportTargetPath);
            } else {
                const errText = String(exportStderr.text || "").trim();
                root.configExportFinished(
                    false,
                    errText.length > 0 ? errText.split("\n")[0] : "No se pudo exportar la configuración."
                );
            }
        }
    }

    Process {
        id: importConfigProcess
        stdout: StdioCollector {
            onStreamFinished: root._importBuffer = String(this.text || "")
        }
        stderr: StdioCollector {
            id: importStderr
        }
        onExited: function(exitCode) {
            if (exitCode !== 0) {
                const errText = String(importStderr.text || "").trim();
                root._importBuffer = "";
                root.configImportFinished(
                    false,
                    errText.length > 0 ? errText.split("\n")[0] : "No se pudo leer el archivo seleccionado."
                );
                return;
            }
            const raw = root._importBuffer;
            root._importBuffer = "";
            root._processImportedConfigJson(raw);
        }
    }

    Timer {
        id: saveDebounceTimer
        interval: 180
        repeat: false
        onTriggered: root.saveUserConfig()
    }

    function _sanitizeBarPosition(value) {
        return value === "bottom" ? "bottom" : "top";
    }

    function _sanitizeTaskbarMiddleClickAction(value) {
        return value === "close" ? "close" : "new-instance";
    }

    function _sanitizeBarStyle(value) {
        return value === "floating" ? "floating" : "docked";
    }

    function _sanitizeBarFloatingMargin(value) {
        const n = Number(value);
        if (!isFinite(n))
            return root.defaultBarFloatingMargin;
        return Math.round(Math.max(2, Math.min(24, n)));
    }

    function _sanitizeColorPreset(value) {
        const allowed = ["monochrome", "tokyo-night", "catppuccin-mocha", "nord", "gruvbox-dark", "dynamic"];
        return allowed.indexOf(value) !== -1 ? value : root.defaultColorPreset;
    }

    function _sanitizeAnimationPreset(value) {
        const allowed = ["smooth", "snappy", "none"];
        return allowed.indexOf(value) !== -1 ? value : root.defaultAnimationPreset;
    }

    function _sanitizeUiScale(value) {
        const n = Number(value);
        if (!isFinite(n))
            return root.defaultUiScale;
        return Math.round(Math.max(0.85, Math.min(1.5, n)) * 100) / 100;
    }

    function _sanitizeBarOpacity(value) {
        const n = Number(value);
        if (!isFinite(n))
            return root.defaultBarOpacity;
        return Math.round(Math.max(0.4, Math.min(1.0, n)) * 100) / 100;
    }

    function _sanitizePanelOpacity(value) {
        const n = Number(value);
        if (!isFinite(n))
            return root.defaultPanelOpacity;
        return Math.round(Math.max(0.45, Math.min(1.0, n)) * 100) / 100;
    }

    function _sanitizeWeatherCity(value) {
        const s = String(value || "").trim();
        return s.length > 0 ? s.slice(0, 64) : root.defaultWeatherCity;
    }

    function _sanitizeWeatherLat(value) {
        const n = Number(value);
        if (!isFinite(n))
            return root.defaultWeatherLat;
        return Math.round(Math.max(-90, Math.min(90, n)) * 10000) / 10000;
    }

    function _sanitizeWeatherLon(value) {
        const n = Number(value);
        if (!isFinite(n))
            return root.defaultWeatherLon;
        return Math.round(Math.max(-180, Math.min(180, n)) * 10000) / 10000;
    }

    function _sanitizeIcalUrl(value) {
        const s = String(value || "").trim();
        if (s.length === 0)
            return "";
        return s.slice(0, 2048);
    }

    function _sanitizeProfileName(value) {
        const s = String(value || "").trim();
        if (s.length === 0)
            return "";
        return s.slice(0, 64);
    }

    function _sanitizeProfileAvatarPath(value) {
        let s = String(value || "").trim();
        if (s.length === 0)
            return "";
        if (s.startsWith("file://"))
            s = decodeURIComponent(s.slice(7));
        return s.slice(0, 1024);
    }

    function _sanitizeObsHost(value) {
        const s = String(value || "").trim();
        return s.length > 0 ? s.slice(0, 128) : root.defaultObsHost;
    }

    function _sanitizeObsPort(value) {
        const n = Number(value);
        if (!isFinite(n))
            return root.defaultObsPort;
        return Math.round(Math.max(1, Math.min(65535, n)));
    }

    function _sanitizeObsPassword(value) {
        return String(value || "").slice(0, 256);
    }

    function _sanitizeMusicPopupMode(value) {
        return value === "waves" ? "waves" : "classic";
    }

    function _sanitizeSessionMenuStyle(value) {
        return value === "fullscreen" ? "fullscreen" : "compact";
    }

    function _sanitizeLauncherLayout(value) {
        if (value === "list" || value === "compact")
            return "list";
        if (value === "grid" || value === "fullscreen")
            return "grid";
        return root.defaultLauncherLayout;
    }

    function _sanitizeLauncherStyle(value) {
        return value === "kde" ? "kde" : "center";
    }

    function _sanitizeRecentApps(rawList) {
        if (!Array.isArray(rawList))
            return [];
        const limit = Math.max(1, Number(root.recentAppsMaxItems) || 10);
        const seen = ({});
        const out = [];
        for (let i = 0; i < rawList.length && out.length < limit; i++) {
            const norm = root.normalizeDesktopId(rawList[i]);
            if (norm.length === 0)
                continue;
            const key = root._stripDesktopExt(norm);
            if (seen[key])
                continue;
            seen[key] = true;
            out.push(norm);
        }
        return out;
    }

    function _sanitizeHiddenApps(rawList) {
        if (!Array.isArray(rawList))
            return [];
        const seen = ({});
        const out = [];
        for (let i = 0; i < rawList.length; i++) {
            const norm = root.normalizeDesktopId(rawList[i]);
            if (norm.length === 0)
                continue;
            const key = root._stripDesktopExt(norm);
            if (seen[key])
                continue;
            seen[key] = true;
            out.push(norm);
        }
        return out;
    }

    function _sanitizeRecentEmojis(rawList) {
        if (!Array.isArray(rawList))
            return [];
        const limit = Math.max(1, Number(root.emojiRecentMaxItems) || 18);
        const seen = ({});
        const out = [];
        for (let i = 0; i < rawList.length && out.length < limit; i++) {
            const val = String(rawList[i] || "").trim();
            if (val.length === 0 || val.length > 32 || seen[val])
                continue;
            seen[val] = true;
            out.push(val);
        }
        return out;
    }

    function normalizeWallpaperDirectory(rawPath) {
        let val = String(rawPath || "").trim();
        if (val.length === 0)
            return "";
        const lines = val.split(/\r?\n/);
        val = "";
        for (let i = 0; i < lines.length; i++) {
            const candidate = root._cleanSingleWallpaperEntry(lines[i]);
            if (candidate.length > 0) {
                val = candidate;
                break;
            }
        }
        return val;
    }

    function _cleanSingleWallpaperEntry(rawEntry) {
        let val = String(rawEntry || "").trim();
        if (val.length === 0)
            return "";
        if (val.startsWith("file://")) {
            val = val.slice(7);
            try {
                val = decodeURIComponent(val);
            } catch (err) {
                // Mantener ruta cruda si la codificación URI está incompleta
            }
            val = val.trim();
        }
        if (val.length === 0 || val.length > 512)
            return "";
        // Descartar rutas de archivo multimedia (ej. arrastrar varios archivos desde Dolphin)
        if (/\.(mp4|webm|mkv|jpg|jpeg|png|webp)$/i.test(val))
            return "";
        if (val.length > 1 && val.endsWith("/"))
            val = val.replace(/\/+$/, "");
        return val;
    }

    function _inferWallpaperVideoDir(dirs) {
        const list = Array.isArray(dirs) ? dirs : [];
        for (let i = 0; i < list.length; i++) {
            if (/(vid(eo|eos|éo|éos)|animad|live|loop)/i.test(list[i]))
                return list[i];
        }
        return "";
    }

    function _inferWallpaperImageDir(dirs, videoDir) {
        const list = Array.isArray(dirs) ? dirs : [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] === videoDir)
                continue;
            if (/(im(a|á)g|pict|foto|photo|fondo|wall)/i.test(list[i]))
                return list[i];
        }
        for (let j = 0; j < list.length; j++) {
            if (list[j] !== videoDir)
                return list[j];
        }
        return "";
    }

    function _sanitizeWallpaperDirectories(rawList) {
        if (!Array.isArray(rawList))
            return root.defaultWallpaperDirectories.slice();
        const seen = ({});
        const out = [];
        for (let i = 0; i < rawList.length; i++) {
            const parts = String(rawList[i] || "").split(/\r?\n/);
            for (let j = 0; j < parts.length; j++) {
                const val = root._cleanSingleWallpaperEntry(parts[j]);
                if (val.length === 0 || seen[val])
                    continue;
                seen[val] = true;
                out.push(val);
            }
        }
        return out;
    }

    function _sanitizeDockBottomOffset(value) {
        const n = Number(value);
        if (!isFinite(n))
            return root.defaultDockBottomOffset;
        return Math.round(Math.max(0, Math.min(200, n)));
    }

    function normalizeDesktopId(desktopId) {
        const raw = String(desktopId || "").trim();
        if (raw.length === 0)
            return "";
        return raw.endsWith(".desktop") ? raw : (raw + ".desktop");
    }

    function _stripDesktopExt(desktopId) {
        const raw = String(desktopId || "").trim().toLowerCase();
        return raw.endsWith(".desktop") ? raw.slice(0, -8) : raw;
    }

    function _sanitizePinnedApps(rawList) {
        if (!Array.isArray(rawList))
            return [];
        const seen = ({});
        const out = [];
        for (let i = 0; i < rawList.length; i++) {
            const norm = root.normalizeDesktopId(rawList[i]);
            if (norm.length === 0)
                continue;
            const key = root._stripDesktopExt(norm);
            if (seen[key])
                continue;
            seen[key] = true;
            out.push(norm);
        }
        return out;
    }

    function isPinned(desktopId) {
        return root.pinnedIndex(desktopId) >= 0;
    }

    function pinnedIndex(desktopId) {
        const key = root._stripDesktopExt(desktopId);
        if (key.length === 0)
            return -1;
        const list = root.pinnedApps || [];
        for (let i = 0; i < list.length; i++) {
            if (root._stripDesktopExt(list[i]) === key)
                return i;
        }
        return -1;
    }

    function movePinnedApp(fromIndex, toIndex) {
        const list = root.pinnedApps || [];
        const from = Number(fromIndex);
        const to = Number(toIndex);
        if (!isFinite(from) || !isFinite(to))
            return false;
        const fi = Math.trunc(from);
        const ti = Math.trunc(to);
        if (fi < 0 || fi >= list.length || ti < 0 || ti >= list.length || fi === ti)
            return false;
        const next = list.slice();
        const moved = next.splice(fi, 1)[0];
        next.splice(ti, 0, moved);
        root.pinnedApps = root._sanitizePinnedApps(next);
        root.saveUserConfig();
        return true;
    }

    function setPinnedApps(list) {
        root.pinnedApps = root._sanitizePinnedApps(list);
        root.saveUserConfig();
    }

    function pinApp(desktopId) {
        const norm = root.normalizeDesktopId(desktopId);
        if (norm.length === 0 || root.isPinned(norm))
            return;
        const next = (root.pinnedApps || []).slice();
        next.push(norm);
        root.setPinnedApps(next);
    }

    function unpinApp(desktopId) {
        const key = root._stripDesktopExt(desktopId);
        if (key.length === 0)
            return;
        const list = root.pinnedApps || [];
        const next = [];
        let changed = false;
        for (let i = 0; i < list.length; i++) {
            if (root._stripDesktopExt(list[i]) === key)
                changed = true;
            else
                next.push(list[i]);
        }
        if (changed)
            root.setPinnedApps(next);
    }

    function togglePinApp(desktopId) {
        if (root.isPinned(desktopId)) {
            root.unpinApp(desktopId);
            return false;
        }
        root.pinApp(desktopId);
        return true;
    }

    function setBarPosition(position) {
        root.barPosition = root._sanitizeBarPosition(position);
        root.saveUserConfig();
    }

    function setBarStyle(style) {
        root.barStyle = root._sanitizeBarStyle(style);
        root.saveUserConfig();
    }

    function setBarFloatingMargin(margin) {
        root.barFloatingMargin = root._sanitizeBarFloatingMargin(margin);
        root.saveUserConfigDebounced();
    }

    function setColorPreset(preset) {
        root.colorPreset = root._sanitizeColorPreset(preset);
        root.saveUserConfig();
    }

    function setAnimationPreset(preset) {
        root.animationPreset = root._sanitizeAnimationPreset(preset);
        root.saveUserConfig();
    }

    function setEnableMusicVisualizer(enabled) {
        root.enableMusicVisualizer = Boolean(enabled);
        root.saveUserConfig();
    }

    function setUiScale(scale) {
        root.uiScale = root._sanitizeUiScale(scale);
        root.saveUserConfig();
    }

    function setBarOpacity(opacity) {
        root.barOpacity = root._sanitizeBarOpacity(opacity);
        root.saveUserConfigDebounced();
    }

    function setPanelOpacity(opacity) {
        root.panelOpacity = root._sanitizePanelOpacity(opacity);
        root.saveUserConfigDebounced();
    }

    function setEnableWeather(enabled) {
        root.enableWeather = Boolean(enabled);
        root.saveUserConfig();
    }

    function setWeatherLocation(city, lat, lon) {
        root.weatherCity = root._sanitizeWeatherCity(city);
        root.weatherLat = root._sanitizeWeatherLat(lat);
        root.weatherLon = root._sanitizeWeatherLon(lon);
        root.saveUserConfig();
    }

    function setEnableCalendarEvents(enabled) {
        root.enableCalendarEvents = Boolean(enabled);
        root.saveUserConfig();
    }

    function setIcalUrl(url) {
        root.icalUrl = root._sanitizeIcalUrl(url);
        root.saveUserConfig();
    }

    function setShowHubProfile(enabled) {
        root.showHubProfile = Boolean(enabled);
        root.saveUserConfig();
    }

    function setProfileName(name) {
        root.profileName = root._sanitizeProfileName(name);
        root.saveUserConfig();
    }

    function setProfileAvatarPath(path) {
        root.profileAvatarPath = root._sanitizeProfileAvatarPath(path);
        root.saveUserConfig();
    }

    function setEnableObsControl(enabled) {
        root.enableObsControl = Boolean(enabled);
        root.saveUserConfig();
    }

    function setObsHost(host) {
        root.obsHost = root._sanitizeObsHost(host);
        root.saveUserConfig();
    }

    function setObsPort(port) {
        root.obsPort = root._sanitizeObsPort(port);
        root.saveUserConfig();
    }

    function setObsPassword(password) {
        root.obsPassword = root._sanitizeObsPassword(password);
        root.saveUserConfig();
    }

    function setMusicPopupMode(mode) {
        root.musicPopupMode = root._sanitizeMusicPopupMode(mode);
        root.saveUserConfig();
    }

    function toggleMusicPopupMode() {
        root.setMusicPopupMode(root.musicPopupMode === "waves" ? "classic" : "waves");
    }

    function setSessionMenuStyle(style) {
        root.sessionMenuStyle = root._sanitizeSessionMenuStyle(style);
        root.saveUserConfig();
    }

    function setLauncherLayout(layout) {
        root.launcherLayout = root._sanitizeLauncherLayout(layout);
        root.saveUserConfig();
    }

    function toggleLauncherLayout() {
        root.setLauncherLayout(root.launcherLayout === "grid" ? "list" : "grid");
    }

    function setLauncherStyle(style) {
        root.launcherStyle = root._sanitizeLauncherStyle(style);
        root.saveUserConfig();
    }

    function addRecentApp(desktopId) {
        const norm = root.normalizeDesktopId(desktopId);
        if (norm.length === 0)
            return;
        const key = root._stripDesktopExt(norm);
        const next = [norm];
        const cur = root.recentApps || [];
        for (let i = 0; i < cur.length; i++) {
            if (root._stripDesktopExt(cur[i]) !== key)
                next.push(cur[i]);
        }
        root.recentApps = root._sanitizeRecentApps(next);
        root.saveUserConfigDebounced();
    }

    function isHiddenApp(desktopId) {
        const key = root._stripDesktopExt(desktopId);
        if (key.length === 0)
            return false;
        const list = root.hiddenApps || [];
        for (let i = 0; i < list.length; i++) {
            if (root._stripDesktopExt(list[i]) === key)
                return true;
        }
        return false;
    }

    function toggleHiddenApp(desktopId) {
        const norm = root.normalizeDesktopId(desktopId);
        if (norm.length === 0)
            return false;
        const key = root._stripDesktopExt(norm);
        const list = root.hiddenApps || [];
        const next = [];
        let removed = false;
        for (let i = 0; i < list.length; i++) {
            if (root._stripDesktopExt(list[i]) === key)
                removed = true;
            else
                next.push(list[i]);
        }
        if (!removed)
            next.push(norm);
        root.hiddenApps = root._sanitizeHiddenApps(next);
        root.saveUserConfig();
        return !removed;
    }

    function addRecentEmoji(emoji) {
        const val = String(emoji || "").trim();
        if (val.length === 0 || val.length > 32)
            return;
        const next = [val];
        const cur = root.recentEmojis || [];
        for (let i = 0; i < cur.length; i++) {
            if (cur[i] !== val)
                next.push(cur[i]);
        }
        root.recentEmojis = root._sanitizeRecentEmojis(next);
        root.saveUserConfigDebounced();
    }

    function setEnableWallpaperPicker(enabled) {
        root.enableWallpaperPicker = Boolean(enabled);
        root.saveUserConfig();
    }

    function _replaceWallpaperSlot(oldDir, newDir, otherDir) {
        const current = root._sanitizeWallpaperDirectories(root.wallpaperDirectories);
        const next = [];
        let replaced = false;
        for (let i = 0; i < current.length; i++) {
            const entry = current[i];
            if (oldDir.length > 0 && entry === oldDir && oldDir !== otherDir) {
                if (!replaced && newDir.length > 0) {
                    next.push(newDir);
                    replaced = true;
                }
                continue;
            }
            next.push(entry);
        }
        if (newDir.length > 0 && !replaced && next.indexOf(newDir) === -1)
            next.push(newDir);
        root.wallpaperDirectories = root._sanitizeWallpaperDirectories(next);
    }

    function setWallpaperImageDir(dirPath) {
        const raw = String(dirPath || "").trim();
        const clean = raw.length === 0 ? "" : root.normalizeWallpaperDirectory(raw);
        if (raw.length > 0 && clean.length === 0)
            return false;
        const oldDir = root.wallpaperImageDir;
        root.wallpaperImageDir = clean;
        root._replaceWallpaperSlot(oldDir, clean, root.wallpaperVideoDir);
        root.saveUserConfig();
        return true;
    }

    function setWallpaperVideoDir(dirPath) {
        const raw = String(dirPath || "").trim();
        const clean = raw.length === 0 ? "" : root.normalizeWallpaperDirectory(raw);
        if (raw.length > 0 && clean.length === 0)
            return false;
        const oldDir = root.wallpaperVideoDir;
        root.wallpaperVideoDir = clean;
        root._replaceWallpaperSlot(oldDir, clean, root.wallpaperImageDir);
        root.saveUserConfig();
        return true;
    }

    function setWallpaperDirectories(dirs) {
        const sanitized = root._sanitizeWallpaperDirectories(dirs);
        root.wallpaperDirectories = sanitized;
        if (root.wallpaperVideoDir.length > 0 && sanitized.indexOf(root.wallpaperVideoDir) === -1)
            root.wallpaperVideoDir = "";
        if (root.wallpaperImageDir.length > 0 && sanitized.indexOf(root.wallpaperImageDir) === -1)
            root.wallpaperImageDir = "";
        root.saveUserConfig();
    }

    function setBarShowPinnedApps(enabled) {
        root.barShowPinnedApps = Boolean(enabled);
        root.saveUserConfig();
    }

    function setTaskbarMiddleClickAction(action) {
        root.taskbarMiddleClickAction = root._sanitizeTaskbarMiddleClickAction(action);
        root.saveUserConfig();
    }

    function setBarShowMedia(enabled) {
        root.barShowMedia = Boolean(enabled);
        root.saveUserConfig();
    }

    function setBarShowTray(enabled) {
        root.barShowTray = Boolean(enabled);
        root.saveUserConfig();
    }

    function setEnableDock(enabled) {
        root.enableDock = Boolean(enabled);
        root.saveUserConfig();
    }

    function setDockAutoHide(enabled) {
        root.dockAutoHide = Boolean(enabled);
        root.saveUserConfig();
    }

    function setDockBottomOffset(offset) {
        root.dockBottomOffset = root._sanitizeDockBottomOffset(offset);
        root.saveUserConfigDebounced();
    }

    function setSyncKdeAccent(enabled) {
        root.syncKdeAccent = Boolean(enabled);
        root.saveUserConfig();
    }

    function setEnableOsd(enabled) {
        root.enableOsd = Boolean(enabled);
        root.saveUserConfig();
    }

    function setEnableNotifications(enabled) {
        root.enableNotifications = Boolean(enabled);
        root.saveUserConfig();
    }

    function setDoNotDisturb(enabled) {
        root.doNotDisturb = Boolean(enabled);
        root.saveUserConfig();
    }

    function toggleDoNotDisturb() {
        root.setDoNotDisturb(!root.doNotDisturb);
    }

    function setEnableDynamicIsland(enabled) {
        root.enableDynamicIsland = Boolean(enabled);
        root.saveUserConfig();
    }

    function resetToDefaults() {
        root.barPosition = root.defaultBarPosition;
        root.barStyle = root.defaultBarStyle;
        root.barFloatingMargin = root.defaultBarFloatingMargin;
        root.uiScale = root.defaultUiScale;
        root.barOpacity = root.defaultBarOpacity;
        root.panelOpacity = root.defaultPanelOpacity;
        root.colorPreset = root.defaultColorPreset;
        root.animationPreset = root.defaultAnimationPreset;
        root.barShowPinnedApps = root.defaultBarShowPinnedApps;
        root.taskbarMiddleClickAction = root.defaultTaskbarMiddleClickAction;
        root.barShowMedia = root.defaultBarShowMedia;
        root.barShowTray = root.defaultBarShowTray;
        root.enableMusicVisualizer = root.defaultEnableMusicVisualizer;
        root.enableDock = root.defaultEnableDock;
        root.dockAutoHide = root.defaultDockAutoHide;
        root.dockBottomOffset = root.defaultDockBottomOffset;
        root.syncKdeAccent = root.defaultSyncKdeAccent;
        root.enableOsd = root.defaultEnableOsd;
        root.enableNotifications = root.defaultEnableNotifications;
        root.doNotDisturb = root.defaultDoNotDisturb;
        root.enableDynamicIsland = root.defaultEnableDynamicIsland;
        root.enableWeather = root.defaultEnableWeather;
        root.weatherCity = root.defaultWeatherCity;
        root.weatherLat = root.defaultWeatherLat;
        root.weatherLon = root.defaultWeatherLon;
        root.enableCalendarEvents = root.defaultEnableCalendarEvents;
        root.icalUrl = root.defaultIcalUrl;
        root.showHubProfile = root.defaultShowHubProfile;
        root.profileName = root.defaultProfileName;
        root.profileAvatarPath = root.defaultProfileAvatarPath;
        root.enableObsControl = root.defaultEnableObsControl;
        root.obsHost = root.defaultObsHost;
        root.obsPort = root.defaultObsPort;
        root.obsPassword = root.defaultObsPassword;
        root.musicPopupMode = root.defaultMusicPopupMode;
        root.sessionMenuStyle = root.defaultSessionMenuStyle;
        root.launcherLayout = root.defaultLauncherLayout;
        root.launcherStyle = root.defaultLauncherStyle;
        root.recentApps = root.defaultRecentApps.slice();
        root.hiddenApps = root.defaultHiddenApps.slice();
        root.recentEmojis = root.defaultRecentEmojis.slice();
        root.enableWallpaperPicker = root.defaultEnableWallpaperPicker;
        root.wallpaperVideoDir = root.defaultWallpaperVideoDir;
        root.wallpaperImageDir = root.defaultWallpaperImageDir;
        root.wallpaperDirectories = root.defaultWallpaperDirectories.slice();
        root.pinnedApps = root.defaultPinnedApps.slice();
        root.saveUserConfig();
    }

    function buildUserConfigPayload() {
        return {
            version: 12,
            barPosition: root._sanitizeBarPosition(root.barPosition),
            barStyle: root._sanitizeBarStyle(root.barStyle),
            barFloatingMargin: root._sanitizeBarFloatingMargin(root.barFloatingMargin),
            uiScale: root._sanitizeUiScale(root.uiScale),
            barOpacity: root._sanitizeBarOpacity(root.barOpacity),
            panelOpacity: root._sanitizePanelOpacity(root.panelOpacity),
            colorPreset: root._sanitizeColorPreset(root.colorPreset),
            animationPreset: root._sanitizeAnimationPreset(root.animationPreset),
            barShowPinnedApps: Boolean(root.barShowPinnedApps),
            taskbarMiddleClickAction: root._sanitizeTaskbarMiddleClickAction(root.taskbarMiddleClickAction),
            barShowMedia: Boolean(root.barShowMedia),
            barShowTray: Boolean(root.barShowTray),
            enableMusicVisualizer: Boolean(root.enableMusicVisualizer),
            enableDock: Boolean(root.enableDock),
            dockAutoHide: Boolean(root.dockAutoHide),
            dockBottomOffset: root._sanitizeDockBottomOffset(root.dockBottomOffset),
            syncKdeAccent: Boolean(root.syncKdeAccent),
            enableOsd: Boolean(root.enableOsd),
            enableNotifications: Boolean(root.enableNotifications),
            doNotDisturb: Boolean(root.doNotDisturb),
            enableDynamicIsland: Boolean(root.enableDynamicIsland),
            enableWeather: Boolean(root.enableWeather),
            weatherCity: root._sanitizeWeatherCity(root.weatherCity),
            weatherLat: root._sanitizeWeatherLat(root.weatherLat),
            weatherLon: root._sanitizeWeatherLon(root.weatherLon),
            enableCalendarEvents: Boolean(root.enableCalendarEvents),
            icalUrl: root._sanitizeIcalUrl(root.icalUrl),
            showHubProfile: Boolean(root.showHubProfile),
            profileName: root._sanitizeProfileName(root.profileName),
            profileAvatarPath: root._sanitizeProfileAvatarPath(root.profileAvatarPath),
            enableObsControl: Boolean(root.enableObsControl),
            obsHost: root._sanitizeObsHost(root.obsHost),
            obsPort: root._sanitizeObsPort(root.obsPort),
            obsPassword: root._sanitizeObsPassword(root.obsPassword),
            musicPopupMode: root._sanitizeMusicPopupMode(root.musicPopupMode),
            sessionMenuStyle: root._sanitizeSessionMenuStyle(root.sessionMenuStyle),
            launcherLayout: root._sanitizeLauncherLayout(root.launcherLayout),
            launcherStyle: root._sanitizeLauncherStyle(root.launcherStyle),
            recentApps: root._sanitizeRecentApps(root.recentApps),
            hiddenApps: root._sanitizeHiddenApps(root.hiddenApps),
            recentEmojis: root._sanitizeRecentEmojis(root.recentEmojis),
            enableWallpaperPicker: Boolean(root.enableWallpaperPicker),
            wallpaperVideoDir: root._cleanSingleWallpaperEntry(root.wallpaperVideoDir),
            wallpaperImageDir: root._cleanSingleWallpaperEntry(root.wallpaperImageDir),
            wallpaperDirectories: root._sanitizeWallpaperDirectories(root.wallpaperDirectories),
            pinnedApps: root._sanitizePinnedApps(root.pinnedApps)
        };
    }

    function _applyUserConfigJson(rawText) {
        if (!rawText || rawText.trim().length === 0)
            return;
        try {
            const parsed = JSON.parse(rawText);
            if (!parsed || typeof parsed !== "object")
                return;
            if (typeof parsed.barPosition === "string")
                root.barPosition = root._sanitizeBarPosition(parsed.barPosition);
            if (typeof parsed.barStyle === "string")
                root.barStyle = root._sanitizeBarStyle(parsed.barStyle);
            if (typeof parsed.barFloatingMargin === "number")
                root.barFloatingMargin = root._sanitizeBarFloatingMargin(parsed.barFloatingMargin);
            if (typeof parsed.uiScale === "number")
                root.uiScale = root._sanitizeUiScale(parsed.uiScale);
            if (typeof parsed.barOpacity === "number")
                root.barOpacity = root._sanitizeBarOpacity(parsed.barOpacity);
            if (typeof parsed.panelOpacity === "number")
                root.panelOpacity = root._sanitizePanelOpacity(parsed.panelOpacity);
            if (typeof parsed.colorPreset === "string")
                root.colorPreset = root._sanitizeColorPreset(parsed.colorPreset);
            if (typeof parsed.animationPreset === "string")
                root.animationPreset = root._sanitizeAnimationPreset(parsed.animationPreset);
            if (typeof parsed.barShowPinnedApps === "boolean")
                root.barShowPinnedApps = parsed.barShowPinnedApps;
            if (typeof parsed.taskbarMiddleClickAction === "string")
                root.taskbarMiddleClickAction = root._sanitizeTaskbarMiddleClickAction(parsed.taskbarMiddleClickAction);
            if (typeof parsed.barShowMedia === "boolean")
                root.barShowMedia = parsed.barShowMedia;
            if (typeof parsed.barShowTray === "boolean")
                root.barShowTray = parsed.barShowTray;
            if (typeof parsed.enableMusicVisualizer === "boolean")
                root.enableMusicVisualizer = parsed.enableMusicVisualizer;
            if (typeof parsed.enableDock === "boolean")
                root.enableDock = parsed.enableDock;
            if (typeof parsed.dockAutoHide === "boolean")
                root.dockAutoHide = parsed.dockAutoHide;
            if (typeof parsed.dockBottomOffset === "number")
                root.dockBottomOffset = root._sanitizeDockBottomOffset(parsed.dockBottomOffset);
            if (typeof parsed.syncKdeAccent === "boolean")
                root.syncKdeAccent = parsed.syncKdeAccent;
            if (typeof parsed.enableOsd === "boolean")
                root.enableOsd = parsed.enableOsd;
            if (typeof parsed.enableNotifications === "boolean")
                root.enableNotifications = parsed.enableNotifications;
            if (typeof parsed.doNotDisturb === "boolean")
                root.doNotDisturb = parsed.doNotDisturb;
            if (typeof parsed.enableDynamicIsland === "boolean")
                root.enableDynamicIsland = parsed.enableDynamicIsland;
            if (typeof parsed.enableWeather === "boolean")
                root.enableWeather = parsed.enableWeather;
            if (typeof parsed.weatherCity === "string")
                root.weatherCity = root._sanitizeWeatherCity(parsed.weatherCity);
            if (typeof parsed.weatherLat === "number")
                root.weatherLat = root._sanitizeWeatherLat(parsed.weatherLat);
            if (typeof parsed.weatherLon === "number")
                root.weatherLon = root._sanitizeWeatherLon(parsed.weatherLon);
            if (typeof parsed.enableCalendarEvents === "boolean")
                root.enableCalendarEvents = parsed.enableCalendarEvents;
            if (typeof parsed.icalUrl === "string")
                root.icalUrl = root._sanitizeIcalUrl(parsed.icalUrl);
            if (typeof parsed.showHubProfile === "boolean")
                root.showHubProfile = parsed.showHubProfile;
            if (typeof parsed.profileName === "string")
                root.profileName = root._sanitizeProfileName(parsed.profileName);
            if (typeof parsed.profileAvatarPath === "string")
                root.profileAvatarPath = root._sanitizeProfileAvatarPath(parsed.profileAvatarPath);
            if (typeof parsed.enableObsControl === "boolean")
                root.enableObsControl = parsed.enableObsControl;
            if (typeof parsed.obsHost === "string")
                root.obsHost = root._sanitizeObsHost(parsed.obsHost);
            if (typeof parsed.obsPort === "number")
                root.obsPort = root._sanitizeObsPort(parsed.obsPort);
            if (typeof parsed.obsPassword === "string")
                root.obsPassword = root._sanitizeObsPassword(parsed.obsPassword);
            if (typeof parsed.musicPopupMode === "string")
                root.musicPopupMode = root._sanitizeMusicPopupMode(parsed.musicPopupMode);
            if (typeof parsed.sessionMenuStyle === "string")
                root.sessionMenuStyle = root._sanitizeSessionMenuStyle(parsed.sessionMenuStyle);
            if (typeof parsed.launcherLayout === "string")
                root.launcherLayout = root._sanitizeLauncherLayout(parsed.launcherLayout);
            if (typeof parsed.launcherStyle === "string")
                root.launcherStyle = root._sanitizeLauncherStyle(parsed.launcherStyle);
            if (Array.isArray(parsed.recentApps))
                root.recentApps = root._sanitizeRecentApps(parsed.recentApps);
            if (Array.isArray(parsed.hiddenApps))
                root.hiddenApps = root._sanitizeHiddenApps(parsed.hiddenApps);
            if (Array.isArray(parsed.recentEmojis))
                root.recentEmojis = root._sanitizeRecentEmojis(parsed.recentEmojis);
            if (typeof parsed.enableWallpaperPicker === "boolean")
                root.enableWallpaperPicker = parsed.enableWallpaperPicker;
            const hasWallDirs = Array.isArray(parsed.wallpaperDirectories);
            if (hasWallDirs)
                root.wallpaperDirectories = root._sanitizeWallpaperDirectories(parsed.wallpaperDirectories);
            if (typeof parsed.wallpaperVideoDir === "string") {
                const rawVid = parsed.wallpaperVideoDir.trim();
                root.wallpaperVideoDir = rawVid.length === 0 ? "" : root.normalizeWallpaperDirectory(rawVid);
            } else if (hasWallDirs) {
                root.wallpaperVideoDir = root._inferWallpaperVideoDir(root.wallpaperDirectories);
            }
            if (typeof parsed.wallpaperImageDir === "string") {
                const rawImg = parsed.wallpaperImageDir.trim();
                root.wallpaperImageDir = rawImg.length === 0 ? "" : root.normalizeWallpaperDirectory(rawImg);
            } else if (hasWallDirs) {
                root.wallpaperImageDir = root._inferWallpaperImageDir(root.wallpaperDirectories, root.wallpaperVideoDir);
            }
            if (Array.isArray(parsed.pinnedApps))
                root.pinnedApps = root._sanitizePinnedApps(parsed.pinnedApps);
        } catch (err) {
            // Si el JSON está dañado, conservar valores por defecto sin bloquear el inicio
        }
    }

    function saveUserConfigDebounced() {
        saveDebounceTimer.restart();
    }

    function loadUserConfig() {
        if (!loadConfigProcess.running)
            loadConfigProcess.running = true;
    }

    function saveUserConfig() {
        saveDebounceTimer.stop();
        if ((!root.userConfigLoaded && loadConfigProcess.running) || saveConfigProcess.running) {
            root._pendingSave = true;
            return;
        }
        const jsonText = JSON.stringify(root.buildUserConfigPayload(), null, 2) + "\n";
        saveConfigProcess.command = [
            "python3", "-c",
            "import os, sys, tempfile; " +
            "p = sys.argv[1]; data = sys.argv[2]; " +
            "d = os.path.dirname(p); os.makedirs(d, exist_ok=True); " +
            "fd, tmp = tempfile.mkstemp(prefix='.user-config-', dir=d); " +
            "os.write(fd, data.encode('utf-8')); os.close(fd); os.replace(tmp, p)",
            root.userConfigPath,
            jsonText
        ];
        saveConfigProcess.running = true;
    }

    function _normalizeLocalPath(rawPath) {
        let p = String(rawPath || "").trim();
        if (p.startsWith("file://")) {
            try {
                p = decodeURIComponent(p.slice(7));
            } catch (err) {
                p = p.slice(7);
            }
        }
        return p;
    }

    function _isValidConfigObject(obj) {
        if (!obj || typeof obj !== "object" || Array.isArray(obj))
            return false;
        const knownKeys = Object.keys(root.buildUserConfigPayload());
        const inputKeys = Object.keys(obj);
        for (let i = 0; i < inputKeys.length; i++) {
            if (inputKeys[i] !== "version" && knownKeys.indexOf(inputKeys[i]) !== -1)
                return true;
        }
        return false;
    }

    function _processImportedConfigJson(rawText) {
        if (!rawText || rawText.trim().length === 0) {
            root.configImportFinished(false, "El archivo está vacío o no contiene JSON.");
            return;
        }
        let parsed = null;
        try {
            parsed = JSON.parse(rawText);
        } catch (err) {
            root.configImportFinished(false, "El archivo no es un JSON válido.");
            return;
        }
        if (!root._isValidConfigObject(parsed)) {
            root.configImportFinished(false, "El archivo no corresponde a una configuración válida de mi-shell-KDE.");
            return;
        }
        root._applyUserConfigJson(rawText);
        root.saveUserConfig();
        root.configImportFinished(true, "Configuración importada y guardada.");
    }

    function exportConfigToPath(filePath) {
        const cleanPath = root._normalizeLocalPath(filePath);
        if (cleanPath.length === 0) {
            root.configExportFinished(false, "Ruta de exportación vacía.");
            return false;
        }
        if (exportConfigProcess.running) {
            root.configExportFinished(false, "Ya hay una exportación en curso.");
            return false;
        }
        root._exportTargetPath = cleanPath;
        const jsonText = JSON.stringify(root.buildUserConfigPayload(), null, 2) + "\n";
        exportConfigProcess.command = [
            "python3", "-c",
            "import os, sys, tempfile; " +
            "p = os.path.abspath(os.path.expanduser(sys.argv[1])); data = sys.argv[2]; " +
            "d = os.path.dirname(p) or '.'; os.makedirs(d, exist_ok=True); " +
            "fd, tmp = tempfile.mkstemp(prefix='.mi-shell-export-', dir=d); " +
            "os.write(fd, data.encode('utf-8')); os.close(fd); os.replace(tmp, p)",
            cleanPath,
            jsonText
        ];
        exportConfigProcess.running = true;
        return true;
    }

    function importConfigFromPath(filePath) {
        const cleanPath = root._normalizeLocalPath(filePath);
        if (cleanPath.length === 0) {
            root.configImportFinished(false, "Ruta de importación vacía.");
            return false;
        }
        if (importConfigProcess.running) {
            root.configImportFinished(false, "Ya hay una importación en curso.");
            return false;
        }
        root._importBuffer = "";
        root._importSourcePath = cleanPath;
        importConfigProcess.command = [
            "python3", "-c",
            "import os, sys; " +
            "p = os.path.abspath(os.path.expanduser(sys.argv[1])); " +
            "sys.exit('El archivo seleccionado no existe.') if not os.path.isfile(p) else None; " +
            "sys.stdout.write(open(p, 'r', encoding='utf-8').read())",
            cleanPath
        ];
        importConfigProcess.running = true;
        return true;
    }
}
