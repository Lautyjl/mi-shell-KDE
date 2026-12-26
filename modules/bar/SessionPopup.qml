import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"

PanelWindow {
    id: root

    property var targetScreen: null
    property var barWindow: null
    property Item anchorItem: null
    property bool open: false

    // "" | "reboot" | "poweroff"
    property string pendingAction: ""
    property int selectedIndex: 0
    property real cardX: 0
    property real openProgress: root.open ? 1.0 : 0.0

    Behavior on openProgress {
        NumberAnimation {
            duration: root.open ? Theme.animNormal : Theme.animFast
            easing.type: Easing.OutCubic
        }
    }

    readonly property bool isFullscreen: Config.sessionMenuStyle === "fullscreen"
    readonly property bool isBottom: Config.barPosition === "bottom"
    readonly property int cardWidth: Math.round(230 * Config.uiScale)
    readonly property int edgePad: Math.round(Theme.barMarginHorizontal * Config.uiScale)
    readonly property int cardGap: Math.round(Theme.popupGap * Config.uiScale)
    readonly property var fullscreenActions: [
        { id: "lock", label: "Bloquear", icon: "lock", danger: false, needsConfirm: false },
        { id: "logout", label: "Cerrar sesión", icon: "logout", danger: false, needsConfirm: false },
        { id: "reboot", label: "Reiniciar", icon: "reboot", danger: false, needsConfirm: true },
        { id: "poweroff", label: "Apagar", icon: "power", danger: true, needsConfirm: true }
    ]

    signal closeRequested()

    readonly property var effectiveScreen: root.targetScreen ? root.targetScreen : (root.barWindow ? root.barWindow.screen : null)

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
        top: root.isFullscreen ? 0 : (root.isBottom ? 0 : (root.barWindow ? root.barWindow.popupEdgeOffset : 0))
        bottom: root.isFullscreen ? 0 : (root.isBottom ? (root.barWindow ? root.barWindow.popupEdgeOffset : 0) : 0)
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mi-shell-session"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onEffectiveScreenChanged: {
        if (!root.effectiveScreen && root.open)
            root.closeRequested();
    }

    onOpenChanged: {
        root.pendingAction = "";
        root.selectedIndex = 0;
        if (root.open) {
            Qt.callLater(function() {
                if (!root.isFullscreen)
                    root.updateCardPosition();
                if (root.isFullscreen)
                    fullscreenKeyScope.forceActiveFocus();
                else
                    card.forceActiveFocus();
            });
        }
    }

    onIsFullscreenChanged: {
        root.pendingAction = "";
        if (root.open) {
            Qt.callLater(function() {
                if (!root.isFullscreen) {
                    root.updateCardPosition();
                    card.forceActiveFocus();
                } else {
                    fullscreenKeyScope.forceActiveFocus();
                }
            });
        }
    }

    onWidthChanged: {
        if (root.open && !root.isFullscreen)
            root.updateCardPosition();
    }

    function updateCardPosition() {
        if (root.width <= 0)
            return;
        let rawX = root.width - root.cardWidth - root.edgePad;
        if (root.barWindow && root.barWindow.contentItem && root.anchorItem) {
            const pos = root.anchorItem.mapToItem(root.barWindow.contentItem, 0, 0);
            rawX = pos.x + root.anchorItem.width - root.cardWidth;
        }
        const maxX = Math.max(root.edgePad, root.width - root.cardWidth - root.edgePad);
        root.cardX = Math.max(root.edgePad, Math.min(maxX, Math.round(rawX)));
    }

    function runSystemAction(actionId) {
        root.pendingAction = "";
        root.closeRequested();
        if (actionId === "lock")
            SystemService.lockSession();
        else if (actionId === "logout")
            SystemService.logoutSession();
        else if (actionId === "reboot")
            SystemService.rebootSystem();
        else if (actionId === "poweroff")
            SystemService.powerOffSystem();
    }

    function triggerAction(actionId, needsConfirm) {
        if (needsConfirm && root.pendingAction !== actionId) {
            root.pendingAction = actionId;
            return;
        }
        root.runSystemAction(actionId);
    }

    function executeConfirmedAction() {
        root.runSystemAction(root.pendingAction);
    }

    // Capa invisible para cerrar al hacer clic afuera del popup (o del contenido en fullscreen)
    MouseArea {
        id: clickAwayArea
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.closeRequested()
    }

    // =========================================================================
    // MODO COMPACTO: Tarjeta original junto a la barra (intacta)
    // =========================================================================
    Rectangle {
        id: card
        visible: !root.isFullscreen
        x: Math.round(root.cardX)
        y: Math.round(root.isBottom
            ? Math.max(root.edgePad, root.height - height - root.cardGap)
            : root.cardGap)
        width: root.cardWidth
        height: Math.round(Math.min(
            layout.implicitHeight + Math.round(Theme.popupPadding * Config.uiScale) * 2,
            Math.max(100, root.height - root.cardGap - root.edgePad)
        ))
        radius: Theme.radiusLg
        color: Theme.glassSurface
        border.width: Theme.borderWidth
        border.color: Theme.glassBorderStrong
        focus: !root.isFullscreen
        clip: true
        opacity: root.openProgress
        scale: Theme.animationsEnabled ? (0.97 + 0.03 * root.openProgress) : 1.0
        transform: Translate {
            y: Theme.animationsEnabled
                ? Math.round((1.0 - root.openProgress) * (root.isBottom ? 1 : -1) * Theme.animSlideOffset * Config.uiScale)
                : 0
        }

        Keys.onEscapePressed: {
            if (root.pendingAction.length > 0)
                root.pendingAction = "";
            else
                root.closeRequested();
        }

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
            spacing: Math.round(Theme.spacingSm * Config.uiScale)

            // Vista principal de acciones
            ColumnLayout {
                visible: root.pendingAction.length === 0
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                Text {
                    text: "Sesión"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                    font.weight: Font.Medium
                    Layout.bottomMargin: Math.round(2 * Config.uiScale)
                }

                // Bloquear
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(34 * Config.uiScale)
                    radius: Theme.radiusMd
                    color: lockMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: lockMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        IconGlyph {
                            name: "lock"
                            size: Math.round(Theme.iconSize * Config.uiScale)
                            strokeColor: Theme.textPrimary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Bloquear"
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                        }
                    }

                    MouseArea {
                        id: lockMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.runSystemAction("lock")
                    }
                }

                // Reiniciar
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(34 * Config.uiScale)
                    radius: Theme.radiusMd
                    color: rebootMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: rebootMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        IconGlyph {
                            name: "reboot"
                            size: Math.round(Theme.iconSize * Config.uiScale)
                            strokeColor: Theme.textPrimary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Reiniciar"
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                        }
                    }

                    MouseArea {
                        id: rebootMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pendingAction = "reboot"
                    }
                }

                // Apagar
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(34 * Config.uiScale)
                    radius: Theme.radiusMd
                    color: powerMouse.containsMouse ? Theme.dangerSurface : Theme.glassCardBackground
                    border.width: Theme.borderWidth
                    border.color: powerMouse.containsMouse ? Theme.dangerBorder : Theme.glassBorderSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                        IconGlyph {
                            name: "power"
                            size: Math.round(Theme.iconSize * Config.uiScale)
                            strokeColor: powerMouse.containsMouse ? Theme.danger : Theme.textPrimary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Apagar"
                            renderType: Text.NativeRendering
                            color: powerMouse.containsMouse ? Theme.danger : Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                        }
                    }

                    MouseArea {
                        id: powerMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pendingAction = "poweroff"
                    }
                }
            }

            // Vista de confirmación antes de reiniciar o apagar
            ColumnLayout {
                visible: root.pendingAction.length > 0
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: root.pendingAction === "reboot"
                        ? "¿Confirmar reinicio del equipo?"
                        : "¿Confirmar apagado del equipo?"
                    renderType: Text.NativeRendering
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                    font.weight: Font.Medium
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(32 * Config.uiScale)
                        radius: Theme.radiusMd
                        color: cancelMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                        border.width: Theme.borderWidth
                        border.color: Theme.glassBorderSubtle

                        Text {
                            anchors.centerIn: parent
                            text: "Cancelar"
                            renderType: Text.NativeRendering
                            color: Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                        }

                        MouseArea {
                            id: cancelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.pendingAction = ""
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(32 * Config.uiScale)
                        radius: Theme.radiusMd
                        color: confirmMouse.containsMouse ? Theme.danger : Theme.dangerSurface
                        border.width: Theme.borderWidth
                        border.color: Theme.dangerBorder

                        Text {
                            anchors.centerIn: parent
                            text: "Confirmar"
                            renderType: Text.NativeRendering
                            color: confirmMouse.containsMouse ? Theme.textPrimary : Theme.danger
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: confirmMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.executeConfirmedAction()
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // MODO PANTALLA COMPLETA: Overlay cristalino con 4 tarjetas grandes
    // =========================================================================
    Rectangle {
        id: fullscreenKeyScope
        visible: root.isFullscreen
        anchors.fill: parent
        color: Theme.sessionFullscreenBackdrop
        opacity: root.openProgress
        focus: root.isFullscreen

        Keys.onEscapePressed: function(event) {
            if (root.pendingAction.length > 0)
                root.pendingAction = "";
            else
                root.closeRequested();
            event.accepted = true;
        }
        Keys.onLeftPressed: function(event) {
            root.pendingAction = "";
            root.selectedIndex = (root.selectedIndex + root.fullscreenActions.length - 1) % root.fullscreenActions.length;
            event.accepted = true;
        }
        Keys.onRightPressed: function(event) {
            root.pendingAction = "";
            root.selectedIndex = (root.selectedIndex + 1) % root.fullscreenActions.length;
            event.accepted = true;
        }
        Keys.onTabPressed: function(event) {
            root.pendingAction = "";
            root.selectedIndex = (root.selectedIndex + 1) % root.fullscreenActions.length;
            event.accepted = true;
        }
        Keys.onBacktabPressed: function(event) {
            root.pendingAction = "";
            root.selectedIndex = (root.selectedIndex + root.fullscreenActions.length - 1) % root.fullscreenActions.length;
            event.accepted = true;
        }
        Keys.onReturnPressed: function(event) {
            const act = root.fullscreenActions[root.selectedIndex];
            if (act)
                root.triggerAction(act.id, act.needsConfirm);
            event.accepted = true;
        }
        Keys.onEnterPressed: function(event) {
            const act = root.fullscreenActions[root.selectedIndex];
            if (act)
                root.triggerAction(act.id, act.needsConfirm);
            event.accepted = true;
        }
        Keys.onSpacePressed: function(event) {
            const act = root.fullscreenActions[root.selectedIndex];
            if (act)
                root.triggerAction(act.id, act.needsConfirm);
            event.accepted = true;
        }

        // Clic fuera de las tarjetas cierra el overlay
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: root.closeRequested()
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: Math.round(Theme.spacingLg * 2 * Config.uiScale)
            scale: Theme.animationsEnabled ? (0.96 + 0.04 * root.openProgress) : 1.0

            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: TimeService.timeText
                    renderType: Text.NativeRendering
                    color: Theme.textPrimary
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.sessionFullscreenTitleSize * Config.uiScale)
                    font.weight: Font.DemiBold
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.pendingAction === "reboot"
                        ? "Presioná Enter o clic otra vez para confirmar el reinicio"
                        : (root.pendingAction === "poweroff"
                            ? "Presioná Enter o clic otra vez para confirmar el apagado"
                            : "Elegí una acción de sesión")
                    renderType: Text.NativeRendering
                    color: root.pendingAction.length > 0 ? Theme.danger : Theme.textSecondary
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Math.round(Theme.sessionFullscreenCardGap * Config.uiScale)

                Repeater {
                    model: root.fullscreenActions

                    Rectangle {
                        id: fsCard
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: root.selectedIndex === fsCard.index
                        readonly property bool isPending: root.pendingAction === fsCard.modelData.id
                        readonly property bool useDanger: fsCard.isPending || (fsCard.modelData.danger && (fsCard.isSelected || fsMouse.containsMouse))

                        implicitWidth: Math.round(Theme.sessionFullscreenCardSize * Config.uiScale)
                        implicitHeight: Math.round(Theme.sessionFullscreenCardSize * Config.uiScale)
                        radius: Theme.radiusLg
                        color: {
                            if (fsCard.isPending)
                                return Theme.dangerSurface;
                            if (fsCard.useDanger)
                                return Theme.dangerSurface;
                            if (fsCard.isSelected || fsMouse.containsMouse)
                                return Theme.sessionFullscreenCardFocusBg;
                            return Theme.sessionFullscreenCardBg;
                        }
                        border.width: (fsCard.isSelected || fsCard.isPending)
                            ? Math.round(Theme.borderWidth * 2)
                            : Theme.borderWidth
                        border.color: {
                            if (fsCard.isPending || fsCard.useDanger)
                                return Theme.dangerBorder;
                            if (fsCard.isSelected || fsMouse.containsMouse)
                                return Theme.surfaceAccent;
                            return Theme.glassBorder;
                        }
                        scale: (fsCard.isSelected || fsMouse.containsMouse) ? 1.04 : 1.0

                        Behavior on scale {
                            NumberAnimation {
                                duration: Theme.animFast
                                easing.type: Easing.OutCubic
                            }
                        }
                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        // Brillo interior superior sutil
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
                            anchors.centerIn: parent
                            spacing: Math.round(Theme.spacingMd * Config.uiScale)

                            IconGlyph {
                                Layout.alignment: Qt.AlignHCenter
                                name: fsCard.modelData.icon
                                size: Math.round(Theme.sessionFullscreenIconSize * Config.uiScale)
                                strokeColor: fsCard.useDanger ? Theme.danger : Theme.textPrimary
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: fsCard.isPending ? "Confirmar" : fsCard.modelData.label
                                renderType: Text.NativeRendering
                                color: fsCard.useDanger ? Theme.danger : Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                font.weight: (fsCard.isSelected || fsCard.isPending) ? Font.DemiBold : Font.Medium
                            }
                        }

                        MouseArea {
                            id: fsMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = fsCard.index
                            onClicked: root.triggerAction(fsCard.modelData.id, fsCard.modelData.needsConfirm)
                        }
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "← → o Tab para navegar · Enter para ejecutar · Esc para cancelar"
                renderType: Text.NativeRendering
                color: Theme.textMuted
                font.family: Theme.monoFamily
                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
            }
        }
    }
}
