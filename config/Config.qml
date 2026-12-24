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

    // Valores por defecto persistentes (usados al iniciar y en resetToDefaults)
    readonly property string defaultBarPosition: "top"
    readonly property string defaultBarStyle: "docked"
    readonly property int defaultBarFloatingMargin: 6
    readonly property real defaultUiScale: 1.0
    readonly property real defaultBarOpacity: 0.92
    readonly property string defaultColorPreset: "monochrome"
    readonly property string defaultAnimationPreset: "smooth"
    readonly property bool defaultBarShowPinnedApps: true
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
    property bool enableDock: root.defaultEnableDock
    property bool enableLauncher: true
    property bool enableControlCenter: true
    property bool enableSettings: true
    property bool enableOsd: root.defaultEnableOsd
    property bool enableNotifications: root.defaultEnableNotifications
    property bool doNotDisturb: root.defaultDoNotDisturb
    property bool enableDynamicIsland: root.defaultEnableDynamicIsland

    // Posición, escala y estilo general
    // Valores soportados para barPosition: "top" | "bottom"
    property string barPosition: root.defaultBarPosition
    // Valores soportados para barStyle: "docked" | "floating"
    property string barStyle: root.defaultBarStyle
    property int barFloatingMargin: root.defaultBarFloatingMargin
    property real uiScale: root.defaultUiScale
    property real barOpacity: root.defaultBarOpacity
    // Valores soportados para colorPreset: "monochrome" | "tokyo-night" | "catppuccin-mocha" | "nord" | "gruvbox-dark"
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

    // Configuración del launcher (Fase 2)
    property int clipboardMaxItems: 50

    // Configuración de OSD, notificaciones e Isla Dinámica (Fase 8)
    property int osdTimeoutMs: 1800
    property int notificationTimeoutMs: 5500
    property int notificationMaxVisible: 4
    property int notificationMaxHistory: 60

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

    Timer {
        id: saveDebounceTimer
        interval: 180
        repeat: false
        onTriggered: root.saveUserConfig()
    }

    function _sanitizeBarPosition(value) {
        return value === "bottom" ? "bottom" : "top";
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
        const allowed = ["monochrome", "tokyo-night", "catppuccin-mocha", "nord", "gruvbox-dark"];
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
        const key = root._stripDesktopExt(desktopId);
        if (key.length === 0)
            return false;
        const list = root.pinnedApps || [];
        for (let i = 0; i < list.length; i++) {
            if (root._stripDesktopExt(list[i]) === key)
                return true;
        }
        return false;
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

    function setBarShowPinnedApps(enabled) {
        root.barShowPinnedApps = Boolean(enabled);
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
        root.colorPreset = root.defaultColorPreset;
        root.animationPreset = root.defaultAnimationPreset;
        root.barShowPinnedApps = root.defaultBarShowPinnedApps;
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
        root.pinnedApps = root.defaultPinnedApps.slice();
        root.saveUserConfig();
    }

    function buildUserConfigPayload() {
        return {
            version: 4,
            barPosition: root._sanitizeBarPosition(root.barPosition),
            barStyle: root._sanitizeBarStyle(root.barStyle),
            barFloatingMargin: root._sanitizeBarFloatingMargin(root.barFloatingMargin),
            uiScale: root._sanitizeUiScale(root.uiScale),
            barOpacity: root._sanitizeBarOpacity(root.barOpacity),
            colorPreset: root._sanitizeColorPreset(root.colorPreset),
            animationPreset: root._sanitizeAnimationPreset(root.animationPreset),
            barShowPinnedApps: Boolean(root.barShowPinnedApps),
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
            if (typeof parsed.colorPreset === "string")
                root.colorPreset = root._sanitizeColorPreset(parsed.colorPreset);
            if (typeof parsed.animationPreset === "string")
                root.animationPreset = root._sanitizeAnimationPreset(parsed.animationPreset);
            if (typeof parsed.barShowPinnedApps === "boolean")
                root.barShowPinnedApps = parsed.barShowPinnedApps;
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
}
