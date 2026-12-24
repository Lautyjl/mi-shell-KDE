pragma Singleton

import QtQuick
import Quickshell
import "../config"

Singleton {
    id: root

    readonly property var _months: [
        "enero", "febrero", "marzo", "abril", "mayo", "junio",
        "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"
    ]
    readonly property var _monthsShort: [
        "ene", "feb", "mar", "abr", "may", "jun",
        "jul", "ago", "sep", "oct", "nov", "dic"
    ]
    readonly property var _days: [
        "domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"
    ]
    readonly property var _daysShort: [
        "dom", "lun", "mar", "mié", "jue", "vie", "sáb"
    ]
    readonly property var weekdayHeaders: ["Lu", "Ma", "Mi", "Ju", "Vi", "Sá", "Do"]

    SystemClock {
        id: clock
        precision: Config.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    readonly property date currentDate: clock.date
    readonly property int currentYear: currentDate.getFullYear()
    readonly property int currentMonth: currentDate.getMonth()
    readonly property int currentDay: currentDate.getDate()

    readonly property string timeText: {
        const hh = String(currentDate.getHours()).padStart(2, "0");
        const mm = String(currentDate.getMinutes()).padStart(2, "0");
        if (Config.showSeconds) {
            const ss = String(currentDate.getSeconds()).padStart(2, "0");
            return `${hh}:${mm}:${ss}`;
        }
        return `${hh}:${mm}`;
    }

    readonly property string dateShortText: {
        const dName = _daysShort[currentDate.getDay()];
        const dNum = currentDate.getDate();
        const mName = _monthsShort[currentDate.getMonth()];
        return `${dName} ${dNum} ${mName}`;
    }

    readonly property string dateLongText: {
        const dName = _days[currentDate.getDay()];
        const dNum = currentDate.getDate();
        const mName = _months[currentDate.getMonth()];
        const year = currentDate.getFullYear();
        return `${dName}, ${dNum} de ${mName} de ${year}`;
    }

    function monthLabel(year, month) {
        const name = _months[month] || "";
        const cap = name.length > 0 ? name.charAt(0).toUpperCase() + name.slice(1) : "";
        return `${cap} ${year}`;
    }

    // Genera exactamente 42 celdas (6 filas x 7 columnas) comenzando en lunes
    function calendarDays(year, month) {
        const firstDay = new Date(year, month, 1);
        const startOffset = (firstDay.getDay() + 6) % 7; // 0 = lunes, 6 = domingo
        const daysInMonth = new Date(year, month + 1, 0).getDate();
        const daysInPrevMonth = new Date(year, month, 0).getDate();

        const cells = [];
        for (let i = 0; i < 42; i++) {
            const dayOffset = i - startOffset + 1;
            let cellYear = year;
            let cellMonth = month;
            let cellDay = dayOffset;
            let isCurrentMonth = true;

            if (dayOffset <= 0) {
                isCurrentMonth = false;
                cellDay = daysInPrevMonth + dayOffset;
                cellMonth = month - 1;
                if (cellMonth < 0) {
                    cellMonth = 11;
                    cellYear -= 1;
                }
            } else if (dayOffset > daysInMonth) {
                isCurrentMonth = false;
                cellDay = dayOffset - daysInMonth;
                cellMonth = month + 1;
                if (cellMonth > 11) {
                    cellMonth = 0;
                    cellYear += 1;
                }
            }

            const isToday = (
                cellYear === root.currentYear &&
                cellMonth === root.currentMonth &&
                cellDay === root.currentDay
            );

            cells.push({
                day: cellDay,
                month: cellMonth,
                year: cellYear,
                isCurrentMonth: isCurrentMonth,
                isToday: isToday
            });
        }
        return cells;
    }
}
