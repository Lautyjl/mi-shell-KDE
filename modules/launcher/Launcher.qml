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

    property bool open: false
    property real openProgress: root.open ? 1.0 : 0.0

    Behavior on openProgress {
        NumberAnimation {
            duration: root.open ? Theme.animNormal : Theme.animFast
            easing.type: root.open ? Easing.OutCubic : Easing.InCubic
        }
    }
    // "apps" | "clipboard"
    property string activeTab: "apps"
    property int selectedIndex: 0
    property bool calcFocused: true
    property bool confirmClearClipboard: false

    readonly property var calcResult: {
        if (root.activeTab !== "apps" || !searchInput)
            return null;
        return CalcService.evaluate(searchInput.text);
    }

    readonly property var results: {
        const q = searchInput ? searchInput.text : "";
        if (root.activeTab === "clipboard")
            return ClipboardService.filter(q);
        return AppsService.search(q);
    }

    readonly property int cardWidth: Math.min(
        Math.round(Theme.launcherWidth * Config.uiScale),
        Math.max(Math.round(320 * Config.uiScale), root.width - Math.round(Theme.barMarginHorizontal * 4 * Config.uiScale))
    )
    readonly property int cardHeight: Math.min(
        Math.round(Theme.launcherHeight * Config.uiScale),
        Math.max(Math.round(280 * Config.uiScale), root.height - Math.round(Theme.barMarginVertical * 8 * Config.uiScale))
    )

    function openWithTab(tabName) {
        root.activeTab = (tabName === "clipboard") ? "clipboard" : "apps";
        root.confirmClearClipboard = false;
        root.selectedIndex = 0;
        root.calcFocused = true;
        if (searchInput)
            searchInput.text = "";
        if (root.activeTab === "clipboard")
            ClipboardService.refresh();
        else
            AppsService.refreshUserDesktops();
        root.open = true;
        Qt.callLater(function() {
            searchInput.forceActiveFocus();
            resultsView.positionViewAtBeginning();
        });
    }

    function openLauncher() {
        root.openWithTab("apps");
    }

    function openClipboard() {
        root.openWithTab("clipboard");
    }

    function close() {
        root.open = false;
        root.confirmClearClipboard = false;
    }

    function toggle() {
        if (root.open)
            root.close();
        else
            root.openLauncher();
    }

    function switchTab(tabName) {
        if (root.activeTab === tabName)
            return;
        root.activeTab = tabName;
        root.confirmClearClipboard = false;
        root.selectedIndex = 0;
        root.calcFocused = true;
        if (tabName === "clipboard")
            ClipboardService.refresh();
        resultsView.positionViewAtBeginning();
        Qt.callLater(function() {
            searchInput.forceActiveFocus();
        });
    }

    function moveSelection(delta) {
        const len = root.results.length;
        if (root.calcResult !== null) {
            if (root.calcFocused) {
                if (delta > 0 && len > 0) {
                    root.calcFocused = false;
                    root.selectedIndex = 0;
                    resultsView.positionViewAtIndex(0, ListView.Contain);
                }
                return;
            }
            if (delta < 0 && root.selectedIndex === 0) {
                root.calcFocused = true;
                return;
            }
        }
        if (len === 0)
            return;
        const next = Math.max(0, Math.min(len - 1, root.selectedIndex + delta));
        root.selectedIndex = next;
        resultsView.positionViewAtIndex(next, ListView.Contain);
    }

    function activateCalcResult() {
        if (!root.calcResult)
            return false;
        ClipboardService.copyItem(root.calcResult.copyValue);
        root.close();
        return true;
    }

    function activateSelected() {
        if (root.calcResult && (root.calcFocused || root.results.length === 0)) {
            root.activateCalcResult();
            return;
        }
        const list = root.results;
        if (!list || list.length === 0)
            return;
        const idx = Math.max(0, Math.min(list.length - 1, root.selectedIndex));
        root.activateItem(list[idx]);
    }

    function activateItem(item) {
        if (!item)
            return;
        if (root.activeTab === "clipboard") {
            ClipboardService.copyItem(item.text);
        } else {
            AppsService.launch(item);
        }
        root.close();
    }

    onResultsChanged: {
        if (root.results.length === 0)
            root.selectedIndex = 0;
        else if (root.selectedIndex >= root.results.length)
            root.selectedIndex = root.results.length - 1;
    }

    visible: root.open || root.openProgress > 0.001
    color: Theme.transparent
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mi-shell-launcher"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Fondo semitransparente para cierre al hacer clic afuera (click-away)
    Rectangle {
        anchors.fill: parent
        color: Theme.scrimBackground
        opacity: root.openProgress

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: root.close()
        }
    }

    // Tarjeta principal centrada
    Rectangle {
        id: card
        width: root.cardWidth
        height: root.cardHeight
        anchors.horizontalCenter: parent.horizontalCenter
        y: {
            const preferred = Math.round(Theme.launcherTopOffset * Config.uiScale);
            const maxY = Math.max(Math.round(Theme.spacingLg * Config.uiScale), root.height - height - Math.round(Theme.spacingLg * Config.uiScale));
            return Math.min(preferred, maxY);
        }
        radius: Theme.radiusLg
        color: Theme.glassSurface
        border.width: Theme.borderWidth
        border.color: Theme.glassBorderStrong
        clip: true
        opacity: root.openProgress
        scale: Theme.animationsEnabled ? (0.97 + 0.03 * root.openProgress) : 1.0
        transform: Translate {
            y: Theme.animationsEnabled
                ? Math.round((1.0 - root.openProgress) * -Theme.animSlideOffset * Config.uiScale)
                : 0
        }

        // Evita que los clics dentro de la tarjeta disparen el click-away
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.round(Theme.popupPadding * Config.uiScale)
            spacing: Math.round(Theme.spacingMd * Config.uiScale)

            // Barra superior: pestañas Aplicaciones / Portapapeles + cerrar
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                Rectangle {
                    implicitHeight: Math.round(Theme.pillHeight * Config.uiScale)
                    implicitWidth: Math.round(tabsRow.implicitWidth + Math.round(Theme.spacingXs * 2 * Config.uiScale))
                    radius: Theme.radiusPill
                    color: Theme.glassOverlayBackground
                    border.width: Theme.borderWidth
                    border.color: Theme.glassBorderSubtle

                    RowLayout {
                        id: tabsRow
                        anchors.centerIn: parent
                        spacing: Math.round(2 * Config.uiScale)

                        // Pestaña Aplicaciones
                        Rectangle {
                            readonly property bool isActive: root.activeTab === "apps"
                            implicitHeight: Math.round((Theme.pillHeight - 6) * Config.uiScale)
                            implicitWidth: Math.round(appsTabRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                            radius: Theme.radiusPill
                            color: isActive
                                ? Theme.pillActiveBackground
                                : (appsTabMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)

                            RowLayout {
                                id: appsTabRow
                                anchors.centerIn: parent
                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                LauncherGlyph {
                                    name: "apps"
                                    size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                                    strokeColor: root.activeTab === "apps" ? Theme.textPrimary : Theme.textSecondary
                                }

                                Text {
                                    text: "Aplicaciones"
                                    renderType: Text.NativeRendering
                                    color: root.activeTab === "apps" ? Theme.textPrimary : Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: root.activeTab === "apps" ? Font.DemiBold : Font.Normal
                                }
                            }

                            MouseArea {
                                id: appsTabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchTab("apps")
                            }
                        }

                        // Pestaña Portapapeles
                        Rectangle {
                            readonly property bool isActive: root.activeTab === "clipboard"
                            implicitHeight: Math.round((Theme.pillHeight - 6) * Config.uiScale)
                            implicitWidth: Math.round(clipTabRow.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                            radius: Theme.radiusPill
                            color: isActive
                                ? Theme.pillActiveBackground
                                : (clipTabMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)

                            RowLayout {
                                id: clipTabRow
                                anchors.centerIn: parent
                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                LauncherGlyph {
                                    name: "clipboard"
                                    size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                                    strokeColor: root.activeTab === "clipboard" ? Theme.textPrimary : Theme.textSecondary
                                }

                                Text {
                                    text: "Portapapeles"
                                    renderType: Text.NativeRendering
                                    color: root.activeTab === "clipboard" ? Theme.textPrimary : Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: root.activeTab === "clipboard" ? Font.DemiBold : Font.Normal
                                }
                            }

                            MouseArea {
                                id: clipTabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.switchTab("clipboard")
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Botón limpiar historial (solo visible en pestaña Portapapeles con elementos)
                Rectangle {
                    visible: root.activeTab === "clipboard" && ClipboardService.count > 0
                    implicitHeight: Math.round(26 * Config.uiScale)
                    implicitWidth: Math.round(clearRow.implicitWidth + Math.round(Theme.spacingMd * Config.uiScale))
                    radius: Theme.radiusSm
                    color: root.confirmClearClipboard
                        ? Theme.dangerSurface
                        : (clearMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceElevated)
                    border.width: Theme.borderWidth
                    border.color: root.confirmClearClipboard ? Theme.dangerBorder : Theme.borderSubtle

                    RowLayout {
                        id: clearRow
                        anchors.centerIn: parent
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        LauncherGlyph {
                            name: "trash"
                            size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                            strokeColor: root.confirmClearClipboard ? Theme.danger : Theme.textSecondary
                        }

                        Text {
                            text: root.confirmClearClipboard ? "¿Confirmar?" : "Limpiar"
                            renderType: Text.NativeRendering
                            color: root.confirmClearClipboard ? Theme.danger : Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: root.confirmClearClipboard ? Font.DemiBold : Font.Normal
                        }
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.confirmClearClipboard) {
                                root.confirmClearClipboard = false;
                                ClipboardService.clearHistory();
                            } else {
                                root.confirmClearClipboard = true;
                            }
                            searchInput.forceActiveFocus();
                        }
                    }
                }

                // Contador discreto
                Text {
                    text: String(root.results.length)
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                // Cerrar
                Rectangle {
                    implicitWidth: Math.round(26 * Config.uiScale)
                    implicitHeight: Math.round(26 * Config.uiScale)
                    radius: Theme.radiusSm
                    color: closeMouse.containsMouse ? Theme.surfaceHover : Theme.transparent

                    LauncherGlyph {
                        anchors.centerIn: parent
                        name: "close"
                        size: Math.round((Theme.iconSize - 2) * Config.uiScale)
                        strokeColor: closeMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.close()
                    }
                }
            }

            // Campo de búsqueda
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.round(42 * Config.uiScale)
                radius: Theme.radiusMd
                color: Theme.glassCardBackground
                border.width: Theme.borderWidth
                border.color: searchInput.activeFocus ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                    LauncherGlyph {
                        name: "search"
                        size: Math.round(Theme.iconSize * Config.uiScale)
                        strokeColor: Theme.textMuted
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        TextInput {
                            id: searchInput
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            selectionColor: Theme.surfaceActive
                            selectedTextColor: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeLg * Config.uiScale)
                            clip: true
                            focus: true

                            onTextChanged: {
                                root.selectedIndex = 0;
                                root.calcFocused = true;
                                resultsView.positionViewAtBeginning();
                            }

                            Keys.onEscapePressed: function(event) {
                                root.close();
                                event.accepted = true;
                            }
                            Keys.onUpPressed: function(event) {
                                root.moveSelection(-1);
                                event.accepted = true;
                            }
                            Keys.onDownPressed: function(event) {
                                root.moveSelection(1);
                                event.accepted = true;
                            }
                            Keys.onReturnPressed: function(event) {
                                root.activateSelected();
                                event.accepted = true;
                            }
                            Keys.onEnterPressed: function(event) {
                                root.activateSelected();
                                event.accepted = true;
                            }
                            Keys.onTabPressed: function(event) {
                                root.switchTab(root.activeTab === "apps" ? "clipboard" : "apps");
                                event.accepted = true;
                            }
                            Keys.onBacktabPressed: function(event) {
                                root.switchTab(root.activeTab === "apps" ? "clipboard" : "apps");
                                event.accepted = true;
                            }
                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_PageDown) {
                                    root.moveSelection(6);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_PageUp) {
                                    root.moveSelection(-6);
                                    event.accepted = true;
                                }
                            }
                        }

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: searchInput.text.length === 0
                            text: root.activeTab === "apps"
                                ? "Buscar aplicaciones..."
                                : "Filtrar historial del portapapeles..."
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeLg * Config.uiScale)
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        visible: searchInput.text.length > 0
                        implicitWidth: Math.round(20 * Config.uiScale)
                        implicitHeight: Math.round(20 * Config.uiScale)
                        radius: Theme.radiusPill
                        color: clearSearchMouse.containsMouse ? Theme.surfaceHover : Theme.transparent

                        LauncherGlyph {
                            anchors.centerIn: parent
                            name: "close"
                            size: Math.round(10 * Config.uiScale)
                            strokeColor: clearSearchMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                        }

                        MouseArea {
                            id: clearSearchMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = "";
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // Tarjeta de resultado de calculadora rápida (Fase 9)
            Rectangle {
                id: calcCard
                visible: root.calcResult !== null
                Layout.fillWidth: true
                implicitHeight: Math.round(58 * Config.uiScale)
                radius: Theme.radiusMd
                color: (calcMouse.containsMouse || root.calcFocused) ? Theme.glassCardHoverBackground : Theme.glassCardBackground
                border.width: Theme.borderWidth
                border.color: (calcMouse.containsMouse || root.calcFocused) ? Theme.accentBorder : Theme.glassBorderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                    spacing: Math.round(Theme.spacingMd * Config.uiScale)

                    Rectangle {
                        implicitWidth: Math.round(34 * Config.uiScale)
                        implicitHeight: Math.round(34 * Config.uiScale)
                        radius: Theme.radiusSm
                        color: Theme.accentSubtle
                        border.width: Theme.borderWidth
                        border.color: Theme.accentBorder

                        LauncherGlyph {
                            anchors.centerIn: parent
                            name: "calc"
                            size: Math.round((Theme.iconSize + 2) * Config.uiScale)
                            strokeColor: Theme.surfaceAccent
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: root.calcResult ? ("= " + root.calcResult.formatted) : ""
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.monoFamily
                            font.pixelSize: Math.round((Theme.fontSizeTitle + 3) * Config.uiScale)
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.calcResult ? (root.calcResult.expression + " · Enter o clic para copiar") : ""
                            renderType: Text.NativeRendering
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        implicitWidth: Math.round(calcCopyLabel.implicitWidth + Math.round(Theme.spacingMd * 2 * Config.uiScale))
                        implicitHeight: Math.round(24 * Config.uiScale)
                        radius: Theme.radiusPill
                        color: Theme.accentSubtle
                        border.width: Theme.borderWidth
                        border.color: Theme.accentBorder

                        Text {
                            id: calcCopyLabel
                            anchors.centerIn: parent
                            text: "Copiar"
                            renderType: Text.NativeRendering
                            color: Theme.surfaceAccent
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                            font.weight: Font.DemiBold
                        }
                    }
                }

                MouseArea {
                    id: calcMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activateCalcResult()
                }
            }

            // Lista de resultados
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ListView {
                    id: resultsView
                    anchors.fill: parent
                    clip: true
                    spacing: Math.round(Theme.spacingXs * Config.uiScale)
                    model: root.results
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        id: rowItem
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: index === root.selectedIndex && (root.calcResult === null || !root.calcFocused)
                        readonly property bool isApp: root.activeTab === "apps"
                        readonly property bool isPinned: rowItem.isApp ? Config.isPinned(rowItem.modelData.id) : false

                        width: resultsView.width
                        height: Math.round(Theme.launcherItemHeight * Config.uiScale)
                        radius: Theme.radiusMd
                        color: isSelected
                            ? Theme.surfaceActive
                            : (rowMouse.containsMouse ? Theme.surfaceHover : Theme.transparent)
                        border.width: isSelected ? Theme.borderWidth : 0
                        border.color: Theme.borderStrong

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: {
                                root.calcFocused = false;
                                if (root.selectedIndex !== rowItem.index)
                                    root.selectedIndex = rowItem.index;
                            }
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.RightButton && rowItem.isApp) {
                                    Config.togglePinApp(rowItem.modelData.id);
                                    searchInput.forceActiveFocus();
                                    return;
                                }
                                root.activateItem(rowItem.modelData);
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            spacing: Math.round(Theme.spacingMd * Config.uiScale)

                            // Icono de app (o inicial de respaldo) / número de portapapeles
                            Rectangle {
                                implicitWidth: Math.round(Theme.launcherIconSize * Config.uiScale)
                                implicitHeight: Math.round(Theme.launcherIconSize * Config.uiScale)
                                radius: Theme.radiusSm
                                color: rowItem.isApp && rowItem.modelData.iconSource.length > 0
                                    ? Theme.transparent
                                    : Theme.badgeBackground
                                border.width: rowItem.isApp && rowItem.modelData.iconSource.length > 0
                                    ? 0
                                    : Theme.borderWidth
                                border.color: Theme.borderSubtle

                                IconImage {
                                    anchors.fill: parent
                                    visible: rowItem.isApp && rowItem.modelData.iconSource.length > 0
                                    source: rowItem.isApp ? rowItem.modelData.iconSource : ""
                                    asynchronous: true
                                    mipmap: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !rowItem.isApp || rowItem.modelData.iconSource.length === 0
                                    text: rowItem.isApp
                                        ? rowItem.modelData.initial
                                        : String(rowItem.index + 1)
                                    renderType: Text.NativeRendering
                                    color: rowItem.isSelected ? Theme.textPrimary : Theme.textSecondary
                                    font.family: rowItem.isApp ? Theme.fontFamily : Theme.monoFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }
                            }

                            // Texto principal y secundario
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: rowItem.isApp
                                        ? rowItem.modelData.name
                                        : rowItem.modelData.preview
                                    renderType: Text.NativeRendering
                                    color: Theme.textPrimary
                                    font.family: rowItem.isApp ? Theme.fontFamily : Theme.monoFamily
                                    font.pixelSize: Math.round((rowItem.isApp ? Theme.fontSizeMd : Theme.fontSizeSm) * Config.uiScale)
                                    font.weight: rowItem.isSelected ? Font.DemiBold : Font.Medium
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: rowItem.isApp
                                        ? rowItem.modelData.subtitle.length > 0
                                        : true
                                    text: {
                                        if (rowItem.isApp)
                                            return rowItem.modelData.subtitle;
                                        const lines = rowItem.modelData.lineCount;
                                        const chars = rowItem.modelData.charCount;
                                        return lines > 1
                                            ? `${lines} líneas · ${chars} caracteres`
                                            : `${chars} caracteres`;
                                    }
                                    renderType: Text.NativeRendering
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    elide: Text.ElideRight
                                }
                            }

                            // Etiqueta Flatpak discreta
                            Rectangle {
                                visible: rowItem.isApp && rowItem.modelData.isFlatpak
                                implicitWidth: Math.round(flatpakLabel.implicitWidth + Math.round(Theme.spacingSm * 2 * Config.uiScale))
                                implicitHeight: Math.round(20 * Config.uiScale)
                                radius: Theme.radiusPill
                                color: Theme.badgeBackground
                                border.width: Theme.borderWidth
                                border.color: Theme.borderSubtle

                                Text {
                                    id: flatpakLabel
                                    anchors.centerIn: parent
                                    text: "Flatpak"
                                    renderType: Text.NativeRendering
                                    color: Theme.textSecondary
                                    font.family: Theme.monoFamily
                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                }
                            }

                            // Botón rápido Eliminar elemento individual del portapapeles
                            Rectangle {
                                id: removeClipBtn
                                visible: !rowItem.isApp && (rowItem.isSelected || rowMouse.containsMouse || removeClipMouse.containsMouse)
                                implicitWidth: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                                implicitHeight: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                                radius: Theme.radiusSm
                                color: removeClipMouse.containsMouse ? Theme.dangerSurface : Theme.transparent
                                border.width: removeClipMouse.containsMouse ? Theme.borderWidth : 0
                                border.color: Theme.dangerBorder

                                LauncherGlyph {
                                    anchors.centerIn: parent
                                    name: "close"
                                    size: Math.round((Theme.iconSize - 3) * Config.uiScale)
                                    strokeColor: removeClipMouse.containsMouse ? Theme.danger : Theme.textMuted
                                }

                                MouseArea {
                                    id: removeClipMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ClipboardService.removeItem(rowItem.modelData.index);
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }

                            // Botón rápido Anclar / Desanclar en la barra de tareas
                            Rectangle {
                                id: pinBtn
                                visible: rowItem.isApp && (rowItem.isPinned || rowItem.isSelected || rowMouse.containsMouse || pinMouse.containsMouse)
                                implicitWidth: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                                implicitHeight: Math.round(Theme.launcherPinButtonSize * Config.uiScale)
                                radius: Theme.radiusSm
                                color: pinMouse.containsMouse
                                    ? Theme.surfaceHover
                                    : (rowItem.isPinned ? Theme.surfaceElevated : Theme.transparent)
                                border.width: (pinMouse.containsMouse || rowItem.isPinned) ? Theme.borderWidth : 0
                                border.color: rowItem.isPinned ? Theme.borderStrong : Theme.borderSubtle

                                LauncherGlyph {
                                    anchors.centerIn: parent
                                    name: "pin"
                                    filled: rowItem.isPinned
                                    size: Math.round((Theme.iconSize - 1) * Config.uiScale)
                                    strokeColor: rowItem.isPinned
                                        ? Theme.textPrimary
                                        : (pinMouse.containsMouse ? Theme.textPrimary : Theme.textMuted)
                                }

                                MouseArea {
                                    id: pinMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Config.togglePinApp(rowItem.modelData.id);
                                        searchInput.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }
                }

                // Estado vacío
                Text {
                    anchors.centerIn: parent
                    visible: root.results.length === 0 && root.calcResult === null
                    horizontalAlignment: Text.AlignHCenter
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                    text: {
                        if (root.activeTab === "clipboard") {
                            if (!ClipboardService.available)
                                return "wl-clipboard no está disponible en esta sesión.";
                            return searchInput.text.length > 0
                                ? "Sin coincidencias en el portapapeles."
                                : "El historial del portapapeles está vacío.";
                        }
                        return "No se encontraron aplicaciones.";
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.divider
            }

            // Pie con atajos de teclado
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(Theme.spacingLg * Config.uiScale)

                Text {
                    text: "↑↓ Navegar"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Text {
                    text: root.calcResult !== null
                        ? "Enter Copiar resultado"
                        : (root.activeTab === "apps" ? "Enter Abrir" : "Enter Copiar")
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Text {
                    text: "Tab Cambiar pestaña"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Text {
                    visible: root.activeTab === "apps"
                    text: "Clic der. Anclar"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "Esc Cerrar"
                    renderType: Text.NativeRendering
                    color: Theme.textMuted
                    font.family: Theme.monoFamily
                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                }
            }
        }
    }
}
