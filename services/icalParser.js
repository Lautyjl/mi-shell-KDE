.pragma library

// Parser RFC 5545 en JavaScript puro (sin dependencias externas).
// Compatible con QML (.pragma library) y reutilizable en tests unitarios con Node.js.

var _WEEKDAY_MAP = {
    "SU": 0,
    "MO": 1,
    "TU": 2,
    "WE": 3,
    "TH": 4,
    "FR": 5,
    "SA": 6
};

function pad2(n) {
    return n < 10 ? ("0" + n) : String(n);
}

function dateKeyFromParts(year, month0, day) {
    return String(year) + "-" + pad2(month0 + 1) + "-" + pad2(day);
}

function dateKeyFromDate(d) {
    return dateKeyFromParts(d.getFullYear(), d.getMonth(), d.getDate());
}

function formatTimeHHMM(d) {
    return pad2(d.getHours()) + ":" + pad2(d.getMinutes());
}

function unfoldLines(rawText) {
    if (!rawText)
        return [];
    var normalized = String(rawText).replace(/\r\n/g, "\n").replace(/\r/g, "\n");
    var rawLines = normalized.split("\n");
    var out = [];
    for (var i = 0; i < rawLines.length; i++) {
        var line = rawLines[i];
        if (line.length === 0)
            continue;
        var first = line.charAt(0);
        if ((first === " " || first === "\t") && out.length > 0) {
            out[out.length - 1] += line.slice(1);
        } else {
            out.push(line);
        }
    }
    return out;
}

function unescapeText(value) {
    if (!value)
        return "";
    var out = "";
    var s = String(value);
    for (var i = 0; i < s.length; i++) {
        var ch = s.charAt(i);
        if (ch === "\\" && i + 1 < s.length) {
            var next = s.charAt(i + 1);
            if (next === "n" || next === "N") {
                out += " ";
            } else if (next === "," || next === ";" || next === "\\") {
                out += next;
            } else {
                out += next;
            }
            i += 1;
        } else {
            out += ch;
        }
    }
    return out.trim();
}

function parseContentLine(line) {
    var inQuotes = false;
    var colonIdx = -1;
    for (var i = 0; i < line.length; i++) {
        var c = line.charAt(i);
        if (c === "\"") {
            inQuotes = !inQuotes;
        } else if (c === ":" && !inQuotes) {
            colonIdx = i;
            break;
        }
    }
    if (colonIdx <= 0)
        return null;

    var head = line.slice(0, colonIdx);
    var value = line.slice(colonIdx + 1);

    // Separar nombre de propiedad y parámetros respetando comillas
    var segments = [];
    var cur = "";
    inQuotes = false;
    for (var j = 0; j < head.length; j++) {
        var hc = head.charAt(j);
        if (hc === "\"") {
            inQuotes = !inQuotes;
        } else if (hc === ";" && !inQuotes) {
            segments.push(cur);
            cur = "";
        } else {
            cur += hc;
        }
    }
    segments.push(cur);

    var name = segments[0].trim().toUpperCase();
    var params = {};
    for (var k = 1; k < segments.length; k++) {
        var eq = segments[k].indexOf("=");
        if (eq > 0) {
            var pKey = segments[k].slice(0, eq).trim().toUpperCase();
            var pVal = segments[k].slice(eq + 1).trim();
            if (pVal.length >= 2 && pVal.charAt(0) === "\"" && pVal.charAt(pVal.length - 1) === "\"")
                pVal = pVal.slice(1, -1);
            params[pKey] = pVal;
        }
    }

    return { name: name, params: params, value: value };
}

function parseIcalDateTime(rawValue, params) {
    if (!rawValue)
        return null;
    var v = String(rawValue).trim();
    var valueType = (params && params.VALUE) ? String(params.VALUE).toUpperCase() : "";

    // Evento de día completo: VALUE=DATE o YYYYMMDD
    if (valueType === "DATE" || /^\d{8}$/.test(v)) {
        var dy = parseInt(v.slice(0, 4), 10);
        var dm = parseInt(v.slice(4, 6), 10) - 1;
        var dd = parseInt(v.slice(6, 8), 10);
        if (isNaN(dy) || isNaN(dm) || isNaN(dd))
            return null;
        return {
            date: new Date(dy, dm, dd, 0, 0, 0, 0),
            allDay: true,
            isUtc: false
        };
    }

    // Timestamp: YYYYMMDDTHHMMSS(Z)?
    var match = /^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})?(Z)?$/i.exec(v);
    if (!match)
        return null;

    var year = parseInt(match[1], 10);
    var month = parseInt(match[2], 10) - 1;
    var day = parseInt(match[3], 10);
    var hour = parseInt(match[4], 10);
    var minute = parseInt(match[5], 10);
    var second = match[6] ? parseInt(match[6], 10) : 0;
    var isUtc = Boolean(match[7]);

    var dt = isUtc
        ? new Date(Date.UTC(year, month, day, hour, minute, second, 0))
        : new Date(year, month, day, hour, minute, second, 0);

    return {
        date: dt,
        allDay: false,
        isUtc: isUtc
    };
}

function parseRRule(rawValue) {
    if (!rawValue)
        return null;
    var parts = String(rawValue).trim().split(";");
    var rule = {
        freq: "",
        interval: 1,
        count: null,
        untilMs: null,
        byDay: null
    };

    for (var i = 0; i < parts.length; i++) {
        var eq = parts[i].indexOf("=");
        if (eq <= 0)
            continue;
        var key = parts[i].slice(0, eq).trim().toUpperCase();
        var val = parts[i].slice(eq + 1).trim().toUpperCase();
        if (key === "FREQ") {
            rule.freq = val;
        } else if (key === "INTERVAL") {
            var n = parseInt(val, 10);
            if (!isNaN(n) && n > 0)
                rule.interval = n;
        } else if (key === "COUNT") {
            var c = parseInt(val, 10);
            if (!isNaN(c) && c > 0)
                rule.count = c;
        } else if (key === "UNTIL") {
            var parsedUntil = parseIcalDateTime(val, val.length === 8 ? { VALUE: "DATE" } : {});
            if (parsedUntil) {
                if (parsedUntil.allDay) {
                    // UNTIL en formato DATE incluye todo ese día local
                    rule.untilMs = new Date(
                        parsedUntil.date.getFullYear(),
                        parsedUntil.date.getMonth(),
                        parsedUntil.date.getDate(),
                        23, 59, 59, 999
                    ).getTime();
                } else {
                    rule.untilMs = parsedUntil.date.getTime();
                }
            }
        } else if (key === "BYDAY") {
            var dayTokens = val.split(",");
            var days = [];
            for (var j = 0; j < dayTokens.length; j++) {
                var tok = dayTokens[j].replace(/^[+-]?\d+/, "");
                if (_WEEKDAY_MAP[tok] !== undefined && days.indexOf(_WEEKDAY_MAP[tok]) === -1)
                    days.push(_WEEKDAY_MAP[tok]);
            }
            if (days.length > 0)
                rule.byDay = days;
        }
    }

    if (rule.freq !== "WEEKLY" && rule.freq !== "MONTHLY" && rule.freq !== "YEARLY")
        return null;

    return rule;
}

function parseIcal(rawText) {
    var lines = unfoldLines(rawText);
    var events = [];
    var current = null;
    var inAlarm = false;

    for (var i = 0; i < lines.length; i++) {
        var line = lines[i];
        var upper = line.trim().toUpperCase();

        if (upper === "BEGIN:VEVENT") {
            current = {
                uid: "",
                summary: "",
                start: null,
                end: null,
                rrule: null
            };
            inAlarm = false;
            continue;
        }
        if (upper === "END:VEVENT") {
            if (current && current.start) {
                if (!current.summary)
                    current.summary = "Sin título";
                var durationMs = 0;
                if (current.end) {
                    durationMs = current.end.date.getTime() - current.start.date.getTime();
                } else if (current.start.allDay) {
                    durationMs = 86400000;
                }
                if (durationMs < 0)
                    durationMs = 0;
                events.push({
                    uid: current.uid,
                    summary: current.summary,
                    startDate: current.start.date,
                    allDay: current.start.allDay,
                    durationMs: durationMs,
                    rrule: current.rrule
                });
            }
            current = null;
            inAlarm = false;
            continue;
        }
        if (!current)
            continue;

        if (upper === "BEGIN:VALARM") {
            inAlarm = true;
            continue;
        }
        if (upper === "END:VALARM") {
            inAlarm = false;
            continue;
        }
        if (inAlarm)
            continue;

        var parsed = parseContentLine(line);
        if (!parsed)
            continue;

        if (parsed.name === "UID") {
            current.uid = parsed.value.trim();
        } else if (parsed.name === "SUMMARY") {
            current.summary = unescapeText(parsed.value);
        } else if (parsed.name === "DTSTART") {
            current.start = parseIcalDateTime(parsed.value, parsed.params);
        } else if (parsed.name === "DTEND") {
            current.end = parseIcalDateTime(parsed.value, parsed.params);
        } else if (parsed.name === "RRULE") {
            current.rrule = parseRRule(parsed.value);
        }
    }

    return events;
}

function _startOfLocalDay(d) {
    return new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, 0, 0, 0);
}

function _pushOccurrenceInstances(out, ev, occStart, rangeStartMs, rangeEndMs) {
    var startMs = occStart.getTime();
    var endMs = startMs + ev.durationMs;

    if (ev.allDay) {
        // DTEND exclusivo en RFC 5545; asegurar al menos 1 día
        var effEndMs = ev.durationMs > 0 ? endMs : (startMs + 86400000);
        if (effEndMs <= rangeStartMs || startMs >= rangeEndMs)
            return;
        var dayCursor = _startOfLocalDay(occStart);
        var maxSpan = 60;
        var count = 0;
        while (dayCursor.getTime() < effEndMs && count < maxSpan) {
            var curMs = dayCursor.getTime();
            if (curMs >= rangeStartMs && curMs < rangeEndMs) {
                out.push({
                    uid: ev.uid,
                    summary: ev.summary,
                    startMs: curMs,
                    endMs: effEndMs,
                    allDay: true,
                    dateKey: dateKeyFromDate(dayCursor),
                    timeText: "Todo el día"
                });
            }
            dayCursor = new Date(dayCursor.getFullYear(), dayCursor.getMonth(), dayCursor.getDate() + 1, 0, 0, 0, 0);
            count += 1;
        }
        return;
    }

    if (endMs <= rangeStartMs && startMs < rangeStartMs)
        return;
    if (startMs >= rangeEndMs)
        return;

    out.push({
        uid: ev.uid,
        summary: ev.summary,
        startMs: startMs,
        endMs: endMs,
        allDay: false,
        dateKey: dateKeyFromDate(occStart),
        timeText: formatTimeHHMM(occStart)
    });
}

function expandEvents(baseEvents, rangeStart, rangeEnd) {
    var out = [];
    if (!Array.isArray(baseEvents) || !rangeStart || !rangeEnd)
        return out;

    var rangeStartMs = rangeStart.getTime();
    var rangeEndMs = rangeEnd.getTime();
    var maxIterations = 2000;

    for (var i = 0; i < baseEvents.length; i++) {
        var ev = baseEvents[i];
        var base = ev.startDate;
        if (!ev.rrule) {
            _pushOccurrenceInstances(out, ev, base, rangeStartMs, rangeEndMs);
            continue;
        }

        var rule = ev.rrule;
        var interval = rule.interval || 1;
        var maxCount = rule.count;
        var untilMs = rule.untilMs;
        var emittedCount = 0;

        var baseY = base.getFullYear();
        var baseM = base.getMonth();
        var baseD = base.getDate();
        var baseH = base.getHours();
        var baseMin = base.getMinutes();
        var baseSec = base.getSeconds();

        if (rule.freq === "WEEKLY") {
            var targetDays = rule.byDay && rule.byDay.length > 0
                ? rule.byDay.slice().sort(function(a, b) { return a - b; })
                : [base.getDay()];

            // Inicio de la semana de base (domingo = 0)
            var baseWeekStart = new Date(baseY, baseM, baseD - base.getDay(), baseH, baseMin, baseSec, 0);
            var weekIdx = 0;
            // Avanzar rápido si la fecha base está muy atrás en el pasado (cuando no hay COUNT)
            if (!maxCount && baseWeekStart.getTime() < rangeStartMs) {
                var weekSpanMs = interval * 7 * 86400000;
                var diffMs = rangeStartMs - baseWeekStart.getTime();
                var jump = Math.floor(diffMs / weekSpanMs) - 1;
                if (jump > 0)
                    weekIdx = jump;
            }

            var iterW = 0;
            var doneW = false;
            while (!doneW && iterW < maxIterations) {
                iterW += 1;
                var curWeekOffset = weekIdx * interval * 7;
                for (var d = 0; d < targetDays.length; d++) {
                    var occ = new Date(
                        baseWeekStart.getFullYear(),
                        baseWeekStart.getMonth(),
                        baseWeekStart.getDate() + curWeekOffset + targetDays[d],
                        baseH, baseMin, baseSec, 0
                    );
                    var occMs = occ.getTime();
                    if (occMs < base.getTime())
                        continue;
                    if (untilMs !== null && occMs > untilMs) {
                        doneW = true;
                        break;
                    }
                    if (occMs >= rangeEndMs) {
                        doneW = true;
                        break;
                    }
                    emittedCount += 1;
                    _pushOccurrenceInstances(out, ev, occ, rangeStartMs, rangeEndMs);
                    if (maxCount !== null && emittedCount >= maxCount) {
                        doneW = true;
                        break;
                    }
                }
                weekIdx += 1;
            }
        } else if (rule.freq === "MONTHLY") {
            var monthOffset = 0;
            if (!maxCount && base.getTime() < rangeStartMs) {
                var monthsDiff = (rangeStart.getFullYear() - baseY) * 12 + (rangeStart.getMonth() - baseM);
                var jumpM = Math.floor(monthsDiff / interval) - 1;
                if (jumpM > 0)
                    monthOffset = jumpM * interval;
            }

            var iterM = 0;
            while (iterM < maxIterations) {
                iterM += 1;
                var totalMonths = baseM + monthOffset;
                var targetY = baseY + Math.floor(totalMonths / 12);
                var targetM = totalMonths % 12;
                if (targetM < 0) {
                    targetM += 12;
                    targetY -= 1;
                }
                var occM = new Date(targetY, targetM, baseD, baseH, baseMin, baseSec, 0);
                // Saltar meses que no tienen ese día (ej. 31 en febrero/abril)
                if (occM.getMonth() === targetM) {
                    var occMMs = occM.getTime();
                    if (untilMs !== null && occMMs > untilMs)
                        break;
                    if (occMMs >= rangeEndMs)
                        break;
                    emittedCount += 1;
                    _pushOccurrenceInstances(out, ev, occM, rangeStartMs, rangeEndMs);
                    if (maxCount !== null && emittedCount >= maxCount)
                        break;
                } else {
                    var firstOfMonth = new Date(targetY, targetM, 1).getTime();
                    if (untilMs !== null && firstOfMonth > untilMs)
                        break;
                    if (firstOfMonth >= rangeEndMs)
                        break;
                }
                monthOffset += interval;
            }
        } else if (rule.freq === "YEARLY") {
            var yearOffset = 0;
            if (!maxCount && base.getTime() < rangeStartMs) {
                var yearsDiff = rangeStart.getFullYear() - baseY;
                var jumpY = Math.floor(yearsDiff / interval) - 1;
                if (jumpY > 0)
                    yearOffset = jumpY * interval;
            }

            var iterY = 0;
            while (iterY < maxIterations) {
                iterY += 1;
                var yTarget = baseY + yearOffset;
                var occY = new Date(yTarget, baseM, baseD, baseH, baseMin, baseSec, 0);
                if (occY.getMonth() === baseM && occY.getDate() === baseD) {
                    var occYMs = occY.getTime();
                    if (untilMs !== null && occYMs > untilMs)
                        break;
                    if (occYMs >= rangeEndMs)
                        break;
                    emittedCount += 1;
                    _pushOccurrenceInstances(out, ev, occY, rangeStartMs, rangeEndMs);
                    if (maxCount !== null && emittedCount >= maxCount)
                        break;
                } else {
                    var janFirst = new Date(yTarget, 0, 1).getTime();
                    if (untilMs !== null && janFirst > untilMs)
                        break;
                    if (janFirst >= rangeEndMs)
                        break;
                }
                yearOffset += interval;
            }
        }
    }

    out.sort(function(a, b) {
        if (a.startMs !== b.startMs)
            return a.startMs - b.startMs;
        if (a.allDay !== b.allDay)
            return a.allDay ? -1 : 1;
        return a.summary.localeCompare(b.summary);
    });

    return out;
}
