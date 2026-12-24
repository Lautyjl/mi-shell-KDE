import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../config"
import "../../services"
import "../../theme"

PopupWindow {
    id: root

    property var barWindow: null
    property Item anchorItem: null
    property bool open: false

    property int viewYear: TimeService.currentYear
    property int viewMonth: TimeService.currentMonth
    property var daysModel: TimeService.calendarDays(viewYear, viewMonth)

    readonly property bool isViewingCurrentMonth: (
        root.viewYear === TimeService.currentYear &&
        root.viewMonth === TimeService.currentMonth
    )

    signal closeRequested()

    visible: root.open
    color: Theme.transparent
    implicitWidth: Math.round(288 * Config.uiScale)
    implicitHeight: card.implicitHeight

    anchor.window: root.barWindow
    anchor.item: root.anchorItem
    anchor.edges: Config.barPosition === "bottom" ? Edges.Top : Edges.Bottom
    anchor.gravity: Config.barPosition === "bottom" ? Edges.Top : Edges.Bottom
    anchor.adjustment: PopupAdjustment.Slide
    anchor.margins.top: Config.barPosition === "bottom" ? 0 : Math.round(Theme.popupGap * Config.uiScale)
    anchor.margins.bottom: Config.barPosition === "bottom" ? Math.round(Theme.popupGap * Config.uiScale) : 0

    onOpenChanged: {
        if (root.open) {
            root.viewYear = TimeService.currentYear;
            root.viewMonth = TimeService.currentMonth;
            card.forceActiveFocus();
        }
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

    Rectangle {
        id: card
        width: root.implicitWidth
        implicitHeight: layout.implicitHeight + Math.round(Theme.popupPadding * Config.uiScale) * 2
        radius: Theme.radiusLg
        color: Theme.popupBackground
        border.width: Theme.borderWidth
        border.color: Theme.borderStrong
        focus: true

        Keys.onEscapePressed: root.closeRequested()

        ColumnLayout {
            id: layout
            anchors.fill: parent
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
                        color: Theme.textPrimary
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round((Theme.fontSizeTitle + 5) * Config.uiScale)
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: TimeService.dateLongText
                        color: Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    }
                }

                Rectangle {
                    implicitWidth: Math.round(26 * Config.uiScale)
                    implicitHeight: Math.round(26 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: closeMouse.containsMouse ? Theme.surfaceHover : Theme.transparent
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
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                    font.weight: Font.DemiBold
                }

                Rectangle {
                    visible: !root.isViewingCurrentMonth
                    implicitWidth: todayLabel.implicitWidth + Math.round(12 * Config.uiScale)
                    implicitHeight: Math.round(24 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: todayMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated
                    border.width: Theme.borderWidth
                    border.color: Theme.borderSubtle

                    Text {
                        id: todayLabel
                        anchors.centerIn: parent
                        text: "Hoy"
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
                    color: prevMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated
                    border.width: Theme.borderWidth
                    border.color: Theme.borderSubtle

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
                    color: nextMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated
                    border.width: Theme.borderWidth
                    border.color: Theme.borderSubtle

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
                            : (dayMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)

                        Text {
                            anchors.centerIn: parent
                            text: String(modelData.day)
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
        }
    }
}
