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

    // Interruptores de módulos (solo los activos se cargan desde shell.qml)
    property bool enableBar: true
    property bool enableDock: false
    property bool enableLauncher: true
    property bool enableControlCenter: true
    property bool enableNotifications: false

    // Posición y escala general
    // Valores soportados para barPosition: "top" | "bottom"
    property string barPosition: "top"
    property real uiScale: 1.0

    // Comportamiento de la barra
    property bool barFloating: true
    property bool barReserveSpace: true
    property bool showSeconds: false
    property bool showCpuRam: true
    property bool showVirtualDesktops: true
    property bool showOverviewButton: true
    property bool showActiveWindow: false
    property bool showDate: true
    property bool barShowPinnedApps: true
    property bool barShowMedia: true

    // Intervalos de actualización (en ms)
    property int statsIntervalMs: 2000

    // Paso de volumen con la rueda del ratón (0.05 = 5%)
    property real volumeStep: 0.05
    property real maxVolume: 1.0

    // Texto alternativo si KWin no expone título de ventana por Wayland
    property string fallbackWindowTitle: "Escritorio"

    // Configuración del launcher (Fase 2)
    property int clipboardMaxItems: 50

    // Aplicaciones ancladas compartidas (barra única y dock opcional)
    // IDs .desktop reales instalados en Fedora
    property var pinnedApps: [
        "brave-origin.desktop",          // Navegador (alternativa: "org.mozilla.firefox.desktop")
        "kitty.desktop",                 // Terminal (alternativa: "org.kde.konsole.desktop")
        "org.kde.dolphin.desktop",       // Gestor de archivos
        "dev.zed.Zed.desktop",           // Editor de texto/código (Zed)
        "md.obsidian.Obsidian.desktop",  // Notas (Flatpak)
        "systemsettings.desktop"         // Preferencias del sistema
    ]

    // Alias de compatibilidad para el módulo dock opcional (Fase 3)
    property alias dockPinnedApps: root.pinnedApps

    // Configuración del dock flotante opcional (Fase 3)
    // Valores soportados para dockPosition: "bottom" | "left" | "right"
    property string dockPosition: "bottom"
    property bool dockAutoHide: false
    // Margen inferior en px (bajar a 8 cuando se oculte el panel nativo de KDE para evitar superposición)
    property int dockBottomOffset: 56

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

    function buildUserConfigPayload() {
        // Estructura extensible para guardar preferencias adicionales en Fase 5
        return {
            version: 1,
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
            if (Array.isArray(parsed.pinnedApps))
                root.pinnedApps = root._sanitizePinnedApps(parsed.pinnedApps);
        } catch (err) {
            // Si el JSON está dañado, conservar valores por defecto sin bloquear el inicio
        }
    }

    function loadUserConfig() {
        if (!loadConfigProcess.running)
            loadConfigProcess.running = true;
    }

    function saveUserConfig() {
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
