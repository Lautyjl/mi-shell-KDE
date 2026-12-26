import QtQuick
import QtQuick.Layouts
import "../../config"
import "../../services"
import "../../theme"
import "../bar"

Item {
    id: root

    property bool chartsActive: true

    readonly property var metricCards: {
        const gpuParts = [];
        if (SystemService.hasGpuTempEdge)
            gpuParts.push(`${Math.round(SystemService.gpuTempEdgeC)}°C`);
        if (SystemService.hasGpuFanRpm)
            gpuParts.push(`${SystemService.gpuFanRpm} RPM`);

        return [
            {
                key: "cpu",
                title: "CPU",
                available: SystemService.telemetryAvailable,
                valueText: SystemService.telemetryAvailable ? `${SystemService.cpuUsage}%` : "--",
                badgeText: SystemService.hasCpuTemp
                    ? `${Math.round(SystemService.cpuTempC)}°C`
                    : "",
                badgeWarn: SystemService.hasCpuTemp && SystemService.cpuTempC >= 80,
                subtitleText: SystemService.telemetryAvailable
                    ? "Uso de procesador"
                    : "Esperando telemetría...",
                history: SystemService.cpuHistory,
                lineColor: Theme.chartCpuColor,
                fillColor: Theme.chartCpuFill
            },
            {
                key: "ram",
                title: "RAM",
                available: SystemService.telemetryAvailable,
                valueText: SystemService.telemetryAvailable ? `${SystemService.ramUsage}%` : "--",
                badgeText: SystemService.formatMemoryPair(
                    SystemService.ramUsedMb,
                    SystemService.ramTotalMb,
                    SystemService.ramUsedGb,
                    SystemService.ramTotalGb
                ),
                badgeWarn: SystemService.ramUsage >= 90,
                subtitleText: SystemService.telemetryAvailable
                    ? "Memoria física usada"
                    : "Esperando telemetría...",
                history: SystemService.ramHistory,
                lineColor: Theme.chartRamColor,
                fillColor: Theme.chartRamFill
            },
            {
                key: "gpu",
                title: "GPU",
                available: SystemService.gpuAvailable,
                valueText: (SystemService.gpuAvailable && SystemService.hasGpuUsage)
                    ? `${SystemService.gpuUsage}%`
                    : "--",
                badgeText: gpuParts.join(" · "),
                badgeWarn: (SystemService.hasGpuTempEdge && SystemService.gpuTempEdgeC >= 85)
                    || (SystemService.hasGpuTempJunction && SystemService.gpuTempJunctionC >= 98),
                subtitleText: !SystemService.gpuAvailable
                    ? "Sensor GPU no disponible"
                    : (SystemService.hasGpuTempJunction
                        ? `Hotspot ${Math.round(SystemService.gpuTempJunctionC)}°C`
                        : "Gráficos dedicados"),
                history: SystemService.gpuHistory,
                lineColor: Theme.chartGpuColor,
                fillColor: Theme.chartGpuFill
            },
            {
                key: "vram",
                title: "VRAM",
                available: SystemService.vramAvailable,
                valueText: SystemService.vramAvailable ? `${SystemService.vramUsage}%` : "--",
                badgeText: SystemService.vramAvailable
                    ? SystemService.formatMemoryPair(
                        SystemService.vramUsedMb,
                        SystemService.vramTotalMb,
                        SystemService.vramUsedGb,
                        SystemService.vramTotalGb
                    )
                    : "",
                badgeWarn: SystemService.vramUsage >= 92,
                subtitleText: SystemService.vramAvailable
                    ? "Memoria de video"
                    : "No reportada por driver",
                history: SystemService.vramHistory,
                lineColor: Theme.chartVramColor,
                fillColor: Theme.chartVramFill
            }
        ];
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Math.round(Theme.spacingMd * Config.uiScale)

        // Cabecera fija
        RowLayout {
            readonly property int hdrH: Math.round(Theme.hubHeaderHeight * Config.uiScale)
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.minimumWidth: 0
            Layout.preferredHeight: hdrH
            Layout.maximumHeight: hdrH
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            Rectangle {
                readonly property int iconBox: Math.round(32 * Config.uiScale)
                Layout.fillHeight: false
                Layout.preferredWidth: iconBox
                Layout.preferredHeight: iconBox
                Layout.maximumHeight: iconBox
                implicitWidth: iconBox
                implicitHeight: iconBox
                radius: Theme.radiusSm
                color: Theme.hubAccentPillBg
                border.width: Theme.borderWidth
                border.color: Theme.hubAccentPillBorder

                IconGlyph {
                    anchors.centerIn: parent
                    name: "cpu"
                    size: Math.round(Theme.iconSize * Config.uiScale + 2 * Config.uiScale)
                    strokeColor: Theme.surfaceAccent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: "Rendimiento"
                    renderType: Text.NativeRendering
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round((Theme.fontSizeTitle + 2) * Config.uiScale)
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: "Telemetría nativa en Rust · muestras cada 2 s"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    elide: Text.ElideRight
                }
            }

            // Píldora de estado en vivo
            Rectangle {
                readonly property int pillH: Math.round(24 * Config.uiScale)
                Layout.fillHeight: false
                Layout.preferredHeight: pillH
                Layout.maximumHeight: pillH
                Layout.preferredWidth: Math.round(liveRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                implicitHeight: pillH
                implicitWidth: Layout.preferredWidth
                radius: Math.round(height / 2)
                color: SystemService.telemetryAvailable ? Theme.hubAccentPillBg : Theme.glassCardBackground
                border.width: Theme.borderWidth
                border.color: SystemService.telemetryAvailable ? Theme.hubAccentPillBorder : Theme.glassBorderSubtle

                RowLayout {
                    id: liveRow
                    anchors.centerIn: parent
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                    Rectangle {
                        Layout.preferredWidth: Math.round(6 * Config.uiScale)
                        Layout.preferredHeight: Math.round(6 * Config.uiScale)
                        Layout.fillHeight: false
                        radius: Math.round(height / 2)
                        color: SystemService.telemetryAvailable ? Theme.obsConnectedColor : Theme.textMuted
                    }

                    Text {
                        text: SystemService.telemetryAvailable ? "En vivo" : "Esperando"
                        renderType: Text.NativeRendering
                        color: SystemService.telemetryAvailable ? Theme.surfaceAccent : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        font.weight: Font.DemiBold
                    }
                }
            }
        }

        // Separador horizontal
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: Theme.borderWidth
            Layout.maximumHeight: Theme.borderWidth
            color: Theme.hubDivider
        }

        // Grilla 2 × 2 llena y equilibrada
        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0
            Layout.minimumHeight: 0
            columns: 2
            rows: 2
            rowSpacing: Math.round(Theme.spacingMd * Config.uiScale)
            columnSpacing: Math.round(Theme.spacingMd * Config.uiScale)

            Repeater {
                model: root.metricCards

                Rectangle {
                    id: metricCard
                    required property var modelData
                    readonly property int pad: Math.round(Theme.spacingLg * Config.uiScale)

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    Layout.minimumHeight: 0
                    radius: Theme.radiusMd
                    color: Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.glassBorderSubtle
                    opacity: metricCard.modelData.available ? 1.0 : Theme.mutedOpacity
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: metricCard.pad
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        // Título + badge temperatura / memoria / RPM
                        RowLayout {
                            readonly property int topH: Math.round(Theme.hubPerfHeaderHeight * Config.uiScale)
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.minimumWidth: 0
                            Layout.preferredHeight: topH
                            Layout.maximumHeight: topH
                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                            Rectangle {
                                Layout.preferredWidth: Math.round(7 * Config.uiScale)
                                Layout.preferredHeight: Math.round(7 * Config.uiScale)
                                Layout.fillHeight: false
                                radius: Math.round(height / 2)
                                color: metricCard.modelData.lineColor
                            }

                            Text {
                                text: metricCard.modelData.title
                                renderType: Text.NativeRendering
                                color: Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                font.weight: Font.Bold
                                font.letterSpacing: 0.6
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                            }

                            Rectangle {
                                visible: metricCard.modelData.badgeText.length > 0
                                readonly property int bH: Math.round(20 * Config.uiScale)
                                Layout.fillHeight: false
                                Layout.preferredHeight: bH
                                Layout.maximumHeight: bH
                                Layout.preferredWidth: Math.round(badgeText.implicitWidth + Math.round(12 * Config.uiScale))
                                implicitHeight: bH
                                implicitWidth: Layout.preferredWidth
                                radius: Math.round(height / 2)
                                color: metricCard.modelData.badgeWarn ? Theme.dangerSurface : Theme.glassOverlayBackground
                                border.width: Theme.borderWidth
                                border.color: metricCard.modelData.badgeWarn ? Theme.dangerBorder : Theme.glassBorderSubtle

                                Text {
                                    id: badgeText
                                    anchors.centerIn: parent
                                    text: metricCard.modelData.badgeText
                                    renderType: Text.NativeRendering
                                    color: metricCard.modelData.badgeWarn ? Theme.danger : Theme.textSecondary
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: Font.Medium
                                }
                            }
                        }

                        // Valor grande + subtítulo
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.minimumWidth: 0
                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                            Text {
                                text: metricCard.modelData.valueText
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.monoFamily
                                font.pixelSize: Math.round(Theme.hubPerfValueFontSize * Config.uiScale)
                                font.weight: Font.Bold
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignBottom
                                Layout.bottomMargin: Math.round(4 * Config.uiScale)
                                text: metricCard.modelData.subtitleText
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                elide: Text.ElideRight
                            }
                        }

                        // Sparkline en tiempo real ocupando el resto de la tarjeta
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumWidth: 0
                            Layout.minimumHeight: Math.round(Theme.hubPerfChartMinHeight * Config.uiScale)
                            clip: true

                            Canvas {
                                id: chartCanvas
                                anchors.fill: parent
                                antialiasing: true
                                renderTarget: Canvas.FramebufferObject

                                readonly property int _rev: SystemService.historyVersion
                                readonly property bool _active: root.chartsActive

                                on_RevChanged: {
                                    if (chartCanvas._active)
                                        chartCanvas.requestPaint();
                                }
                                on_ActiveChanged: {
                                    if (chartCanvas._active)
                                        chartCanvas.requestPaint();
                                }
                                onWidthChanged: {
                                    if (chartCanvas._active)
                                        chartCanvas.requestPaint();
                                }
                                onHeightChanged: {
                                    if (chartCanvas._active)
                                        chartCanvas.requestPaint();
                                }

                                onPaint: {
                                    const ctx = getContext("2d");
                                    const w = width;
                                    const h = height;
                                    ctx.reset();
                                    if (w <= 4 || h <= 4)
                                        return;

                                    // Guías horizontales sutiles (25%, 50%, 75%, 100%)
                                    ctx.strokeStyle = Theme.chartGridColor;
                                    ctx.lineWidth = Math.max(1, Theme.borderWidth);
                                    ctx.beginPath();
                                    const levels = [0.25, 0.5, 0.75, 1.0];
                                    for (let g = 0; g < levels.length; g++) {
                                        const gy = Math.round((h - 1) * levels[g]) + 0.5;
                                        ctx.moveTo(0, gy);
                                        ctx.lineTo(w, gy);
                                    }
                                    ctx.stroke();

                                    const samples = metricCard.modelData.history || [];
                                    const count = samples.length;
                                    if (count === 0)
                                        return;

                                    const padTop = 4;
                                    const padBottom = 2;
                                    const plotH = Math.max(6, h - padTop - padBottom);
                                    const maxPoints = Math.max(2, SystemService.maxHistorySamples);
                                    const stepX = w / (maxPoints - 1);
                                    const startX = w - (count - 1) * stepX;

                                    // Área rellena
                                    ctx.beginPath();
                                    if (count === 1) {
                                        const y0 = padTop + plotH * (1.0 - Math.max(0, Math.min(100, samples[0])) / 100.0);
                                        ctx.moveTo(0, h);
                                        ctx.lineTo(0, y0);
                                        ctx.lineTo(w, y0);
                                        ctx.lineTo(w, h);
                                    } else {
                                        const firstY = padTop + plotH * (1.0 - Math.max(0, Math.min(100, samples[0])) / 100.0);
                                        ctx.moveTo(startX, h);
                                        ctx.lineTo(startX, firstY);
                                        for (let i = 1; i < count; i++) {
                                            const x = startX + i * stepX;
                                            const y = padTop + plotH * (1.0 - Math.max(0, Math.min(100, samples[i])) / 100.0);
                                            ctx.lineTo(x, y);
                                        }
                                        ctx.lineTo(w, h);
                                    }
                                    ctx.closePath();
                                    ctx.fillStyle = metricCard.modelData.fillColor;
                                    ctx.fill();

                                    // Línea principal
                                    ctx.beginPath();
                                    if (count === 1) {
                                        const y0 = padTop + plotH * (1.0 - Math.max(0, Math.min(100, samples[0])) / 100.0);
                                        ctx.moveTo(0, y0);
                                        ctx.lineTo(w, y0);
                                    } else {
                                        const firstY = padTop + plotH * (1.0 - Math.max(0, Math.min(100, samples[0])) / 100.0);
                                        ctx.moveTo(startX, firstY);
                                        for (let i = 1; i < count; i++) {
                                            const x = startX + i * stepX;
                                            const y = padTop + plotH * (1.0 - Math.max(0, Math.min(100, samples[i])) / 100.0);
                                            ctx.lineTo(x, y);
                                        }
                                    }
                                    ctx.strokeStyle = metricCard.modelData.lineColor;
                                    ctx.lineWidth = Math.max(1.5, Theme.hardwareChartLineWidth * Config.uiScale);
                                    ctx.lineJoin = "round";
                                    ctx.lineCap = "round";
                                    ctx.stroke();
                                }
                            }
                        }

                        // Referencia mínima discreta del eje
                        RowLayout {
                            readonly property int footH: Math.round(Theme.hubPerfFooterHeight * Config.uiScale)
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: footH
                            Layout.maximumHeight: footH

                            Text {
                                text: "Hace ~60 s"
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.monoFamily
                                font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Text {
                                text: "Ahora · máx 100%"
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
    }
}
