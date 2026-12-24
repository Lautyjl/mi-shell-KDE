import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../config"
import "../../services"
import "../../theme"

PanelWindow {
    id: barWindow

    property bool calendarOpen: false
    property bool sessionOpen: false

    signal launcherRequested()

    readonly property bool isBottom: Config.barPosition === "bottom"
    readonly property int scaledBarHeight: Math.round(Theme.barHeight * Config.uiScale)
    readonly property int scaledMarginH: Config.barFloating ? Math.round(Theme.barMarginHorizontal * Config.uiScale) : 0
    readonly property int scaledMarginV: Config.barFloating ? Math.round(Theme.barMarginVertical * Config.uiScale) : 0

    anchors {
        left: true
        right: true
        top: !barWindow.isBottom
        bottom: barWindow.isBottom
    }

    implicitHeight: barWindow.scaledBarHeight + barWindow.scaledMarginV * 2
    exclusionMode: Config.barReserveSpace ? ExclusionMode.Auto : ExclusionMode.Ignore
    color: Theme.transparent

    Rectangle {
        id: barSurface
        anchors.fill: parent
        anchors.leftMargin: barWindow.scaledMarginH
        anchors.rightMargin: barWindow.scaledMarginH
        anchors.topMargin: barWindow.scaledMarginV
        anchors.bottomMargin: barWindow.scaledMarginV

        radius: Config.barFloating ? Theme.radiusLg : 0
        color: Theme.barBackground
        border.width: Theme.borderWidth
        border.color: Theme.borderSubtle

        // --- Sección izquierda: inicio + escritorios virtuales + Vista General ---
        RowLayout {
            id: leftSection
            anchors.left: parent.left
            anchors.leftMargin: Math.round(Theme.barPaddingHorizontal * Config.uiScale)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            BarPill {
                id: startPill
                hostWindow: barWindow
                horizontalPadding: Math.round(9 * Config.uiScale)
                tooltipText: "Aplicaciones"
                onClicked: {
                    barWindow.calendarOpen = false;
                    barWindow.sessionOpen = false;
                    barWindow.launcherRequested();
                }

                IconGlyph {
                    name: "logo"
                    size: Math.round(Theme.iconSize * Config.uiScale)
                    strokeColor: Theme.textPrimary
                }
            }

            // Indicador interactivo de escritorios virtuales reales de KDE Plasma 6
            Rectangle {
                id: desktopsGroup
                visible: Config.showVirtualDesktops && KWinService.desktopCount > 0
                implicitHeight: Math.round(Theme.pillHeight * Config.uiScale)
                implicitWidth: desktopsRow.implicitWidth + Math.round(Theme.spacingXs * 2 * Config.uiScale)
                radius: Theme.radiusPill
                color: Theme.pillBackground
                border.width: Theme.borderWidth
                border.color: Theme.borderSubtle

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: function(wheel) {
                        if (wheel.angleDelta.y !== 0) {
                            KWinService.cycleDesktop(wheel.angleDelta.y > 0 ? -1 : 1);
                            wheel.accepted = true;
                        }
                    }
                }

                RowLayout {
                    id: desktopsRow
                    anchors.centerIn: parent
                    spacing: Math.round(2 * Config.uiScale)

                    Repeater {
                        model: KWinService.desktops

                        Rectangle {
                            id: wsBtn
                            required property var modelData
                            required property int index

                            readonly property bool isCurrent: modelData.id === KWinService.currentDesktopId
                            readonly property string labelText: KWinService.desktopCount === 1
                                ? modelData.name
                                : String(index + 1)

                            implicitHeight: Math.round((Theme.pillHeight - 6) * Config.uiScale)
                            implicitWidth: Math.max(
                                Math.round(24 * Config.uiScale),
                                wsLabel.implicitWidth + Math.round(12 * Config.uiScale)
                            )
                            radius: Theme.radiusPill
                            color: wsBtn.isCurrent
                                ? Theme.surfaceAccent
                                : (wsMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            Text {
                                id: wsLabel
                                anchors.centerIn: parent
                                text: wsBtn.labelText
                                color: wsBtn.isCurrent
                                    ? Theme.textInverse
                                    : (wsMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                font.family: KWinService.desktopCount === 1 ? Theme.fontFamily : Theme.monoFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: wsBtn.isCurrent ? Font.DemiBold : Font.Normal
                            }

                            MouseArea {
                                id: wsMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    barWindow.calendarOpen = false;
                                    barWindow.sessionOpen = false;
                                    KWinService.switchDesktop(wsBtn.modelData.id);
                                }
                            }
                        }
                    }
                }
            }

            // Botón discreto para abrir la Vista General de ventanas de KDE (Overview)
            BarPill {
                id: overviewPill
                hostWindow: barWindow
                visible: Config.showOverviewButton
                subtle: true
                horizontalPadding: Math.round(8 * Config.uiScale)
                tooltipText: "Vista general"
                onClicked: {
                    barWindow.calendarOpen = false;
                    barWindow.sessionOpen = false;
                    KWinService.toggleOverview();
                }

                IconGlyph {
                    name: "overview"
                    size: Math.round(Theme.iconSize * Config.uiScale)
                    strokeColor: overviewPill.hovered ? Theme.textPrimary : Theme.textSecondary
                }
            }

            // Título de ventana activa (desactivado por defecto en KWin Wayland)
            BarPill {
                id: windowPill
                visible: Config.showActiveWindow
                interactive: false
                subtle: true
                horizontalPadding: Math.round(8 * Config.uiScale)

                RowLayout {
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    IconGlyph {
                        name: "window"
                        size: Math.round((Theme.iconSize - 1) * Config.uiScale)
                        strokeColor: SystemService.hasLiveWindowTitle ? Theme.textSecondary : Theme.textMuted
                    }

                    Text {
                        text: SystemService.activeWindowTitle
                        color: SystemService.hasLiveWindowTitle ? Theme.textPrimary : Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        Layout.maximumWidth: Math.round(340 * Config.uiScale)
                    }
                }
            }
        }

        // --- Sección central: fecha y hora (clic abre calendario) ---
        BarPill {
            id: clockPill
            anchors.centerIn: parent
            active: barWindow.calendarOpen
            horizontalPadding: Math.round(12 * Config.uiScale)

            onClicked: {
                barWindow.sessionOpen = false;
                barWindow.calendarOpen = !barWindow.calendarOpen;
            }

            RowLayout {
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                Text {
                    visible: Config.showDate
                    text: TimeService.dateShortText
                    color: Theme.textSecondary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                }

                Rectangle {
                    visible: Config.showDate
                    implicitWidth: 3
                    implicitHeight: 3
                    radius: Theme.radiusPill
                    color: Theme.textMuted
                }

                Text {
                    text: TimeService.timeText
                    color: Theme.textPrimary
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                    font.weight: Font.DemiBold
                }
            }
        }

        // --- Sección derecha: CPU/RAM, volumen y sesión ---
        RowLayout {
            id: rightSection
            anchors.right: parent.right
            anchors.rightMargin: Math.round(Theme.barPaddingHorizontal * Config.uiScale)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            // CPU y RAM
            BarPill {
                id: statsPill
                hostWindow: barWindow
                visible: Config.showCpuRam
                interactive: false
                horizontalPadding: Math.round(10 * Config.uiScale)
                tooltipText: SystemService.ramTotalGb > 0
                    ? `RAM: ${SystemService.ramUsedGb.toFixed(1)} / ${SystemService.ramTotalGb.toFixed(1)} GB`
                    : ""

                RowLayout {
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    RowLayout {
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        Text {
                            text: "CPU"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Medium
                        }

                        Text {
                            text: `${String(SystemService.cpuUsage).padStart(2, "0")}%`
                            color: Theme.textPrimary
                            font.family: Theme.monoFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        }
                    }

                    Rectangle {
                        implicitWidth: 1
                        implicitHeight: Math.round(12 * Config.uiScale)
                        color: Theme.divider
                    }

                    RowLayout {
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        Text {
                            text: "RAM"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.Medium
                        }

                        Text {
                            text: `${String(SystemService.ramUsage).padStart(2, "0")}%`
                            color: Theme.textPrimary
                            font.family: Theme.monoFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        }
                    }
                }
            }

            // Volumen (PipeWire): clic silencia, rueda sube/baja
            BarPill {
                id: volumePill
                horizontalPadding: Math.round(10 * Config.uiScale)

                onClicked: SystemService.toggleMute()
                onWheelScrolled: function(angleDeltaY) {
                    const step = angleDeltaY > 0 ? Config.volumeStep : -Config.volumeStep;
                    SystemService.adjustVolume(step);
                }

                RowLayout {
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                    IconGlyph {
                        name: {
                            if (SystemService.isMuted || SystemService.volumePercent === 0)
                                return "volume_muted";
                            if (SystemService.volumePercent < 45)
                                return "volume_low";
                            return "volume_high";
                        }
                        size: Math.round(Theme.iconSize * Config.uiScale)
                        strokeColor: SystemService.isMuted ? Theme.textMuted : Theme.textPrimary
                    }

                    Text {
                        text: SystemService.isMuted
                            ? "Mute"
                            : `${String(SystemService.volumePercent).padStart(2, "0")}%`
                        color: SystemService.isMuted ? Theme.textMuted : Theme.textPrimary
                        font.family: Theme.monoFamily
                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                    }
                }
            }

            // Botón de sesión
            BarPill {
                id: sessionPill
                active: barWindow.sessionOpen
                horizontalPadding: Math.round(9 * Config.uiScale)

                onClicked: {
                    barWindow.calendarOpen = false;
                    barWindow.sessionOpen = !barWindow.sessionOpen;
                }

                IconGlyph {
                    name: "power"
                    size: Math.round(Theme.iconSize * Config.uiScale)
                    strokeColor: Theme.textPrimary
                }
            }
        }
    }

    // Popups desacoplados
    CalendarPopup {
        barWindow: barWindow
        anchorItem: clockPill
        open: barWindow.calendarOpen
        onCloseRequested: barWindow.calendarOpen = false
    }

    SessionPopup {
        barWindow: barWindow
        anchorItem: sessionPill
        open: barWindow.sessionOpen
        onCloseRequested: barWindow.sessionOpen = false
    }
}
