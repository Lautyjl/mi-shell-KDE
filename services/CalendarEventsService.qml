pragma Singleton

import QtQuick
import Quickshell
import "../config"
import "icalParser.js" as IcalParser

Singleton {
    id: root

    // Estado del feed de eventos iCal (RFC 5545)
    readonly property bool hasUrl: String(Config.icalUrl || "").trim().length > 0
    property bool loading: false
    property bool error: false
    property string errorMessage: ""
    property string lastUpdatedText: ""
    property int eventCount: 0
    property int revision: 0

    property var _baseEvents: []
    property var _xhr: null

    Component.onCompleted: {
        if (Config.enableCalendarEvents && root.hasUrl)
            root.refresh();
    }

    Connections {
        target: Config
        function onEnableCalendarEventsChanged() {
            if (Config.enableCalendarEvents && root.hasUrl) {
                root.refresh();
            } else {
                root.abortRequest();
                if (!Config.enableCalendarEvents) {
                    root._baseEvents = [];
                    root.eventCount = 0;
                    root.error = false;
                    root.errorMessage = "";
                    root.revision = root.revision + 1;
                }
            }
        }
        function onIcalUrlChanged() {
            root.abortRequest();
            root._baseEvents = [];
            root.eventCount = 0;
            root.error = false;
            root.errorMessage = "";
            root.lastUpdatedText = "";
            root.revision = root.revision + 1;
            if (Config.enableCalendarEvents && root.hasUrl)
                root.refresh();
        }
    }

    // Refresco automático cada 30 minutos solo si está habilitado y hay URL configurada
    Timer {
        interval: Math.max(60000, Config.calendarEventsRefreshIntervalMs)
        running: Config.enableCalendarEvents && root.hasUrl
        repeat: true
        onTriggered: root.refresh()
    }

    function abortRequest() {
        if (root._xhr) {
            try {
                root._xhr.abort();
            } catch (e) {}
            root._xhr = null;
        }
        root.loading = false;
    }

    function _formatClockNow() {
        const d = new Date();
        const hh = String(d.getHours()).padStart(2, "0");
        const mm = String(d.getMinutes()).padStart(2, "0");
        return hh + ":" + mm;
    }

    function refresh() {
        if (!Config.enableCalendarEvents)
            return;
        const url = String(Config.icalUrl || "").trim();
        if (url.length === 0) {
            root.abortRequest();
            root.error = false;
            root.errorMessage = "";
            return;
        }

        // Normalizar webcal:// a https:// para XMLHttpRequest
        const fetchUrl = url.startsWith("webcal://")
            ? ("https://" + url.slice("webcal://".length))
            : url;

        root.abortRequest();

        const xhr = new XMLHttpRequest();
        root._xhr = xhr;
        root.loading = true;
        root.error = false;
        root.errorMessage = "";

        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            if (root._xhr !== xhr)
                return;
            root._xhr = null;
            root.loading = false;

            if (xhr.status < 200 || xhr.status >= 300) {
                root.error = true;
                root.errorMessage = xhr.status > 0
                    ? ("Error HTTP " + xhr.status)
                    : "Sin conexión al feed iCal";
                return;
            }

            try {
                const body = String(xhr.responseText || "");
                if (body.indexOf("BEGIN:VCALENDAR") === -1 && body.indexOf("BEGIN:VEVENT") === -1) {
                    root.error = true;
                    root.errorMessage = "El enlace no devolvió un archivo .ics válido";
                    return;
                }
                const parsed = IcalParser.parseIcal(body);
                root._baseEvents = parsed;
                root.eventCount = parsed.length;
                root.lastUpdatedText = root._formatClockNow();
                root.error = false;
                root.errorMessage = "";
                root.revision = root.revision + 1;
            } catch (err) {
                root.error = true;
                root.errorMessage = "Error al leer el calendario .ics";
            }
        };

        xhr.ontimeout = function() {
            if (root._xhr !== xhr)
                return;
            root._xhr = null;
            root.loading = false;
            root.error = true;
            root.errorMessage = "Tiempo de espera agotado";
        };

        try {
            xhr.open("GET", fetchUrl, true);
            xhr.timeout = 10000;
            xhr.send();
        } catch (err) {
            root._xhr = null;
            root.loading = false;
            root.error = true;
            root.errorMessage = "URL iCal inválida";
        }
    }

    function dateKey(year, month0, day) {
        return IcalParser.dateKeyFromParts(year, month0, day);
    }

    function eventDateKeysForMonth(year, month0) {
        // Incluye un margen de 1 semana antes y después para cubrir celdas vecinas en la grilla 6x7
        const start = new Date(year, month0, -7, 0, 0, 0, 0);
        const end = new Date(year, month0 + 1, 14, 23, 59, 59, 999);
        const occs = IcalParser.expandEvents(root._baseEvents, start, end);
        const map = ({});
        for (let i = 0; i < occs.length; i++) {
            map[occs[i].dateKey] = true;
        }
        return map;
    }

    function eventsForDate(year, month0, day) {
        const start = new Date(year, month0, day, 0, 0, 0, 0);
        const end = new Date(year, month0, day + 1, 0, 0, 0, 0);
        return IcalParser.expandEvents(root._baseEvents, start, end);
    }

    function upcomingEvents(fromYear, fromMonth0, fromDay, limit) {
        const start = new Date(fromYear, fromMonth0, fromDay, 0, 0, 0, 0);
        const end = new Date(fromYear, fromMonth0, fromDay + 60, 23, 59, 59, 999);
        const occs = IcalParser.expandEvents(root._baseEvents, start, end);
        const max = Math.max(1, Number(limit) || 5);
        return occs.slice(0, max);
    }

    function formatShortDate(dateKeyStr) {
        if (!dateKeyStr || dateKeyStr.length < 10)
            return "";
        const months = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"];
        const m = parseInt(dateKeyStr.slice(5, 7), 10) - 1;
        const d = parseInt(dateKeyStr.slice(8, 10), 10);
        if (isNaN(m) || isNaN(d) || m < 0 || m > 11)
            return dateKeyStr;
        return d + " " + months[m];
    }
}
