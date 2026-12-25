import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"

PanelWindow {
    id: root

    property var barWindow: null
    property Item anchorItem: null
    property bool open: false

    property int viewYear: TimeService.currentYear
    property int viewMonth: TimeService.currentMonth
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
    readonly property int cardWidth: Math.round(288 * Config.uiScale)
    readonly property int edgePad: Math.round(Theme.barMarginHorizontal * Config.uiScale)
    readonly property int cardGap: Math.round(Theme.popupGap * Config.uiScale)
    readonly property bool isViewingCurrentMonth: (
        root.viewYear === TimeService.currentYear &&
        root.viewMonth === TimeService.currentMonth
    )

    signal closeRequested()

    screen: root.barWindow ? root.barWindow.screen : null
    visible: root.open || root.openProgress > 0.001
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

    onOpenChanged: {
        if (root.open) {
            root.viewYear = TimeService.currentYear;
            root.viewMonth = TimeService.currentMonth;
            Qt.callLater(function() {
                root.updateCardPosition();
                card.forceActiveFocus();
            });
        }
    }

    onWidthChanged: {
        if (root.open)
            root.updateCardPosition();
    }

    function updateCardPosition() {
        if (!root.barWindow || !root.anchorItem || root.width <= 0)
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
    }

    // Capa invisible para cerrar al hacer clic afuera del popup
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
            layout.implicitHeight + Math.round(Theme.popupPadding * Config.uiScale) * 2,
            Math.max(120, root.height - root.cardGap - root.edgePad)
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

        ColumnLayout {
            id: layout
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(Theme.popupPadding * Config.uiScale)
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
                    }
                }

                Rectangle {
                    implicitWidth: Math.round(26 * Config.uiScale)
                    implicitHeight: Math.round(26 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: closeMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent
                    Layout.alignment: Qt.AlignTop

                    IconGlyph {
                        anchors.centerIn: parent
                        name: "close"
                        size: Math.round(12 * Config.uiScale)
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

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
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
                    visible: !root.isViewingCurrentMonth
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

            // Grilla de días (6 filas x 7 columnas)
            GridLayout {
                Layout.fillWidth: true
                columns: 7
                rowSpacing: Math.round(Theme.spacingXs * Config.uiScale)
                columnSpacing: Math.round(Theme.spacingXs * Config.uiScale)

                Repeater {
                    model: root.daysModel

                    Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: Math.round(30 * Config.uiScale)
                        radius: Theme.radiusSm
                        color: modelData.isToday
                            ? Theme.surfaceAccent
                            : (dayMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.transparent)

                        Text {
                            anchors.centerIn: parent
                            text: String(modelData.day)
                            renderType: Text.NativeRendering
                            color: {
                                if (modelData.isToday)
                                    return Theme.textInverse;
                                if (modelData.isCurrentMonth)
                                    return Theme.textPrimary;
                                return Theme.textMuted;
                            }
                            font.family: Theme.monoFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                            font.weight: modelData.isToday ? Font.Bold : Font.Normal
                        }

                        MouseArea {
                            id: dayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                        }
                    }
                }
            }

            // Franja compacta de clima (Open-Meteo, Fase 9)
            Rectangle {
                visible: Config.enableWeather
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.divider
            }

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
        }
    }
}
