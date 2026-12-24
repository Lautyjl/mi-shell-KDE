pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    // Lista procesada de aplicaciones reales (.desktop de sistema, usuario y Flatpak)
    property var apps: []
    readonly property int count: apps.length

    Component.onCompleted: root.rebuild()

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            root.rebuild();
        }
    }

    function _normalize(str) {
        if (!str)
            return "";
        return String(str)
            .toLowerCase()
            .normalize("NFD")
            .replace(/[\u0300-\u036f]/g, "")
            .trim();
    }

    function _isFlatpakEntry(entry) {
        const execStr = String(entry.execString || "").toLowerCase();
        if (execStr.indexOf("flatpak ") !== -1 || execStr.indexOf("/flatpak") !== -1)
            return true;
        const cmd = entry.command || [];
        if (cmd.length > 0) {
            const first = String(cmd[0] || "").toLowerCase();
            if (first === "flatpak" || first.endsWith("/flatpak"))
                return true;
        }
        return false;
    }

    function _resolveIcon(iconName) {
        if (!iconName)
            return "";
        const raw = String(iconName).trim();
        if (raw.length === 0)
            return "";
        if (raw.startsWith("file://"))
            return raw;
        if (raw.startsWith("/"))
            return "file://" + raw;
        const resolved = Quickshell.iconPath(raw, true);
        return resolved ? String(resolved) : "";
    }

    function rebuild() {
        const values = DesktopEntries.applications.values || [];
        const seenIds = ({});
        const list = [];

        for (let i = 0; i < values.length; i++) {
            const entry = values[i];
            if (!entry || entry.noDisplay)
                continue;

            const name = String(entry.name || "").trim();
            if (name.length === 0)
                continue;

            const id = String(entry.id || name);
            if (seenIds[id])
                continue;
            seenIds[id] = true;

            const genericName = String(entry.genericName || "").trim();
            const comment = String(entry.comment || "").trim();
            const keywordsArr = entry.keywords || [];
            const categoriesArr = entry.categories || [];
            const subtitle = comment.length > 0 ? comment : genericName;

            const searchBlob = root._normalize(
                genericName + " " +
                comment + " " +
                id + " " +
                keywordsArr.join(" ") + " " +
                categoriesArr.join(" ")
            );

            list.push({
                entry: entry,
                id: id,
                name: name,
                nameNorm: root._normalize(name),
                subtitle: subtitle,
                iconSource: root._resolveIcon(entry.icon),
                initial: name.charAt(0).toUpperCase(),
                isFlatpak: root._isFlatpakEntry(entry),
                searchBlob: searchBlob
            });
        }

        list.sort(function(a, b) {
            return a.name.localeCompare(b.name, "es", { sensitivity: "base" });
        });

        root.apps = list;
    }

    function _fuzzyScore(query, target) {
        if (!query || !target)
            return 0;
        let qi = 0;
        let firstHit = -1;
        let lastHit = -1;
        for (let ti = 0; ti < target.length && qi < query.length; ti++) {
            if (target.charCodeAt(ti) === query.charCodeAt(qi)) {
                if (firstHit === -1)
                    firstHit = ti;
                lastHit = ti;
                qi++;
            }
        }
        if (qi !== query.length)
            return 0;
        const span = lastHit - firstHit + 1;
        return Math.max(20, 120 - (span - query.length) * 4 - firstHit * 2);
    }

    function search(query) {
        const q = root._normalize(query);
        if (q.length === 0)
            return root.apps;

        const results = [];
        for (let i = 0; i < root.apps.length; i++) {
            const app = root.apps[i];
            const n = app.nameNorm;
            let score = 0;

            if (n === q) {
                score = 1000;
            } else if (n.startsWith(q)) {
                score = 820 - Math.min(100, n.length - q.length);
            } else {
                const wordIdx = n.indexOf(" " + q);
                const dashIdx = n.indexOf("-" + q);
                if (wordIdx !== -1 || dashIdx !== -1) {
                    score = 620;
                } else {
                    const subIdx = n.indexOf(q);
                    if (subIdx !== -1) {
                        score = 460 - Math.min(80, subIdx * 2);
                    } else if (app.searchBlob.indexOf(q) !== -1) {
                        score = 260;
                    } else {
                        score = root._fuzzyScore(q, n);
                    }
                }
            }

            if (score > 0)
                results.push({ app: app, score: score });
        }

        results.sort(function(a, b) {
            if (b.score !== a.score)
                return b.score - a.score;
            return a.app.name.localeCompare(b.app.name, "es", { sensitivity: "base" });
        });

        const out = [];
        for (let j = 0; j < results.length; j++)
            out.push(results[j].app);
        return out;
    }

    function findById(desktopId) {
        if (!desktopId)
            return null;
        const raw = String(desktopId).trim();
        if (raw.length === 0)
            return null;
        const withoutExt = raw.endsWith(".desktop") ? raw.slice(0, -8) : raw;
        const withExt = withoutExt + ".desktop";
        const list = root.apps;

        for (let i = 0; i < list.length; i++) {
            const id = list[i].id;
            if (id === raw || id === withoutExt || id === withExt)
                return list[i];
        }

        // Respaldo con DesktopEntries.byId si no está en la lista filtrada
        const entry = DesktopEntries.byId(withoutExt) || DesktopEntries.byId(raw);
        if (!entry)
            return null;
        const name = String(entry.name || "").trim();
        if (name.length === 0)
            return null;
        return {
            entry: entry,
            id: String(entry.id || withoutExt),
            name: name,
            nameNorm: root._normalize(name),
            subtitle: String(entry.comment || entry.genericName || "").trim(),
            iconSource: root._resolveIcon(entry.icon),
            initial: name.charAt(0).toUpperCase(),
            isFlatpak: root._isFlatpakEntry(entry),
            searchBlob: ""
        };
    }

    function launch(app) {
        if (!app || !app.entry)
            return;
        app.entry.execute();
    }
}
