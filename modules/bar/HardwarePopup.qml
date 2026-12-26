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

    property real cardX: 0
    property real openProgress: root.open ? 1.0 : 0.0

    Behavior on openProgress {
        NumberAnimation {
            duration: root.open ? Theme.animNormal : Theme.animFast
            easing.type: Easing.OutCubic
        }
    }

    readonly property bool isBottom: Config.barPosition === "bottom"
    readonly property int cardWidth: Math.round(Theme.hardwarePopupWidth * Config.uiScale)
    readonly property int edgePad: Math.round(Theme.barMarginHorizontal * Config.uiScale)
    readonly property int cardGap: Math.round(Theme.popupGap * Config.uiScale)
    readonly property bool chartsActive: root.open || root.openProgress > 0.001

    readonly property var metricCards: {
        const list = [
            {
                key: "cpu",
                title: "CPU",
                valueText: `${SystemService.cpuUsage}%`,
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
                valueText: `${SystemService.ramUsage}%`,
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
            }
        ];

        if (SystemService.gpuAvailable) {
            const gpuParts = [];
            if (SystemService.hasGpuTempEdge)
                gpuParts.push(`${Math.round(SystemService.gpuTempEdgeC)}°C`);
            if (SystemService.hasGpuFanRpm)
                gpuParts.push(`${SystemService.gpuFanRpm} RPM`);
            const subParts = [];
            if (SystemService.hasGpuTempJunction)
                subParts.push(`Hotspot ${Math.round(SystemService.gpuTempJunctionC)}°C`);
            else
                subParts.push("Gráficos dedicados");
            list.push({
                key: "gpu",
                title: "GPU",
                valueText: SystemService.hasGpuUsage ? `${SystemService.gpuUsage}%` : "--",
                badgeText: gpuParts.join(" · "),
                badgeWarn: (SystemService.hasGpuTempEdge && SystemService.gpuTempEdgeC >= 85)
                    || (SystemService.hasGpuTempJunction && SystemService.gpuTempJunctionC >= 98),
                subtitleText: subParts.join(" · "),
                history: SystemService.gpuHistory,
                lineColor: Theme.chartGpuColor,
                fillColor: Theme.chartGpuFill
            });
        }

        if (SystemService.vramAvailable) {
            list.push({
                key: "vram",
                title: "VRAM",
                valueText: `${SystemService.vramUsage}%`,
                badgeText: SystemService.formatMemoryPair(
                    SystemService.vramUsedMb,
                    SystemService.vramTotalMb,
                    SystemService.vramUsedGb,
                    SystemService.vramTotalGb
                ),
                badgeWarn: SystemService.vramUsage >= 92,
                subtitleText: "Memoria de video",
                history: SystemService.vramHistory,
                lineColor: Theme.chartVramColor,
                fillColor: Theme.chartVramFill
            });
        }

        return list;
    }

    signal closeRequested()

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
    WlrLayershell.namespace: "mi-shell-hardware"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onEffectiveScreenChanged: {
        if (!root.effectiveScreen && root.open)
            root.closeRequested();
    }

    onOpenChanged: {
        if (root.open) {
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
        if (!root.barWindow || !root.barWindow.contentItem || !root.anchorItem || root.width <= 0)
            return;
        const pos = root.anchorItem.mapToItem(root.barWindow.contentItem, 0, 0);
        const rawX = pos.x + (root.anchorItem.width - root.cardWidth) / 2;
        const maxX = Math.max(root.edgePad, root.width - root.cardWidth - root.edgePad);
        root.cardX = Math.max(root.edgePad, Math.min(maxX, Math.round(rawX)));
    }

    // Capa invisible para cerrar al hacer clic afuera del popup
    MouseArea {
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

            // Cabecera
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                IconGlyph {
                    name: "cpu"
                    size: Math.round((Theme.iconSize + 1) * Config.uiScale)
                    strokeColor: Theme.textPrimary
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: "Rendimiento"
                        renderType: Text.NativeRendering
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeTitle * Config.uiScale)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Telemetría nativa · muestras cada 2 s"
                        renderType: Text.NativeRendering
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                        elide: Text.ElideRight
                    }
                }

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

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Theme.borderWidth
                color: Theme.divider
            }

            // Tarjetas en cuadrícula 2x2 (CPU, RAM, GPU, VRAM)
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: Math.round(Theme.spacingSm * Config.uiScale)
                columnSpacing: Math.round(Theme.spacingSm * Config.uiScale)

                Repeater {
                    model: root.metricCards

                    Rectangle {
                        id: metricCard
                        required property var modelData
                        readonly property int cardPad: Math.round(Theme.hardwareCardPadding * Config.uiScale)

                        Layout.fillWidth: true
                        implicitHeight: Math.round(metricCol.implicitHeight + cardPad * 2)
                        radius: Theme.radiusMd
                        color: Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: Theme.glassBorderSubtle

                        ColumnLayout {
                            id: metricCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: metricCard.cardPad
                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                Text {
                                    text: metricCard.modelData.title
                                    renderType: Text.NativeRendering
                                    color: Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    font.weight: Font.DemiBold
                                    font.letterSpacing: 0.4
                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                Text {
                                    visible: metricCard.modelData.badgeText.length > 0
                                    text: metricCard.modelData.badgeText
                                    renderType: Text.NativeRendering
                                    color: metricCard.modelData.badgeWarn
                                        ? Theme.hardwareTempWarnColor
                                        : Theme.textMuted
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                    elide: Text.ElideLeft
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: metricCard.modelData.valueText
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.monoFamily
                                font.pixelSize: Math.round((Theme.fontSizeTitle + 4) * Config.uiScale)
                                font.weight: Font.DemiBold
                            }

                            // Gráfico de historial en tiempo real (pausa redibujado cuando el popup está cerrado)
                            Canvas {
                                id: chartCanvas
                                Layout.fillWidth: true
                                implicitHeight: Math.round(Theme.hardwareChartHeight * Config.uiScale)
                                height: Math.round(Theme.hardwareChartHeight * Config.uiScale)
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

                                    // Guías horizontales sutiles (50% y 100%)
                                    ctx.strokeStyle = Theme.chartGridColor;
                                    ctx.lineWidth = Math.max(1, Theme.borderWidth);
                                    ctx.beginPath();
                                    const midY = Math.round(h * 0.5) + 0.5;
                                    ctx.moveTo(0, midY);
                                    ctx.lineTo(w, midY);
                                    const botY = Math.round(h - 1) + 0.5;
                                    ctx.moveTo(0, botY);
                                    ctx.lineTo(w, botY);
                                    ctx.stroke();

                                    const samples = metricCard.modelData.history || [];
                                    const count = samples.length;
                                    if (count === 0)
                                        return;

                                    const padTop = 3;
                                    const padBottom = 2;
                                    const plotH = Math.max(4, h - padTop - padBottom);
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
                                    ctx.lineWidth = Math.max(1.2, Theme.hardwareChartLineWidth * Config.uiScale * 0.85);
                                    ctx.lineJoin = "round";
                                    ctx.lineCap = "round";
                                    ctx.stroke();
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: metricCard.modelData.subtitleText
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round((Theme.fontSizeXs - 1) * Config.uiScale)
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
    }
}
