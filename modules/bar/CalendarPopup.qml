import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../../config"
import "../../services"
import "../../theme"

PanelWindow {
    id: root

    property var barWindow: null
    property Item anchorItem: null
    property bool open: false
    // "calendar" | "notifications" (para enfocar sutilmente la columna al abrir desde la campana)
    property string focusSection: "calendar"

    property int viewYear: TimeService.currentYear
    property int viewMonth: TimeService.currentMonth
    property int selectedYear: TimeService.currentYear
    property int selectedMonth: TimeService.currentMonth
    property int selectedDay: TimeService.currentDay
    property var daysModel: TimeService.calendarDays(viewYear, viewMonth)
    property real cardX: 0
    property real openProgress: root.open ? 1.0 : 0.0

    Behavior on openProgress {
        NumberAnimation {
            duration: root.open ? Theme.animNormal : Theme.animFast
            easing.type: Easing.OutCubic
        }
    }

    readonly property bool isBottom: Config.barPosition === "bottom"
    readonly property bool showNotifColumn: Config.enableNotifications
    readonly property int pad: Math.round(Theme.popupPadding * Config.uiScale)
    readonly property int leftColWidth: Math.round(Theme.hubLeftColumnWidth * Config.uiScale)
    readonly property int cardWidth: root.showNotifColumn
        ? Math.min(Math.round(Theme.hubWidth * Config.uiScale), Math.max(Math.round(320 * Config.uiScale), root.width - root.edgePad * 2))
        : (root.leftColWidth + root.pad * 2)
    readonly property int edgePad: Math.round(Theme.barMarginHorizontal * Config.uiScale)
    readonly property int cardGap: Math.round(Theme.popupGap * Config.uiScale)
    readonly property int maxCardHeight: Math.min(
        Math.round(Theme.hubMaxHeight * Config.uiScale),
        Math.max(Math.round(280 * Config.uiScale), root.height - root.cardGap - root.edgePad)
    )
    readonly property bool isViewingCurrentMonth: (
        root.viewYear === TimeService.currentYear &&
        root.viewMonth === TimeService.currentMonth
    )
    readonly property bool isSelectedToday: (
        root.selectedYear === TimeService.currentYear &&
        root.selectedMonth === TimeService.currentMonth &&
        root.selectedDay === TimeService.currentDay
    )

    // Dependencia explícita sobre CalendarEventsService.revision para recalcular al actualizar .ics
    readonly property var monthEventKeys: {
        const _rev = CalendarEventsService.revision;
        if (!Config.enableCalendarEvents || !CalendarEventsService.hasUrl)
            return ({});
        return CalendarEventsService.eventDateKeysForMonth(root.viewYear, root.viewMonth);
    }

    readonly property var selectedDayEvents: {
        const _rev = CalendarEventsService.revision;
        if (!Config.enableCalendarEvents || !CalendarEventsService.hasUrl)
            return [];
        return CalendarEventsService.eventsForDate(root.selectedYear, root.selectedMonth, root.selectedDay);
    }

    readonly property bool showingFallbackUpcoming: root.selectedDayEvents.length === 0
    readonly property var displayedEvents: {
        const _rev = CalendarEventsService.revision;
        if (!Config.enableCalendarEvents || !CalendarEventsService.hasUrl)
            return [];
        if (root.selectedDayEvents.length > 0)
            return root.selectedDayEvents;
        return CalendarEventsService.upcomingEvents(
            TimeService.currentYear,
            TimeService.currentMonth,
            TimeService.currentDay,
            5
        );
    }

    signal closeRequested()
    signal settingsRequested()

    readonly property var effectiveScreen: root.barWindow ? root.barWindow.screen : null

    screen: root.effectiveScreen
    visible: root.effectiveScreen !== null && (root.open || root.openProgress > 0.001)
    color: Theme.transparent
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    margins {
        top: root.isBottom ? 0 : (root.barWindow ? root.barWindow.popupEdgeOffset : 0)
        bottom: root.isBottom ? (root.barWindow ? root.barWindow.popupEdgeOffset : 0) : 0
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mi-shell-calendar"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onEffectiveScreenChanged: {
        if (!root.effectiveScreen && root.open)
            root.closeRequested();
    }

    onOpenChanged: {
        if (root.open) {
            root.viewYear = TimeService.currentYear;
            root.viewMonth = TimeService.currentMonth;
            root.selectedYear = TimeService.currentYear;
            root.selectedMonth = TimeService.currentMonth;
            root.selectedDay = TimeService.currentDay;
            if (Config.enableNotifications) {
                NotificationService.openHistory();
                NotificationService.refreshDaemonStatus();
            }
            Qt.callLater(function() {
                root.updateCardPosition();
                card.forceActiveFocus();
            });
        } else {
            if (NotificationService.historyOpen)
                NotificationService.closeHistory();
        }
    }

    onWidthChanged: {
        if (root.open)
            root.updateCardPosition();
    }

    onShowNotifColumnChanged: {
        if (root.open)
            root.updateCardPosition();
    }

    function updateCardPosition() {
        if (!root.barWindow || !root.barWindow.contentItem || !root.anchorItem || root.width <= 0)
            return;
        const pos = root.anchorItem.mapToItem(root.barWindow.contentItem, 0, 0);
        const rawX = pos.x + (root.anchorItem.width - root.cardWidth) / 2;
        const maxX = Math.max(root.edgePad, root.width - root.cardWidth - root.edgePad);
        root.cardX = Math.max(root.edgePad, Math.min(maxX, Math.round(rawX)));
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

    // Capa invisible para cerrar al hacer clic afuera del Hub
    MouseArea {
        id: clickAwayArea
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.closeRequested()
    }

    Rectangle {
        id: card
        x: Math.round(root.cardX)
        y: Math.round(root.isBottom
            ? Math.max(root.edgePad, root.height - height - root.cardGap)
            : root.cardGap)
        width: root.cardWidth
        height: Math.round(Math.min(
            Math.max(
                leftCol.implicitHeight + root.pad * 2,
                root.showNotifColumn ? (Math.round(Theme.hubNotifMinHeight * Config.uiScale) + root.pad * 2) : 0
            ),
            root.maxCardHeight
        ))
        radius: Theme.radiusLg
        color: Theme.glassSurface
        border.width: Theme.borderWidth
        border.color: Theme.glassBorderStrong
        focus: true
        clip: true
        opacity: root.openProgress
        scale: Theme.animationsEnabled ? (0.97 + 0.03 * root.openProgress) : 1.0
        transform: Translate {
            y: Theme.animationsEnabled
                ? Math.round((1.0 - root.openProgress) * (root.isBottom ? 1 : -1) * Theme.animSlideOffset * Config.uiScale)
                : 0
        }

        Keys.onEscapePressed: root.closeRequested()

        // Evita que los clics dentro de la tarjeta cierren el popup
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        // Brillo interior superior sutil para acabado cristalino
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: Theme.borderWidth
            anchors.left: parent.left
            anchors.leftMargin: parent.radius
            anchors.right: parent.right
            anchors.rightMargin: parent.radius
            height: Theme.borderWidth
            color: Theme.glassInnerHighlight
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: root.pad
            spacing: Math.round(Theme.spacingLg * Config.uiScale)

            // =================================================================
            // COLUMNA IZQUIERDA: Reloj + Calendario + Clima + Eventos iCal
            // =================================================================
            Flickable {
                id: leftFlick
                Layout.preferredWidth: root.leftColWidth
                Layout.fillWidth: !root.showNotifColumn
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: leftCol.implicitHeight
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: leftCol
                    width: leftFlick.width
                    spacing: Math.round(Theme.spacingMd * Config.uiScale)

                    // Cabecera de fecha actual
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: TimeService.timeText
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.monoFamily
                                font.pixelSize: Math.round((Theme.fontSizeTitle + 5) * Config.uiScale)
                                font.weight: Font.DemiBold
                            }

                            Text {
                                text: TimeService.dateLongText
                                renderType: Text.NativeRendering
                                color: Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        // Botón cerrar aquí solo cuando la columna de notificaciones está deshabilitada
                        Rectangle {
                            visible: !root.showNotifColumn
                            implicitWidth: Math.round(24 * Config.uiScale)
                            implicitHeight: Math.round(24 * Config.uiScale)
                            radius: Theme.radiusSm
                            color: soloCloseMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent
                            Layout.alignment: Qt.AlignTop

                            IconGlyph {
                                anchors.centerIn: parent
                                name: "close"
                                size: Math.round(11 * Config.uiScale)
                                strokeColor: soloCloseMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                            }

                            MouseArea {
                                id: soloCloseMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.closeRequested()
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Theme.borderWidth
                        color: Theme.divider
                    }

                    // Navegación del mes
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        Text {
                            Layout.fillWidth: true
                            text: TimeService.monthLabel(root.viewYear, root.viewMonth)
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                            font.weight: Font.DemiBold
                        }

                        Rectangle {
                            visible: !root.isViewingCurrentMonth || !root.isSelectedToday
                            implicitWidth: Math.round(todayLabel.implicitWidth + Math.round(12 * Config.uiScale))
                            implicitHeight: Math.round(24 * Config.uiScale)
                            radius: Theme.radiusSm
                            color: todayMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            Text {
                                id: todayLabel
                                anchors.centerIn: parent
                                text: "Hoy"
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            }

                            MouseArea {
                                id: todayMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.goToday()
                            }
                        }

                        Rectangle {
                            implicitWidth: Math.round(24 * Config.uiScale)
                            implicitHeight: Math.round(24 * Config.uiScale)
                            radius: Theme.radiusSm
                            color: prevMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            IconGlyph {
                                anchors.centerIn: parent
                                name: "chevron_left"
                                size: Math.round(12 * Config.uiScale)
                                strokeColor: Theme.textPrimary
                            }

                            MouseArea {
                                id: prevMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.prevMonth()
                            }
                        }

                        Rectangle {
                            implicitWidth: Math.round(24 * Config.uiScale)
                            implicitHeight: Math.round(24 * Config.uiScale)
                            radius: Theme.radiusSm
                            color: nextMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                            border.width: Theme.borderWidth
                            border.color: Theme.glassBorderSubtle

                            IconGlyph {
                                anchors.centerIn: parent
                                name: "chevron_right"
                                size: Math.round(12 * Config.uiScale)
                                strokeColor: Theme.textPrimary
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

                    // Encabezado de días de la semana
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 7
                        columnSpacing: Math.round(Theme.spacingXs * Config.uiScale)

                        Repeater {
                            model: TimeService.weekdayHeaders

                            Text {
                                required property string modelData
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                font.weight: Font.Medium
                            }
                        }
                    }

                    // Grilla de días interactiva (6 filas x 7 columnas) con punto sutil de eventos
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 7
                        rowSpacing: Math.round(Theme.spacingXs * Config.uiScale)
                        columnSpacing: Math.round(Theme.spacingXs * Config.uiScale)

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
                                implicitHeight: Math.round(30 * Config.uiScale)
                                radius: Theme.radiusSm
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

                                Text {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: dayCell.hasEvent ? Math.round(-2 * Config.uiScale) : 0
                                    text: String(dayCell.modelData.day)
                                    renderType: Text.NativeRendering
                                    color: {
                                        if (dayCell.modelData.isToday)
                                            return Theme.textInverse;
                                        if (dayCell.modelData.isCurrentMonth)
                                            return Theme.textPrimary;
                                        return Theme.textMuted;
                                    }
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: (dayCell.modelData.isToday || dayCell.isSelected) ? Font.Bold : Font.Normal
                                }

                                // Punto sutil de color de acento en los días con eventos iCal
                                Rectangle {
                                    visible: dayCell.hasEvent
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: Math.round(3 * Config.uiScale)
                                    width: Math.round(Theme.hubEventDotSize * Config.uiScale)
                                    height: Math.round(Theme.hubEventDotSize * Config.uiScale)
                                    radius: Theme.radiusPill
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

                    // Franja compacta de clima (Open-Meteo, Fase 9)
                    Rectangle {
                        visible: Config.enableWeather
                        Layout.fillWidth: true
                        implicitHeight: Math.round(weatherRow.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                        radius: Theme.radiusMd
                        color: Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: Theme.glassBorderSubtle

                        RowLayout {
                            id: weatherRow
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            anchors.topMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            anchors.bottomMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            IconGlyph {
                                Layout.alignment: Qt.AlignVCenter
                                name: WeatherService.hasData ? WeatherService.iconName : "weather_cloud"
                                size: Math.round(Theme.weatherIconSize * Config.uiScale)
                                strokeColor: WeatherService.hasData ? Theme.textPrimary : Theme.textMuted
                            }

                            Text {
                                visible: WeatherService.hasData
                                Layout.alignment: Qt.AlignVCenter
                                text: Math.round(WeatherService.temperature) + "°"
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.monoFamily
                                font.pixelSize: Math.round((Theme.fontSizeTitle + 3) * Config.uiScale)
                                font.weight: Font.DemiBold
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: {
                                        if (WeatherService.hasData)
                                            return Config.weatherCity + " · " + WeatherService.description;
                                        if (WeatherService.loading)
                                            return "Actualizando " + Config.weatherCity + "...";
                                        if (WeatherService.error)
                                            return "Clima no disponible";
                                        return Config.weatherCity;
                                    }
                                    renderType: Text.NativeRendering
                                    color: WeatherService.hasData ? Theme.textPrimary : Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: {
                                        if (WeatherService.hasData) {
                                            return "Máx " + Math.round(WeatherService.tempMax) + "°"
                                                + " · Mín " + Math.round(WeatherService.tempMin) + "°"
                                                + " · ST " + Math.round(WeatherService.apparentTemperature) + "°";
                                        }
                                        if (WeatherService.error)
                                            return "Sin conexión con Open-Meteo";
                                        return "Esperando datos meteorológicos";
                                    }
                                    renderType: Text.NativeRendering
                                    color: Theme.textMuted
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: Math.round(Theme.weatherRefreshButtonSize * Config.uiScale)
                                implicitHeight: Math.round(Theme.weatherRefreshButtonSize * Config.uiScale)
                                radius: Theme.radiusSm
                                color: weatherRefreshMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent
                                opacity: WeatherService.loading ? Theme.mutedOpacity : 1.0

                                IconGlyph {
                                    anchors.centerIn: parent
                                    name: "refresh"
                                    size: Math.round(12 * Config.uiScale)
                                    strokeColor: weatherRefreshMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                                }

                                MouseArea {
                                    id: weatherRefreshMouse
                                    anchors.fill: parent
                                    enabled: !WeatherService.loading
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: WeatherService.refresh()
                                }
                            }
                        }
                    }

                    // Bloque compacto de Eventos iCal (Fase 11A)
                    Rectangle {
                        visible: Config.enableCalendarEvents
                        Layout.fillWidth: true
                        implicitHeight: Math.round(eventsCol.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                        radius: Theme.radiusMd
                        color: Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: Theme.glassBorderSubtle

                        ColumnLayout {
                            id: eventsCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                IconGlyph {
                                    name: "calendar"
                                    size: Math.round(12 * Config.uiScale)
                                    strokeColor: Theme.textSecondary
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: {
                                        if (!CalendarEventsService.hasUrl)
                                            return "Eventos";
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
                                    color: Theme.textPrimary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    visible: CalendarEventsService.hasUrl
                                    implicitWidth: Math.round(20 * Config.uiScale)
                                    implicitHeight: Math.round(20 * Config.uiScale)
                                    radius: Theme.radiusSm
                                    color: eventsRefreshMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent
                                    opacity: CalendarEventsService.loading ? Theme.mutedOpacity : 1.0

                                    IconGlyph {
                                        anchors.centerIn: parent
                                        name: "refresh"
                                        size: Math.round(11 * Config.uiScale)
                                        strokeColor: eventsRefreshMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                                    }

                                    MouseArea {
                                        id: eventsRefreshMouse
                                        anchors.fill: parent
                                        enabled: !CalendarEventsService.loading
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: CalendarEventsService.refresh()
                                    }
                                }
                            }

                            // Aviso discreto si aún no se configuró la URL iCal
                            RowLayout {
                                visible: !CalendarEventsService.hasUrl
                                Layout.fillWidth: true
                                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                Text {
                                    Layout.fillWidth: true
                                    text: "Agregá una URL .ics en Configuración"
                                    renderType: Text.NativeRendering
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    implicitHeight: Math.round(20 * Config.uiScale)
                                    implicitWidth: Math.round(configEvLabel.implicitWidth + Math.round(10 * Config.uiScale))
                                    radius: Theme.radiusSm
                                    color: configEvMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground
                                    border.width: Theme.borderWidth
                                    border.color: Theme.glassBorderSubtle

                                    Text {
                                        id: configEvLabel
                                        anchors.centerIn: parent
                                        text: "Configurar"
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                    }

                                    MouseArea {
                                        id: configEvMouse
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

                            Text {
                                visible: CalendarEventsService.hasUrl && CalendarEventsService.error
                                Layout.fillWidth: true
                                text: CalendarEventsService.errorMessage.length > 0
                                    ? CalendarEventsService.errorMessage
                                    : "No se pudo actualizar el feed iCal"
                                renderType: Text.NativeRendering
                                color: Theme.danger
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: CalendarEventsService.hasUrl && !CalendarEventsService.error && root.displayedEvents.length === 0
                                Layout.fillWidth: true
                                text: CalendarEventsService.loading
                                    ? "Cargando eventos..."
                                    : "Sin eventos próximos"
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                            }

                            ListView {
                                id: eventsList
                                visible: CalendarEventsService.hasUrl && root.displayedEvents.length > 0
                                Layout.fillWidth: true
                                implicitHeight: Math.round(Math.min(
                                    contentHeight,
                                    Math.round(Theme.hubEventsMaxHeight * Config.uiScale)
                                ))
                                clip: true
                                spacing: Math.round(Theme.spacingXs * Config.uiScale)
                                boundsBehavior: Flickable.StopAtBounds
                                model: root.displayedEvents

                                delegate: Rectangle {
                                    id: evRow
                                    required property var modelData
                                    width: eventsList.width
                                    implicitHeight: Math.round(evRowLayout.implicitHeight + Math.round(Theme.spacingXs * Config.uiScale) * 2)
                                    radius: Theme.radiusSm
                                    color: Theme.glassOverlayBackground
                                    border.width: Theme.borderWidth
                                    border.color: Theme.glassBorderSubtle

                                    RowLayout {
                                        id: evRowLayout
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                        anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                        Rectangle {
                                            implicitWidth: Math.round(Theme.hubEventDotSize * Config.uiScale)
                                            implicitHeight: Math.round(Theme.hubEventDotSize * Config.uiScale)
                                            radius: Theme.radiusPill
                                            color: Theme.surfaceAccent
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: evRow.modelData.summary
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: root.showingFallbackUpcoming
                                                ? (CalendarEventsService.formatShortDate(evRow.modelData.dateKey)
                                                    + (evRow.modelData.allDay ? "" : " · " + evRow.modelData.timeText))
                                                : evRow.modelData.timeText
                                            renderType: Text.NativeRendering
                                            color: Theme.textMuted
                                            font.family: Theme.monoFamily
                                            font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Franja compacta de OBS Studio (control directo conectado o botón "Abrir OBS" si está cerrado)
                    Rectangle {
                        id: obsHubCard
                        visible: Config.enableObsControl
                        Layout.fillWidth: true
                        implicitHeight: Math.round(obsHubCol.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                        radius: Theme.radiusMd
                        color: ObsService.isActive
                            ? (ObsService.paused ? Theme.obsPausedSurface : Theme.obsRecordingSurface)
                            : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: ObsService.isActive
                            ? (ObsService.paused ? Theme.obsPausedBorder : Theme.obsRecordingBorder)
                            : (!ObsService.connected && ObsService.authError ? Theme.dangerBorder : Theme.glassBorderSubtle)

                        ColumnLayout {
                            id: obsHubCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            anchors.topMargin: Math.round(Theme.spacingSm * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            RowLayout {
                                id: obsHubRow
                                Layout.fillWidth: true
                                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                Rectangle {
                                    implicitWidth: Math.round(Theme.obsDotSize * Config.uiScale)
                                    implicitHeight: Math.round(Theme.obsDotSize * Config.uiScale)
                                    radius: Theme.radiusPill
                                    color: {
                                        if (!ObsService.connected)
                                            return ObsService.authError ? Theme.danger : Theme.textMuted;
                                        if (ObsService.paused)
                                            return Theme.obsPausedColor;
                                        return ObsService.recording ? Theme.obsRecordingColor : Theme.obsConnectedColor;
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    Text {
                                        Layout.fillWidth: true
                                        text: {
                                            if (!ObsService.connected)
                                                return "OBS Studio";
                                            if (ObsService.paused)
                                                return "OBS · En pausa";
                                            return ObsService.recording ? "OBS · Grabando" : "OBS Studio";
                                        }
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: {
                                            if (!ObsService.connected) {
                                                if (ObsService.authError)
                                                    return "Error de contraseña";
                                                return ObsService.launching ? "Iniciando OBS..." : "Cerrado";
                                            }
                                            return ObsService.isActive ? ObsService.elapsedText : "Listo para grabar";
                                        }
                                        renderType: Text.NativeRendering
                                        color: !ObsService.connected && ObsService.authError ? Theme.danger : Theme.textSecondary
                                        font.family: (ObsService.connected && ObsService.isActive) ? Theme.monoFamily : Theme.fontFamily
                                        font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                        elide: Text.ElideRight
                                    }
                                }

                                // Abrir OBS (solo cuando no está conectado)
                                Rectangle {
                                    visible: !ObsService.connected
                                    implicitHeight: Math.round(Theme.obsButtonHeight * Config.uiScale)
                                    implicitWidth: Math.round(obsOpenLabel.implicitWidth + Math.round(16 * Config.uiScale))
                                    radius: Theme.radiusSm
                                    opacity: ObsService.launching ? Theme.mutedOpacity : 1.0
                                    color: obsOpenMouse.pressed
                                        ? Theme.glassCardActiveBackground
                                        : ((obsOpenMouse.containsMouse && !ObsService.launching)
                                            ? Theme.glassCardHoverBackground
                                            : Theme.glassOverlayBackground)
                                    border.width: Theme.borderWidth
                                    border.color: (obsOpenMouse.containsMouse && !ObsService.launching)
                                        ? Theme.glassBorderStrong
                                        : Theme.glassBorderSubtle

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.animFast }
                                    }

                                    Text {
                                        id: obsOpenLabel
                                        anchors.centerIn: parent
                                        text: ObsService.launching ? "Abriendo..." : "Abrir OBS"
                                        renderType: Text.NativeRendering
                                        color: Theme.textPrimary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                        font.weight: Font.Medium
                                    }

                                    MouseArea {
                                        id: obsOpenMouse
                                        anchors.fill: parent
                                        z: 1
                                        enabled: !ObsService.launching
                                        hoverEnabled: enabled
                                        preventStealing: true
                                        acceptedButtons: Qt.LeftButton
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: ObsService.launchObs()
                                    }
                                }

                                // Iniciar grabación (solo cuando está conectado y no está grabando)
                                Rectangle {
                                    visible: ObsService.connected && !ObsService.isActive
                                    implicitHeight: Math.round(Theme.obsButtonHeight * Config.uiScale)
                                    implicitWidth: Math.round(obsRecRow.implicitWidth + Math.round(14 * Config.uiScale))
                                    radius: Theme.radiusSm
                                    opacity: ObsService.busy ? Theme.mutedOpacity : 1.0
                                    color: obsRecMouse.pressed
                                        ? Theme.obsRecordingSurface
                                        : (obsRecMouse.containsMouse ? Theme.obsRecordingSurface : Theme.glassOverlayBackground)
                                    border.width: Theme.borderWidth
                                    border.color: (obsRecMouse.pressed || obsRecMouse.containsMouse)
                                        ? Theme.obsRecordingBorder
                                        : Theme.glassBorderSubtle

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.animFast }
                                    }

                                    RowLayout {
                                        id: obsRecRow
                                        anchors.centerIn: parent
                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                        IconGlyph {
                                            name: "record"
                                            size: Math.round(10 * Config.uiScale)
                                            strokeColor: Theme.obsRecordingColor
                                        }

                                        Text {
                                            text: "Grabar"
                                            renderType: Text.NativeRendering
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            font.weight: Font.Medium
                                        }
                                    }

                                    MouseArea {
                                        id: obsRecMouse
                                        anchors.fill: parent
                                        z: 1
                                        enabled: !ObsService.busy
                                        hoverEnabled: true
                                        preventStealing: true
                                        acceptedButtons: Qt.LeftButton
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.BusyCursor
                                        onClicked: ObsService.toggleRecord()
                                    }
                                }

                                // Pausar / Reanudar (solo cuando está conectado y grabando o en pausa)
                                Rectangle {
                                    visible: ObsService.connected && ObsService.isActive
                                    implicitHeight: Math.round(Theme.obsButtonHeight * Config.uiScale)
                                    implicitWidth: Math.round(Theme.obsButtonHeight * Config.uiScale)
                                    radius: Theme.radiusSm
                                    opacity: ObsService.busy ? Theme.mutedOpacity : 1.0
                                    color: obsPauseMouse.pressed
                                        ? Theme.glassCardActiveBackground
                                        : (obsPauseMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground)
                                    border.width: Theme.borderWidth
                                    border.color: (obsPauseMouse.pressed || obsPauseMouse.containsMouse)
                                        ? Theme.glassBorderStrong
                                        : Theme.glassBorderSubtle

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.animFast }
                                    }

                                    IconGlyph {
                                        anchors.centerIn: parent
                                        name: ObsService.paused ? "obs_play" : "obs_pause"
                                        size: Math.round(11 * Config.uiScale)
                                        strokeColor: ObsService.paused ? Theme.obsConnectedColor : Theme.obsPausedColor
                                    }

                                    MouseArea {
                                        id: obsPauseMouse
                                        anchors.fill: parent
                                        z: 1
                                        enabled: !ObsService.busy
                                        hoverEnabled: true
                                        preventStealing: true
                                        acceptedButtons: Qt.LeftButton
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.BusyCursor
                                        onClicked: ObsService.togglePause()
                                    }
                                }

                                // Detener (nunca bloqueado por busy ni cancelado por Flickable/pérdida de foco)
                                Rectangle {
                                    visible: ObsService.connected && ObsService.isActive
                                    implicitHeight: Math.round(Theme.obsButtonHeight * Config.uiScale)
                                    implicitWidth: Math.round(Theme.obsButtonHeight * Config.uiScale)
                                    radius: Theme.radiusSm
                                    color: (obsStopMouse.pressed || obsStopMouse.containsMouse)
                                        ? Theme.dangerSurface
                                        : Theme.glassOverlayBackground
                                    border.width: Theme.borderWidth
                                    border.color: (obsStopMouse.pressed || obsStopMouse.containsMouse)
                                        ? Theme.dangerBorder
                                        : Theme.glassBorderSubtle

                                    Behavior on color {
                                        ColorAnimation { duration: Theme.animFast }
                                    }

                                    IconGlyph {
                                        anchors.centerIn: parent
                                        name: "obs_stop"
                                        size: Math.round(10 * Config.uiScale)
                                        strokeColor: (obsStopMouse.pressed || obsStopMouse.containsMouse) ? Theme.danger : Theme.textPrimary
                                    }

                                    MouseArea {
                                        id: obsStopMouse
                                        anchors.fill: parent
                                        z: 2
                                        enabled: ObsService.connected
                                        hoverEnabled: true
                                        preventStealing: true
                                        acceptedButtons: Qt.LeftButton
                                        cursorShape: Qt.PointingHandCursor
                                        onPressed: function(mouse) {
                                            mouse.accepted = true;
                                            ObsService.stopRecord();
                                        }
                                    }
                                }
                            }

                            // Aviso discreto si OBS rechazó el último comando (ej. pausa no soportada)
                            Rectangle {
                                visible: ObsService.connected && ObsService.lastError.length > 0
                                Layout.fillWidth: true
                                implicitHeight: Math.round(obsErrorText.implicitHeight + Math.round(Theme.spacingXs * Config.uiScale) * 2)
                                radius: Theme.radiusSm
                                color: Theme.dangerSurface
                                border.width: Theme.borderWidth
                                border.color: Theme.dangerBorder

                                Text {
                                    id: obsErrorText
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                    anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                    text: ObsService.lastError
                                    renderType: Text.NativeRendering
                                    color: Theme.danger
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }

            // Separador vertical entre columnas
            Rectangle {
                visible: root.showNotifColumn
                Layout.fillHeight: true
                implicitWidth: Theme.borderWidth
                color: Theme.divider
            }

            // =================================================================
            // COLUMNA DERECHA: Centro de Notificaciones integrado
            // =================================================================
            ColumnLayout {
                visible: root.showNotifColumn
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                // Cabecera
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    IconGlyph {
                        name: Config.doNotDisturb ? "bell_off" : "bell"
                        size: Math.round(Theme.iconSize * Config.uiScale)
                        strokeColor: Config.doNotDisturb
                            ? Theme.textMuted
                            : (root.focusSection === "notifications" ? Theme.surfaceAccent : Theme.textPrimary)
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Notificaciones"
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    // Toggle rápido de No molestar
                    Rectangle {
                        implicitHeight: Math.round(24 * Config.uiScale)
                        implicitWidth: Math.round(dndLabel.implicitWidth + Math.round(14 * Config.uiScale))
                        radius: Theme.radiusPill
                        color: Config.doNotDisturb ? Theme.surfaceAccent : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: Config.doNotDisturb ? Theme.surfaceAccent : Theme.glassBorderSubtle

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Text {
                            id: dndLabel
                            anchors.centerIn: parent
                            text: Config.doNotDisturb ? "No molestar" : "Silenciar"
                            renderType: Text.NativeRendering
                            color: Config.doNotDisturb ? Theme.textInverse : Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Config.toggleDoNotDisturb()
                        }
                    }

                    // Limpiar historial
                    Rectangle {
                        id: clearBtn
                        readonly property bool canClear: NotificationService.history.length > 0
                        implicitHeight: Math.round(24 * Config.uiScale)
                        implicitWidth: Math.round(clearRow.implicitWidth + Math.round(10 * Config.uiScale))
                        radius: Theme.radiusSm
                        opacity: clearBtn.canClear ? 1.0 : Theme.mutedOpacity
                        color: (clearBtn.canClear && clearMouse.containsMouse) ? Theme.dangerSurface : Theme.transparent
                        border.width: Theme.borderWidth
                        border.color: (clearBtn.canClear && clearMouse.containsMouse) ? Theme.dangerBorder : Theme.borderSubtle

                        RowLayout {
                            id: clearRow
                            anchors.centerIn: parent
                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                            IconGlyph {
                                name: "trash"
                                size: Math.round(11 * Config.uiScale)
                                strokeColor: (clearBtn.canClear && clearMouse.containsMouse) ? Theme.danger : Theme.textSecondary
                            }

                            Text {
                                text: "Limpiar"
                                renderType: Text.NativeRendering
                                color: (clearBtn.canClear && clearMouse.containsMouse) ? Theme.danger : Theme.textSecondary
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

                    // Cerrar Hub
                    Rectangle {
                        implicitWidth: Math.round(24 * Config.uiScale)
                        implicitHeight: Math.round(24 * Config.uiScale)
                        radius: Theme.radiusSm
                        color: closeMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent

                        IconGlyph {
                            anchors.centerIn: parent
                            name: "close"
                            size: Math.round(11 * Config.uiScale)
                            strokeColor: closeMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                        }

                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.closeRequested()
                        }
                    }
                }

                // Aviso discreto si el bus D-Bus está tomado por otro servicio (ej. plasmashell)
                Rectangle {
                    visible: !NotificationService.daemonActive && NotificationService.conflictOwner.length > 0
                    Layout.fillWidth: true
                    implicitHeight: Math.round(conflictRow.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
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
                            wrapMode: Text.Wrap
                            text: `Bus en uso por ${NotificationService.conflictOwner}. Cedé las notificaciones desde Plasma para recibirlas aquí.`
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        }

                        Rectangle {
                            implicitWidth: Math.round(24 * Config.uiScale)
                            implicitHeight: Math.round(24 * Config.uiScale)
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

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Theme.borderWidth
                    color: root.focusSection === "notifications" ? Theme.accentBorder : Theme.divider
                }

                // Lista de historial o estado vacío
                ListView {
                    id: historyList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)
                    boundsBehavior: Flickable.StopAtBounds
                    model: NotificationService.history

                    delegate: Rectangle {
                        id: histRow
                        required property var modelData
                        readonly property bool isCritical: histRow.modelData.urgency === "critical"

                        width: historyList.width
                        height: Math.round(rowContent.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                        radius: Theme.radiusMd
                        color: rowHover.hovered ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: histRow.isCritical ? Theme.dangerBorder : Theme.glassBorderSubtle

                        HoverHandler {
                            id: rowHover
                        }

                        RowLayout {
                            id: rowContent
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            Item {
                                Layout.alignment: Qt.AlignTop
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
                                spacing: Math.round(2 * Config.uiScale)

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                    Text {
                                        Layout.fillWidth: true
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
                                        implicitWidth: Math.round(18 * Config.uiScale)
                                        implicitHeight: Math.round(18 * Config.uiScale)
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
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        visible: NotificationService.history.length === 0
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        IconGlyph {
                            Layout.alignment: Qt.AlignHCenter
                            name: Config.doNotDisturb ? "bell_off" : "bell"
                            size: Math.round(22 * Config.uiScale)
                            strokeColor: Theme.textMuted
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: Config.doNotDisturb
                                ? "No molestar activo · Sin avisos guardados"
                                : "Sin notificaciones"
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        }
                    }
                }
            }
        }
    }
}
