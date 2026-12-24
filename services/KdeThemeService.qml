pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string kdeGlobalsPath: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        const base = (xdg && xdg.length > 0) ? xdg : (Quickshell.env("HOME") + "/.config");
        return base + "/kdeglobals";
    }

    property bool hasAccent: false
    property color accentColor: "#3daee9"
    property string accentHex: ""
    property string accentSource: ""

    FileView {
        id: kdeGlobalsFile
        path: root.kdeGlobalsPath
        preload: true
        printErrors: false
        watchChanges: true

        onLoaded: root._parseKdeGlobals(kdeGlobalsFile.text())
        onLoadFailed: {
            root.hasAccent = false;
            root.accentHex = "";
            root.accentSource = "";
        }
        onFileChanged: kdeGlobalsFile.reload()
    }

    function refresh() {
        kdeGlobalsFile.reload();
    }

    function _toHexByte(n) {
        const clamped = Math.max(0, Math.min(255, Math.round(n)));
        const h = clamped.toString(16);
        return h.length < 2 ? ("0" + h) : h;
    }

    function _parseColorValue(rawValue) {
        const val = String(rawValue || "").trim();
        if (val.length === 0)
            return null;

        // Formato estándar de KDE: "R,G,B" o "R,G,B,A"
        if (val.indexOf(",") !== -1) {
            const parts = val.split(",");
            if (parts.length < 3)
                return null;
            const r = Number(parts[0].trim());
            const g = Number(parts[1].trim());
            const b = Number(parts[2].trim());
            if (!isFinite(r) || !isFinite(g) || !isFinite(b))
                return null;
            if (r < 0 || r > 255 || g < 0 || g > 255 || b < 0 || b > 255)
                return null;
            const hex = "#" + root._toHexByte(r) + root._toHexByte(g) + root._toHexByte(b);
            return {
                color: Qt.rgba(r / 255.0, g / 255.0, b / 255.0, 1.0),
                hex: hex
            };
        }

        // Respaldo por si el valor viene en hexadecimal "#rrggbb"
        const hexMatch = val.match(/^#([0-9a-fA-F]{6})$/);
        if (hexMatch) {
            const rawHex = hexMatch[1].toLowerCase();
            const r = parseInt(rawHex.slice(0, 2), 16);
            const g = parseInt(rawHex.slice(2, 4), 16);
            const b = parseInt(rawHex.slice(4, 6), 16);
            return {
                color: Qt.rgba(r / 255.0, g / 255.0, b / 255.0, 1.0),
                hex: "#" + rawHex
            };
        }

        return null;
    }

    function _parseKdeGlobals(content) {
        const text = String(content || "");
        if (text.length === 0) {
            root.hasAccent = false;
            root.accentHex = "";
            root.accentSource = "";
            return;
        }

        let section = "";
        let generalAccent = "";
        let selectionBg = "";

        const lines = text.split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line.length === 0 || line.startsWith("#") || line.startsWith(";"))
                continue;

            if (line.startsWith("[") && line.endsWith("]")) {
                section = line.slice(1, -1).trim();
                continue;
            }

            const eqIdx = line.indexOf("=");
            if (eqIdx === -1)
                continue;

            const key = line.slice(0, eqIdx).trim();
            const value = line.slice(eqIdx + 1).trim();

            if (section === "General" && key === "AccentColor")
                generalAccent = value;
            else if (section === "Colors:Selection" && key === "BackgroundNormal")
                selectionBg = value;
        }

        const primary = root._parseColorValue(generalAccent);
        if (primary) {
            root.accentColor = primary.color;
            root.accentHex = primary.hex;
            root.accentSource = "General/AccentColor";
            root.hasAccent = true;
            return;
        }

        const fallback = root._parseColorValue(selectionBg);
        if (fallback) {
            root.accentColor = fallback.color;
            root.accentHex = fallback.hex;
            root.accentSource = "Colors:Selection/BackgroundNormal";
            root.hasAccent = true;
            return;
        }

        root.hasAccent = false;
        root.accentHex = "";
        root.accentSource = "";
    }
}
