import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../config"
import "../../services"
import "../../theme"
import "../bar"

Item {
    id: root

    property string initialSection: "notifications"
    property string activeSection: root.initialSection === "events" ? "events" : "notifications"

    property int viewYear: TimeService.currentYear
    property int viewMonth: TimeService.currentMonth
    property int selectedYear: TimeService.currentYear
    property int selectedMonth: TimeService.currentMonth
    property int selectedDay: TimeService.currentDay
    readonly property var daysModel: TimeService.calendarDays(root.viewYear, root.viewMonth)

    readonly property var _weekdays: ["L", "M", "X", "J", "V", "S", "D"]
    readonly property var _monthsCap: [
        "Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"
    ]
    readonly property string viewMonthName: root._monthsCap[root.viewMonth] || ""

    readonly property bool isViewingCurrentMonth: (
        root.viewYear === TimeService.currentYear &&
        root.viewMonth === TimeService.currentMonth
    )
    readonly property bool isSelectedToday: (
        root.selectedYear === TimeService.currentYear &&
        root.selectedMonth === TimeService.currentMonth &&
        root.selectedDay === TimeService.currentDay
    )

    readonly property var monthEventKeys: {
        const _rev = CalendarEventsService.revision;
        void _rev;
        if (!Config.enableCalendarEvents || !CalendarEventsService.hasUrl)
            return ({});
        return CalendarEventsService.eventDateKeysForMonth(root.viewYear, root.viewMonth);
    }

    readonly property var selectedDayEvents: {
        const _rev = CalendarEventsService.revision;
        void _rev;
        if (!Config.enableCalendarEvents || !CalendarEventsService.hasUrl)
            return [];
        return CalendarEventsService.eventsForDate(root.selectedYear, root.selectedMonth, root.selectedDay);
    }

    readonly property bool showingFallbackUpcoming: root.selectedDayEvents.length === 0
    readonly property var displayedEvents: {
        const _rev = CalendarEventsService.revision;
        void _rev;
        if (!Config.enableCalendarEvents || !CalendarEventsService.hasUrl)
            return [];
        if (root.selectedDayEvents.length > 0)
            return root.selectedDayEvents;
        return CalendarEventsService.upcomingEvents(
            TimeService.currentYear,
            TimeService.currentMonth,
            TimeService.currentDay,
            12
        );
    }

    readonly property int colGap: Math.round(Theme.spacingLg * Config.uiScale)
    readonly property int rightColWidth: Math.max(
        Math.round(Theme.hubCalendarRightMinWidth * Config.uiScale),
        Math.min(
            Math.round(Theme.hubCalendarRightMaxWidth * Config.uiScale),
            Math.round(Math.max(0, root.width - root.colGap - Theme.borderWidth) * Theme.hubCalendarRightRatio)
        )
    )

    signal sectionChangedByUser(string section)
    signal closeRequested()
    signal settingsRequested()

    onInitialSectionChanged: {
        if (root.initialSection === "events" || root.initialSection === "notifications")
            root.activeSection = root.initialSection;
    }

    Component.onCompleted: {
        SystemService.refreshUptime();
        if (Config.enableNotifications) {
            NotificationService.openHistory();
            NotificationService.refreshDaemonStatus();
        }
    }

    Timer {
        interval: 60000
        running: root.visible
        repeat: true
        onTriggered: SystemService.refreshUptime()
    }

    function setSection(sec) {
        if (root.activeSection === sec)
            return;
        root.activeSection = sec;
        root.sectionChangedByUser(sec);
    }

    function prevMonth() {
        if (root.viewMonth === 0) {
            root.viewMonth = 11;
            root.viewYear -= 1;
        } else {
            root.viewMonth -= 1;
        }
    }

    function nextMonth() {
        if (root.viewMonth === 11) {
            root.viewMonth = 0;
            root.viewYear += 1;
        } else {
            root.viewMonth += 1;
        }
    }

    function goToday() {
        root.viewYear = TimeService.currentYear;
        root.viewMonth = TimeService.currentMonth;
        root.selectedYear = TimeService.currentYear;
        root.selectedMonth = TimeService.currentMonth;
        root.selectedDay = TimeService.currentDay;
    }

    function selectDay(cell) {
        root.selectedYear = cell.year;
        root.selectedMonth = cell.month;
        root.selectedDay = cell.day;
        if (cell.year !== root.viewYear || cell.month !== root.viewMonth) {
            root.viewYear = cell.year;
            root.viewMonth = cell.month;
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: root.colGap

        // =====================================================================
        // COLUMNA IZQUIERDA (~56%): Encabezado Mes/Año + Grilla mensual
        // =====================================================================
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 0
            spacing: Math.round(Theme.spacingMd * Config.uiScale)

            // Encabezado del mes + botón Hoy + flechas < >
            RowLayout {
                readonly property int hdrH: Math.round(Theme.hubHeaderHeight * Config.uiScale)
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumWidth: 0
                Layout.preferredHeight: hdrH
                Layout.maximumHeight: hdrH
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                Row {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)
                    clip: true

                    Text {
                        text: root.viewMonthName
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round((Theme.fontSizeTitle + 5) * Config.uiScale)
                        font.weight: Font.Bold
                    }

                    Text {
                        text: String(root.viewYear)
                        renderType: Text.NativeRendering
                        color: Theme.surfaceAccent
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round((Theme.fontSizeTitle + 5) * Config.uiScale)
                        font.weight: Font.DemiBold
                    }
                }

                // Botón "Hoy"
                Rectangle {
                    id: todayBtn
                    readonly property int btnH: Math.round(Theme.hubCalendarNavBtnSize * Config.uiScale)
                    readonly property bool isCurrent: root.isViewingCurrentMonth && root.isSelectedToday
                    Layout.fillHeight: false
                    Layout.preferredHeight: btnH
                    Layout.maximumHeight: btnH
                    Layout.preferredWidth: Math.round(todayText.implicitWidth + Math.round(20 * Config.uiScale))
                    implicitHeight: btnH
                    implicitWidth: Layout.preferredWidth
                    radius: Math.round(height / 2)
                    color: todayMouse.containsMouse
                        ? Theme.glassCardHoverBackground
                        : (todayBtn.isCurrent ? Theme.transparent : Theme.hubAccentPillBg)
                    border.width: Theme.borderWidth
                    border.color: todayBtn.isCurrent ? Theme.hubDivider : Theme.hubAccentPillBorder

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Text {
                        id: todayText
                        anchors.centerIn: parent
                        text: "Hoy"
                        renderType: Text.NativeRendering
                        color: todayBtn.isCurrent ? Theme.textMuted : Theme.surfaceAccent
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        id: todayMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.goToday()
                    }
                }

                // Flecha mes anterior
                Rectangle {
                    readonly property int navS: Math.round(Theme.hubCalendarNavBtnSize * Config.uiScale)
                    Layout.fillHeight: false
                    Layout.preferredWidth: navS
                    Layout.preferredHeight: navS
                    Layout.maximumHeight: navS
                    implicitWidth: navS
                    implicitHeight: navS
                    radius: Math.round(height / 2)
                    color: prevMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.glassBorderSubtle

                    IconGlyph {
                        anchors.centerIn: parent
                        name: "chevron_left"
                        size: Math.round(12 * Config.uiScale)
                        strokeColor: prevMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                    }

                    MouseArea {
                        id: prevMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.prevMonth()
                    }
                }

                // Flecha mes siguiente
                Rectangle {
                    readonly property int navS: Math.round(Theme.hubCalendarNavBtnSize * Config.uiScale)
                    Layout.fillHeight: false
                    Layout.preferredWidth: navS
                    Layout.preferredHeight: navS
                    Layout.maximumHeight: navS
                    implicitWidth: navS
                    implicitHeight: navS
                    radius: Math.round(height / 2)
                    color: nextMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.glassBorderSubtle

                    IconGlyph {
                        anchors.centerIn: parent
                        name: "chevron_right"
                        size: Math.round(12 * Config.uiScale)
                        strokeColor: nextMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                    }

                    MouseArea {
                        id: nextMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.nextMonth()
                    }
                }
            }

            // Encabezado de días de la semana (L M X J V S D)
            GridLayout {
                readonly property int wkH: Math.round(Theme.hubWeekdayRowHeight * Config.uiScale)
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumWidth: 0
                Layout.preferredHeight: wkH
                Layout.maximumHeight: wkH
                columns: 7
                columnSpacing: Math.round(Theme.spacingSm * Config.uiScale)

                Repeater {
                    model: root._weekdays

                    Text {
                        required property string modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        renderType: Text.NativeRendering
                        color: index >= 5 ? Theme.surfaceAccent : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        font.weight: Font.DemiBold
                    }
                }
            }

            // Grilla mensual espaciosa 6 × 7
            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                Layout.minimumHeight: 0
                columns: 7
                rows: 6
                rowSpacing: Math.round(Theme.spacingSm * Config.uiScale)
                columnSpacing: Math.round(Theme.spacingSm * Config.uiScale)

                Repeater {
                    model: root.daysModel

                    Rectangle {
                        id: dayCell
                        required property var modelData
                        readonly property bool isSelected: (
                            modelData.year === root.selectedYear &&
                            modelData.month === root.selectedMonth &&
                            modelData.day === root.selectedDay
                        )
                        readonly property string key: CalendarEventsService.dateKey(
                            modelData.year,
                            modelData.month,
                            modelData.day
                        )
                        readonly property bool hasEvent: Boolean(root.monthEventKeys[dayCell.key])

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: 0
                        radius: Math.round(Theme.hubCalendarDayRadius * Config.uiScale)
                        color: {
                            if (modelData.isToday)
                                return Theme.surfaceAccent;
                            if (dayCell.isSelected)
                                return Theme.glassCardActiveBackground;
                            if (dayMouse.containsMouse)
                                return Theme.glassCardHoverBackground;
                            return Theme.transparent;
                        }
                        border.width: (dayCell.isSelected && !modelData.isToday) ? Theme.borderWidth : 0
                        border.color: Theme.accentBorder

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Text {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: dayCell.hasEvent ? Math.round(-3 * Config.uiScale) : 0
                            text: String(dayCell.modelData.day)
                            renderType: Text.NativeRendering
                            color: {
                                if (dayCell.modelData.isToday)
                                    return Theme.textInverse;
                                if (dayCell.modelData.isCurrentMonth)
                                    return Theme.textPrimary;
                                return Theme.textMuted;
                            }
                            opacity: (!dayCell.modelData.isToday && !dayCell.modelData.isCurrentMonth) ? Theme.mutedOpacity : 1.0
                            font.family: Theme.monoFamily
                            font.pixelSize: Math.round(Theme.hubCalendarDayFontSize * Config.uiScale)
                            font.weight: (dayCell.modelData.isToday || dayCell.isSelected) ? Font.Bold : Font.Normal
                        }

                        Rectangle {
                            visible: dayCell.hasEvent
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Math.round(6 * Config.uiScale)
                            width: Math.round((Theme.hubEventDotSize + 1) * Config.uiScale)
                            height: Math.round((Theme.hubEventDotSize + 1) * Config.uiScale)
                            radius: Math.round(height / 2)
                            color: dayCell.modelData.isToday ? Theme.textInverse : Theme.surfaceAccent
                        }

                        MouseArea {
                            id: dayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectDay(dayCell.modelData)
                        }
                    }
                }
            }

            // Pie discreto del calendario con fecha seleccionada
            RowLayout {
                readonly property int footH: Math.round(Theme.hubCalendarFooterHeight * Config.uiScale)
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumWidth: 0
                Layout.preferredHeight: footH
                Layout.maximumHeight: footH
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                Rectangle {
                    Layout.fillHeight: false
                    Layout.preferredWidth: Math.round(6 * Config.uiScale)
                    Layout.preferredHeight: Math.round(6 * Config.uiScale)
                    radius: Math.round(height / 2)
                    color: Theme.surfaceAccent
                }

                Text {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.isSelectedToday
                        ? TimeService.dateLongText
                        : ("Seleccionado: " + CalendarEventsService.formatShortDate(
                            CalendarEventsService.dateKey(root.selectedYear, root.selectedMonth, root.selectedDay)
                        ) + " " + root.selectedYear)
                    renderType: Text.NativeRendering
                    color: Theme.textSecondary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    elide: Text.ElideRight
                }

                Text {
                    visible: Config.enableCalendarEvents && root.selectedDayEvents.length > 0
                    text: root.selectedDayEvents.length === 1
                        ? "1 evento"
                        : `${root.selectedDayEvents.length} eventos`
                    renderType: Text.NativeRendering
                    color: Theme.surfaceAccent
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    font.weight: Font.DemiBold

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setSection("events")
                    }
                }
            }
        }

        // Separador vertical sutil entre las dos columnas
        Rectangle {
            Layout.fillWidth: false
            Layout.fillHeight: true
            Layout.preferredWidth: Theme.borderWidth
            Layout.minimumWidth: Theme.borderWidth
            Layout.maximumWidth: Theme.borderWidth
            color: Theme.hubDivider
        }

        // =====================================================================
        // COLUMNA DERECHA (~44%, ancho acotado y protegido)
        // =====================================================================
        ColumnLayout {
            Layout.fillWidth: false
            Layout.fillHeight: true
            Layout.preferredWidth: root.rightColWidth
            Layout.minimumWidth: 0
            Layout.maximumWidth: root.rightColWidth
            spacing: Math.round(Theme.spacingMd * Config.uiScale)
            clip: true

            // 1) Reloj digital grande + uptime a la izquierda, píldora de clima a la derecha
            RowLayout {
                readonly property int topH: Math.round(Theme.hubClockRowHeight * Config.uiScale)
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumWidth: 0
                Layout.preferredHeight: topH
                Layout.maximumHeight: topH
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Math.round(2 * Config.uiScale)

                    Text {
                        Layout.fillWidth: true
                        text: TimeService.timeText
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.hubClockFontSize * Config.uiScale)
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: SystemService.uptimeText
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        elide: Text.ElideRight
                    }
                }

                // Píldora compacta de clima/temperatura con color acento
                Rectangle {
                    id: weatherPill
                    visible: Config.enableWeather
                    readonly property int pillH: Math.round(Theme.hubWeatherPillHeight * Config.uiScale)
                    Layout.fillHeight: false
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: pillH
                    Layout.maximumHeight: pillH
                    Layout.preferredWidth: Math.min(
                        Math.round(142 * Config.uiScale),
                        Math.round(weatherRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                    )
                    implicitHeight: pillH
                    implicitWidth: Layout.preferredWidth
                    radius: Math.round(height / 2)
                    color: weatherMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.hubAccentPillBg
                    border.width: Theme.borderWidth
                    border.color: Theme.hubAccentPillBorder
                    opacity: WeatherService.loading ? Theme.mutedOpacity : 1.0
                    clip: true

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    RowLayout {
                        id: weatherRow
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - Math.round(Theme.spacingMd * Config.uiScale))
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        IconGlyph {
                            name: WeatherService.hasData ? WeatherService.iconName : "weather_cloud"
                            size: Math.round((Theme.iconSize + 3) * Config.uiScale)
                            strokeColor: Theme.surfaceAccent
                        }

                        ColumnLayout {
                            Layout.minimumWidth: 0
                            spacing: 0

                            Text {
                                text: WeatherService.hasData
                                    ? (Math.round(WeatherService.temperature) + "°")
                                    : (WeatherService.loading ? "..." : "--°")
                                renderType: Text.NativeRendering
                                color: Theme.surfaceAccent
                                font.family: Theme.monoFamily
                                font.pixelSize: Math.round(Theme.hubWeatherTempFontSize * Config.uiScale)
                                font.weight: Font.Bold
                            }

                            Text {
                                Layout.maximumWidth: Math.round(80 * Config.uiScale)
                                text: WeatherService.hasData
                                    ? Config.weatherCity
                                    : (WeatherService.error ? "Sin red" : Config.weatherCity)
                                renderType: Text.NativeRendering
                                color: Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        id: weatherMouse
                        anchors.fill: parent
                        enabled: !WeatherService.loading
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: WeatherService.refresh()
                    }
                }
            }

            // 2) Selector segmentado tipo píldora: Notificaciones | Eventos
            Rectangle {
                id: rightSegTrack
                readonly property int segH: Math.round(Theme.hubSegmentHeight * Config.uiScale)
                readonly property int segPad: Math.round(Theme.hubSegmentPadding * Config.uiScale)
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumWidth: 0
                Layout.preferredHeight: segH
                Layout.maximumHeight: segH
                implicitHeight: segH
                radius: Math.round(height / 2)
                color: Theme.hubTabTrackBg
                border.width: Theme.borderWidth
                border.color: Theme.hubDivider

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: rightSegTrack.segPad
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                    // Pestaña Notificaciones
                    Rectangle {
                        id: notifTab
                        readonly property bool active: root.activeSection === "notifications"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 0
                        radius: Math.round(height / 2)
                        color: notifTab.active
                            ? Theme.surfaceAccent
                            : (notifTabMouse.containsMouse ? Theme.hubRowHoverBg : Theme.transparent)

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                            Text {
                                text: "Notificaciones"
                                renderType: Text.NativeRendering
                                color: notifTab.active
                                    ? Theme.textInverse
                                    : (notifTabMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: notifTab.active ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                visible: NotificationService.history.length > 0
                                Layout.fillHeight: false
                                Layout.preferredHeight: Math.round(16 * Config.uiScale)
                                Layout.preferredWidth: Math.max(
                                    Math.round(16 * Config.uiScale),
                                    Math.round(notifCountText.implicitWidth + Math.round(8 * Config.uiScale))
                                )
                                implicitHeight: Math.round(16 * Config.uiScale)
                                implicitWidth: Layout.preferredWidth
                                radius: Math.round(height / 2)
                                color: notifTab.active ? Theme.accentHoverOverlay : Theme.glassCardHoverBackground

                                Text {
                                    id: notifCountText
                                    anchors.centerIn: parent
                                    text: String(NotificationService.history.length)
                                    renderType: Text.NativeRendering
                                    color: notifTab.active ? Theme.textInverse : Theme.textSecondary
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        MouseArea {
                            id: notifTabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setSection("notifications")
                        }
                    }

                    // Pestaña Eventos
                    Rectangle {
                        id: evTab
                        readonly property bool active: root.activeSection === "events"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 0
                        radius: Math.round(height / 2)
                        color: evTab.active
                            ? Theme.surfaceAccent
                            : (evTabMouse.containsMouse ? Theme.hubRowHoverBg : Theme.transparent)

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                            Text {
                                text: "Eventos"
                                renderType: Text.NativeRendering
                                color: evTab.active
                                    ? Theme.textInverse
                                    : (evTabMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: evTab.active ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                visible: Config.enableCalendarEvents && root.displayedEvents.length > 0
                                Layout.fillHeight: false
                                Layout.preferredHeight: Math.round(16 * Config.uiScale)
                                Layout.preferredWidth: Math.max(
                                    Math.round(16 * Config.uiScale),
                                    Math.round(evCountText.implicitWidth + Math.round(8 * Config.uiScale))
                                )
                                implicitHeight: Math.round(16 * Config.uiScale)
                                implicitWidth: Layout.preferredWidth
                                radius: Math.round(height / 2)
                                color: evTab.active ? Theme.accentHoverOverlay : Theme.glassCardHoverBackground

                                Text {
                                    id: evCountText
                                    anchors.centerIn: parent
                                    text: String(root.displayedEvents.length)
                                    renderType: Text.NativeRendering
                                    color: evTab.active ? Theme.textInverse : Theme.textSecondary
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        MouseArea {
                            id: evTabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setSection("events")
                        }
                    }
                }
            }

            // 3) Contenedor interior elevado con lista scrolleable de Notificaciones o Eventos
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                Layout.minimumHeight: 0
                radius: Theme.radiusMd
                color: Theme.glassCardBackground
                border.width: Theme.borderWidth
                border.color: Theme.glassBorderSubtle
                clip: true

                // --- Vista Notificaciones ---
                ColumnLayout {
                    visible: root.activeSection === "notifications"
                    anchors.fill: parent
                    anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    // Aviso discreto si otro daemon tomó org.freedesktop.Notifications
                    Rectangle {
                        visible: Config.enableNotifications
                            && !NotificationService.daemonActive
                            && NotificationService.conflictOwner.length > 0
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: Math.round(conflictRow.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                        Layout.maximumHeight: Math.round(76 * Config.uiScale)
                        radius: Theme.radiusSm
                        color: Theme.dangerSurface
                        border.width: Theme.borderWidth
                        border.color: Theme.dangerBorder

                        RowLayout {
                            id: conflictRow
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                wrapMode: Text.Wrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                                text: `Bus en uso por ${NotificationService.conflictOwner}. Cedé las notificaciones desde Plasma.`
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            }

                            Rectangle {
                                readonly property int rBtnS: Math.round(24 * Config.uiScale)
                                Layout.fillHeight: false
                                Layout.preferredWidth: rBtnS
                                Layout.preferredHeight: rBtnS
                                Layout.maximumHeight: rBtnS
                                implicitWidth: rBtnS
                                implicitHeight: rBtnS
                                radius: Theme.radiusSm
                                color: retryMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground

                                IconGlyph {
                                    anchors.centerIn: parent
                                    name: "refresh"
                                    size: Math.round(11 * Config.uiScale)
                                    strokeColor: Theme.textPrimary
                                }

                                MouseArea {
                                    id: retryMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: NotificationService.refreshDaemonStatus()
                                }
                            }
                        }
                    }

                    ListView {
                        id: historyList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: 0
                        clip: true
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)
                        boundsBehavior: Flickable.StopAtBounds
                        model: Config.enableNotifications ? NotificationService.history : []

                        delegate: Rectangle {
                            id: histRow
                            required property var modelData
                            readonly property bool isCritical: histRow.modelData.urgency === "critical"
                            readonly property bool hasActions: Array.isArray(histRow.modelData.actions) && histRow.modelData.actions.length > 0

                            width: historyList.width
                            height: Math.round(rowCol.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                            radius: Theme.radiusSm
                            color: rowHover.hovered ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground
                            border.width: Theme.borderWidth
                            border.color: histRow.isCritical
                                ? Theme.dangerBorder
                                : (rowHover.hovered ? Theme.glassBorderStrong : Theme.glassBorderSubtle)
                            clip: true

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            Behavior on border.color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            HoverHandler {
                                id: rowHover
                            }

                            // Clic en la tarjeta para activar la notificación y cerrar el Hub
                            MouseArea {
                                anchors.fill: parent
                                z: 0
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    NotificationService.activateNotification(histRow.modelData.entryId);
                                    root.closeRequested();
                                }
                            }

                            ColumnLayout {
                                id: rowCol
                                z: 1
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.minimumWidth: 0
                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                    Item {
                                        Layout.alignment: Qt.AlignTop
                                        Layout.preferredWidth: Math.round((Theme.notifIconSize - 4) * Config.uiScale)
                                        Layout.preferredHeight: Math.round((Theme.notifIconSize - 4) * Config.uiScale)
                                        implicitWidth: Math.round((Theme.notifIconSize - 4) * Config.uiScale)
                                        implicitHeight: Math.round((Theme.notifIconSize - 4) * Config.uiScale)

                                        IconImage {
                                            anchors.fill: parent
                                            visible: histRow.modelData.iconSource.length > 0
                                            source: histRow.modelData.iconSource
                                            asynchronous: true
                                            mipmap: true
                                            backer.cache: true
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            visible: histRow.modelData.iconSource.length === 0
                                            radius: Theme.radiusSm
                                            color: histRow.isCritical ? Theme.dangerSurface : Theme.surface
                                            border.width: Theme.borderWidth
                                            border.color: histRow.isCritical ? Theme.dangerBorder : Theme.glassBorderSubtle

                                            Text {
                                                anchors.centerIn: parent
                                                text: histRow.modelData.initial || "N"
                                                renderType: Text.NativeRendering
                                                color: histRow.isCritical ? Theme.danger : Theme.textSecondary
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                font.weight: Font.DemiBold
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: Math.round(2 * Config.uiScale)

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: false
                                            Layout.minimumWidth: 0
                                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                            Text {
                                                Layout.fillWidth: true
                                                Layout.minimumWidth: 0
                                                text: histRow.modelData.appName
                                                renderType: Text.NativeRendering
                                                color: histRow.isCritical ? Theme.danger : Theme.textMuted
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                text: histRow.modelData.timeText
                                                renderType: Text.NativeRendering
                                                color: Theme.textMuted
                                                font.family: Theme.monoFamily
                                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            }

                                            Rectangle {
                                                readonly property int delS: Math.round(18 * Config.uiScale)
                                                z: 10
                                                Layout.preferredWidth: delS
                                                Layout.preferredHeight: delS
                                                Layout.maximumHeight: delS
                                                Layout.fillHeight: false
                                                implicitWidth: delS
                                                implicitHeight: delS
                                                radius: Theme.radiusSm
                                                opacity: (rowHover.hovered || delItemMouse.containsMouse) ? 1.0 : 0.0
                                                color: delItemMouse.containsMouse ? Theme.glassCardActiveBackground : Theme.transparent

                                                IconGlyph {
                                                    anchors.centerIn: parent
                                                    name: "close"
                                                    size: Math.round(9 * Config.uiScale)
                                                    strokeColor: delItemMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                                                }

                                                MouseArea {
                                                    id: delItemMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: NotificationService.removeHistoryItem(histRow.modelData.entryId)
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            text: histRow.modelData.summary
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            visible: histRow.modelData.body.length > 0
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            text: histRow.modelData.body
                                            renderType: Text.NativeRendering
                                            color: Theme.textSecondary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            wrapMode: Text.Wrap
                                            elide: Text.ElideRight
                                            maximumLineCount: 2
                                        }
                                    }
                                }

                                // Botones de acción vivos (excluye "default")
                                Flow {
                                    visible: histRow.hasActions
                                    Layout.fillWidth: true
                                    Layout.fillHeight: false
                                    Layout.minimumWidth: 0
                                    spacing: Math.round(Theme.spacingXs * Config.uiScale)
                                    clip: true

                                    Repeater {
                                        model: histRow.modelData.actions

                                        Rectangle {
                                            id: histActionBtn
                                            required property var modelData
                                            readonly property int actionH: Math.round(Theme.notifActionHeight * Config.uiScale)
                                            height: actionH
                                            width: Math.min(
                                                Math.round(rowCol.width),
                                                Math.round(histActionLabel.implicitWidth + Math.round(16 * Config.uiScale))
                                            )
                                            implicitHeight: actionH
                                            implicitWidth: width
                                            radius: Theme.radiusSm
                                            color: histActionMouse.containsMouse ? Theme.glassCardActiveBackground : Theme.glassCardBackground
                                            border.width: Theme.borderWidth
                                            border.color: histActionMouse.containsMouse ? Theme.accentBorder : Theme.glassBorderSubtle
                                            clip: true

                                            Behavior on color {
                                                ColorAnimation { duration: Theme.animFast }
                                            }

                                            Text {
                                                id: histActionLabel
                                                anchors.centerIn: parent
                                                width: Math.min(implicitWidth, Math.max(0, parent.width - Math.round(10 * Config.uiScale)))
                                                horizontalAlignment: Text.AlignHCenter
                                                text: histActionBtn.modelData.text
                                                renderType: Text.NativeRendering
                                                color: histActionMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                font.weight: Font.Medium
                                                elide: Text.ElideRight
                                            }

                                            MouseArea {
                                                id: histActionMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: NotificationService.invokeAction(
                                                    histRow.modelData.entryId,
                                                    histActionBtn.modelData.identifier
                                                )
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Estado vacío limpio centrado
                        ColumnLayout {
                            anchors.centerIn: parent
                            visible: !Config.enableNotifications || NotificationService.history.length === 0
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: Math.round(48 * Config.uiScale)
                                Layout.preferredHeight: Math.round(48 * Config.uiScale)
                                implicitWidth: Math.round(48 * Config.uiScale)
                                implicitHeight: Math.round(48 * Config.uiScale)
                                radius: Math.round(height / 2)
                                color: Theme.hubEmptyPlateBg
                                border.width: Theme.borderWidth
                                border.color: Theme.hubDivider

                                IconGlyph {
                                    anchors.centerIn: parent
                                    name: Config.doNotDisturb ? "bell_off" : "bell"
                                    size: Math.round(Theme.hubEmptyIconSize * Config.uiScale - 4 * Config.uiScale)
                                    strokeColor: Theme.textMuted
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: !Config.enableNotifications
                                    ? "Notificaciones desactivadas"
                                    : (Config.doNotDisturb ? "No molestar activo" : "Sin notificaciones")
                                renderType: Text.NativeRendering
                                color: Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: Font.Medium
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: !Config.enableNotifications
                                    ? "Habilitalas en Configuración"
                                    : "Todo al día por aquí"
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            }
                        }
                    }
                }

                // --- Vista Eventos iCal ---
                ColumnLayout {
                    visible: root.activeSection === "events"
                    anchors.fill: parent
                    anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    // Cabecera compacta de eventos
                    RowLayout {
                        readonly property int hdrH: Math.round(Theme.hubListHeaderHeight * Config.uiScale)
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.minimumWidth: 0
                        Layout.preferredHeight: hdrH
                        Layout.maximumHeight: hdrH
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        Text {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: {
                                if (!Config.enableCalendarEvents)
                                    return "Eventos desactivados";
                                if (!CalendarEventsService.hasUrl)
                                    return "Calendario iCal";
                                if (!root.showingFallbackUpcoming) {
                                    const selKey = CalendarEventsService.dateKey(
                                        root.selectedYear,
                                        root.selectedMonth,
                                        root.selectedDay
                                    );
                                    return "Eventos · " + CalendarEventsService.formatShortDate(selKey);
                                }
                                return "Próximos eventos";
                            }
                            renderType: Text.NativeRendering
                            color: Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            visible: Config.enableCalendarEvents && CalendarEventsService.hasUrl
                            readonly property int refS: Math.round(24 * Config.uiScale)
                            Layout.fillHeight: false
                            Layout.preferredWidth: refS
                            Layout.preferredHeight: refS
                            Layout.maximumHeight: refS
                            implicitWidth: refS
                            implicitHeight: refS
                            radius: Theme.radiusSm
                            color: evRefreshMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent
                            opacity: CalendarEventsService.loading ? Theme.mutedOpacity : 1.0

                            IconGlyph {
                                anchors.centerIn: parent
                                name: "refresh"
                                size: Math.round(12 * Config.uiScale)
                                strokeColor: evRefreshMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                            }

                            MouseArea {
                                id: evRefreshMouse
                                anchors.fill: parent
                                enabled: !CalendarEventsService.loading
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: CalendarEventsService.refresh()
                            }
                        }
                    }

                    Text {
                        visible: Config.enableCalendarEvents && CalendarEventsService.hasUrl && CalendarEventsService.error
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        text: CalendarEventsService.errorMessage.length > 0
                            ? CalendarEventsService.errorMessage
                            : "No se pudo actualizar el feed iCal"
                        renderType: Text.NativeRendering
                        color: Theme.danger
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        elide: Text.ElideRight
                    }

                    ListView {
                        id: eventsList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: 0
                        clip: true
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)
                        boundsBehavior: Flickable.StopAtBounds
                        model: (Config.enableCalendarEvents && CalendarEventsService.hasUrl)
                            ? root.displayedEvents
                            : []

                        delegate: Rectangle {
                            id: evRow
                            required property var modelData
                            width: eventsList.width
                            height: Math.round(evRowLayout.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                            radius: Theme.radiusSm
                            color: Theme.glassOverlayBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            RowLayout {
                                id: evRowLayout
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                Rectangle {
                                    Layout.fillHeight: false
                                    Layout.preferredWidth: Math.round(Theme.hubEventDotSize * Config.uiScale + 2 * Config.uiScale)
                                    Layout.preferredHeight: Math.round(Theme.hubEventDotSize * Config.uiScale + 2 * Config.uiScale)
                                    radius: Math.round(height / 2)
                                    color: Theme.surfaceAccent
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: Math.round(2 * Config.uiScale)

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: evRow.modelData.summary
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: root.showingFallbackUpcoming
                                            ? (CalendarEventsService.formatShortDate(evRow.modelData.dateKey)
                                                + (evRow.modelData.allDay ? " · Todo el día" : " · " + evRow.modelData.timeText))
                                            : evRow.modelData.timeText
                                        renderType: Text.NativeRendering
                                        color: Theme.textMuted
                                        font.family: Theme.monoFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }

                        // Estado vacío de eventos
                        ColumnLayout {
                            anchors.centerIn: parent
                            visible: !Config.enableCalendarEvents
                                || !CalendarEventsService.hasUrl
                                || root.displayedEvents.length === 0
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: Math.round(48 * Config.uiScale)
                                Layout.preferredHeight: Math.round(48 * Config.uiScale)
                                implicitWidth: Math.round(48 * Config.uiScale)
                                implicitHeight: Math.round(48 * Config.uiScale)
                                radius: Math.round(height / 2)
                                color: Theme.hubEmptyPlateBg
                                border.width: Theme.borderWidth
                                border.color: Theme.hubDivider

                                IconGlyph {
                                    anchors.centerIn: parent
                                    name: "calendar"
                                    size: Math.round(Theme.hubEmptyIconSize * Config.uiScale - 4 * Config.uiScale)
                                    strokeColor: Theme.textMuted
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: {
                                    if (!Config.enableCalendarEvents)
                                        return "Eventos desactivados";
                                    if (!CalendarEventsService.hasUrl)
                                        return "Sin feed iCal configurado";
                                    return CalendarEventsService.loading
                                        ? "Cargando eventos..."
                                        : "Sin eventos próximos";
                                }
                                renderType: Text.NativeRendering
                                color: Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: Font.Medium
                            }

                            Rectangle {
                                visible: Config.enableCalendarEvents && !CalendarEventsService.hasUrl && Config.enableSettings
                                readonly property int cfgH: Math.round(28 * Config.uiScale)
                                Layout.alignment: Qt.AlignHCenter
                                Layout.fillHeight: false
                                Layout.preferredHeight: cfgH
                                Layout.maximumHeight: cfgH
                                Layout.preferredWidth: Math.round(cfgEvText.implicitWidth + Math.round(20 * Config.uiScale))
                                implicitHeight: cfgH
                                implicitWidth: Layout.preferredWidth
                                radius: Math.round(height / 2)
                                color: cfgEvMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.hubAccentPillBg
                                border.width: Theme.borderWidth
                                border.color: Theme.hubAccentPillBorder

                                Text {
                                    id: cfgEvText
                                    anchors.centerIn: parent
                                    text: "Configurar .ics"
                                    renderType: Text.NativeRendering
                                    color: Theme.surfaceAccent
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    id: cfgEvMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.closeRequested();
                                        root.settingsRequested();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 4) Fila fija inferior de 2 píldoras discretas: No molestar | Limpiar
            RowLayout {
                readonly property int footH: Math.round(Theme.hubFooterHeight * Config.uiScale)
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumWidth: 0
                Layout.preferredHeight: footH
                Layout.maximumHeight: footH
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    radius: Math.round(height / 2)
                    color: Config.doNotDisturb
                        ? Theme.surfaceAccent
                        : (dndMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground)
                    border.width: Theme.borderWidth
                    border.color: Config.doNotDisturb ? Theme.surfaceAccent : Theme.glassBorderSubtle

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        IconGlyph {
                            name: Config.doNotDisturb ? "bell_off" : "bell"
                            size: Math.round(12 * Config.uiScale)
                            strokeColor: Config.doNotDisturb ? Theme.textInverse : Theme.textSecondary
                        }

                        Text {
                            text: "No molestar"
                            renderType: Text.NativeRendering
                            color: Config.doNotDisturb ? Theme.textInverse : Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Config.doNotDisturb ? Font.DemiBold : Font.Medium
                        }
                    }

                    MouseArea {
                        id: dndMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Config.toggleDoNotDisturb()
                    }
                }

                Rectangle {
                    id: clearBtn
                    readonly property bool canClear: NotificationService.history.length > 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    radius: Math.round(height / 2)
                    opacity: canClear ? 1.0 : Theme.mutedOpacity
                    color: (canClear && clearMouse.containsMouse) ? Theme.dangerSurface : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: (canClear && clearMouse.containsMouse) ? Theme.dangerBorder : Theme.glassBorderSubtle

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        IconGlyph {
                            name: "trash"
                            size: Math.round(12 * Config.uiScale)
                            strokeColor: (clearBtn.canClear && clearMouse.containsMouse) ? Theme.danger : Theme.textSecondary
                        }

                        Text {
                            text: "Limpiar"
                            renderType: Text.NativeRendering
                            color: (clearBtn.canClear && clearMouse.containsMouse) ? Theme.danger : Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        enabled: clearBtn.canClear
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: NotificationService.clearHistory()
                    }
                }
            }
        }
    }
}
