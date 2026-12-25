pragma Singleton

import QtQuick
import Quickshell
import "../config"

Singleton {
    id: root

    // Datos de clima obtenidos desde Open-Meteo (sin API key ni procesos permanentes)
    property bool hasData: false
    property bool loading: false
    property bool error: false
    property real temperature: 0
    property real apparentTemperature: 0
    property real tempMax: 0
    property real tempMin: 0
    property int weatherCode: -1
    property bool isDay: true
    property string description: ""
    property string iconName: "weather_cloud"
    property string lastUpdatedText: ""

    // Resultados de geocodificación para el buscador de ciudad en Settings
    property var searchResults: []
    property bool searching: false
    property bool searchError: false

    property var _weatherXhr: null
    property var _geoXhr: null
    property int _searchSeq: 0

    Component.onCompleted: {
        if (Config.enableWeather)
            root.refresh();
    }

    Connections {
        target: Config
        function onEnableWeatherChanged() {
            if (Config.enableWeather) {
                root.refresh();
            } else {
                root.abortRequests();
            }
        }
        function onWeatherLatChanged() {
            if (Config.enableWeather)
                locationChangeTimer.restart();
        }
        function onWeatherLonChanged() {
            if (Config.enableWeather)
                locationChangeTimer.restart();
        }
    }

    // Evita disparar dos peticiones HTTP cuando lat y lon cambian juntos
    Timer {
        id: locationChangeTimer
        interval: 80
        repeat: false
        onTriggered: {
            if (Config.enableWeather)
                root.refresh();
        }
    }

    // Actualización periódica liviana cada 30 minutos
    Timer {
        id: refreshTimer
        interval: Math.max(60000, Config.weatherRefreshIntervalMs)
        running: Config.enableWeather
        repeat: true
        onTriggered: root.refresh()
    }

    function abortRequests() {
        if (root._weatherXhr) {
            try {
                root._weatherXhr.abort();
            } catch (e) {}
            root._weatherXhr = null;
        }
        root.loading = false;
    }

    function mapWmoCode(code, isDay) {
        const c = Number(code);
        switch (c) {
        case 0:
            return { desc: "Despejado", icon: isDay ? "weather_sun" : "weather_moon" };
        case 1:
            return { desc: "Mayormente despejado", icon: isDay ? "weather_sun" : "weather_moon" };
        case 2:
            return { desc: "Parcialmente nublado", icon: "weather_partly" };
        case 3:
            return { desc: "Nublado", icon: "weather_cloud" };
        case 45:
        case 48:
            return { desc: "Niebla", icon: "weather_fog" };
        case 51:
        case 53:
        case 55:
            return { desc: "Llovizna", icon: "weather_rain" };
        case 56:
        case 57:
            return { desc: "Llovizna helada", icon: "weather_rain" };
        case 61:
        case 63:
        case 65:
            return { desc: "Lluvia", icon: "weather_rain" };
        case 66:
        case 67:
            return { desc: "Lluvia helada", icon: "weather_rain" };
        case 71:
        case 73:
        case 75:
        case 77:
            return { desc: "Nieve", icon: "weather_snow" };
        case 80:
        case 81:
        case 82:
            return { desc: "Chaparrones", icon: "weather_rain" };
        case 85:
        case 86:
            return { desc: "Chubascos de nieve", icon: "weather_snow" };
        case 95:
        case 96:
        case 99:
            return { desc: "Tormenta", icon: "weather_storm" };
        default:
            return { desc: "Condición variable", icon: "weather_cloud" };
        }
    }

    function _formatClockNow() {
        const d = new Date();
        const hh = String(d.getHours()).padStart(2, "0");
        const mm = String(d.getMinutes()).padStart(2, "0");
        return hh + ":" + mm;
    }

    function refresh() {
        if (!Config.enableWeather)
            return;
        root.abortRequests();

        const lat = Number(Config.weatherLat);
        const lon = Number(Config.weatherLon);
        if (!isFinite(lat) || !isFinite(lon)) {
            root.error = true;
            return;
        }

        const url = "https://api.open-meteo.com/v1/forecast"
            + "?latitude=" + encodeURIComponent(String(lat))
            + "&longitude=" + encodeURIComponent(String(lon))
            + "&current=temperature_2m,apparent_temperature,weather_code,is_day"
            + "&daily=temperature_2m_max,temperature_2m_min"
            + "&timezone=auto&forecast_days=1";

        const xhr = new XMLHttpRequest();
        root._weatherXhr = xhr;
        root.loading = true;
        root.error = false;

        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            if (root._weatherXhr !== xhr)
                return;
            root._weatherXhr = null;
            root.loading = false;

            if (xhr.status < 200 || xhr.status >= 300) {
                root.error = true;
                return;
            }

            try {
                const payload = JSON.parse(xhr.responseText);
                const cur = payload && payload.current ? payload.current : null;
                const daily = payload && payload.daily ? payload.daily : null;
                if (!cur || typeof cur.temperature_2m !== "number") {
                    root.error = true;
                    return;
                }

                const dayFlag = cur.is_day === undefined ? true : Boolean(cur.is_day);
                const code = typeof cur.weather_code === "number" ? Math.round(cur.weather_code) : -1;
                const mapped = root.mapWmoCode(code, dayFlag);

                root.temperature = cur.temperature_2m;
                root.apparentTemperature = typeof cur.apparent_temperature === "number"
                    ? cur.apparent_temperature
                    : cur.temperature_2m;
                root.weatherCode = code;
                root.isDay = dayFlag;
                root.description = mapped.desc;
                root.iconName = mapped.icon;

                if (daily && Array.isArray(daily.temperature_2m_max) && daily.temperature_2m_max.length > 0)
                    root.tempMax = Number(daily.temperature_2m_max[0]);
                else
                    root.tempMax = cur.temperature_2m;

                if (daily && Array.isArray(daily.temperature_2m_min) && daily.temperature_2m_min.length > 0)
                    root.tempMin = Number(daily.temperature_2m_min[0]);
                else
                    root.tempMin = cur.temperature_2m;

                root.lastUpdatedText = root._formatClockNow();
                root.hasData = true;
                root.error = false;
            } catch (err) {
                root.error = true;
            }
        };

        xhr.ontimeout = function() {
            if (root._weatherXhr !== xhr)
                return;
            root._weatherXhr = null;
            root.loading = false;
            root.error = true;
        };

        try {
            xhr.open("GET", url, true);
            xhr.timeout = 8000;
            xhr.send();
        } catch (err) {
            root._weatherXhr = null;
            root.loading = false;
            root.error = true;
        }
    }

    function clearSearch() {
        root._searchSeq += 1;
        if (root._geoXhr) {
            try {
                root._geoXhr.abort();
            } catch (e) {}
            root._geoXhr = null;
        }
        root.searching = false;
        root.searchError = false;
        root.searchResults = [];
    }

    function searchCity(rawQuery) {
        const query = String(rawQuery || "").trim();
        if (query.length < 2) {
            root.clearSearch();
            return;
        }

        const seq = root._searchSeq + 1;
        root._searchSeq = seq;
        if (root._geoXhr) {
            try {
                root._geoXhr.abort();
            } catch (e) {}
            root._geoXhr = null;
        }

        const url = "https://geocoding-api.open-meteo.com/v1/search"
            + "?name=" + encodeURIComponent(query)
            + "&count=6&language=es&format=json";

        const xhr = new XMLHttpRequest();
        root._geoXhr = xhr;
        root.searching = true;
        root.searchError = false;

        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            if (root._searchSeq !== seq)
                return;
            root._geoXhr = null;
            root.searching = false;

            if (xhr.status < 200 || xhr.status >= 300) {
                root.searchError = true;
                root.searchResults = [];
                return;
            }

            try {
                const payload = JSON.parse(xhr.responseText);
                const list = payload && Array.isArray(payload.results) ? payload.results : [];
                const out = [];
                for (let i = 0; i < list.length; i++) {
                    const it = list[i];
                    if (!it || typeof it.name !== "string")
                        continue;
                    if (typeof it.latitude !== "number" || typeof it.longitude !== "number")
                        continue;
                    const parts = [];
                    if (it.admin1 && String(it.admin1).trim().length > 0 && it.admin1 !== it.name)
                        parts.push(String(it.admin1).trim());
                    if (it.country && String(it.country).trim().length > 0)
                        parts.push(String(it.country).trim());
                    const subtitle = parts.join(", ");
                    out.push({
                        name: it.name,
                        subtitle: subtitle,
                        latitude: it.latitude,
                        longitude: it.longitude
                    });
                }
                root.searchResults = out;
                root.searchError = false;
            } catch (err) {
                root.searchError = true;
                root.searchResults = [];
            }
        };

        xhr.ontimeout = function() {
            if (root._searchSeq !== seq)
                return;
            root._geoXhr = null;
            root.searching = false;
            root.searchError = true;
            root.searchResults = [];
        };

        try {
            xhr.open("GET", url, true);
            xhr.timeout = 8000;
            xhr.send();
        } catch (err) {
            root._geoXhr = null;
            root.searching = false;
            root.searchError = true;
            root.searchResults = [];
        }
    }
}
