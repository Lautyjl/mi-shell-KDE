pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../config"
import "../../services"
import "../../theme"
import "../controlcenter"
import "../hub"

PanelWindow {
    id: root

    property var targetScreen: null
    property var barWindow: null
    property bool open: false
    property string requestedCategory: ""
    property bool pickingAvatar: false
    property string _pickedAvatarPath: ""
    property bool pickingBackupDialog: false
    property string _pickedBackupPath: ""
    property bool pickingWallpaperDir: false
    property string _pickingWallpaperKind: ""
    property string _pickedWallpaperDir: ""
    property string wallpaperDirStatusText: ""
    property bool wallpaperDirStatusError: false
    property string backupStatusText: ""
    property bool backupStatusError: false
    property bool confirmingReset: false
    property string activeCategory: "appearance"
    property real openProgress: root.open ? 1.0 : 0.0

    property bool weatherSearchSubmitted: false
    property string icalDraftUrl: ""
    property string obsDraftPort: String(Config.obsPort)
    property string obsDraftPassword: Config.obsPassword

    signal closeRequested()

    Behavior on openProgress {
        NumberAnimation {
            duration: root.open ? Theme.animNormal : Theme.animFast
            easing.type: Easing.OutCubic
        }
    }

    readonly property var categories: [
        {
            id: "appearance",
            label: "Apariencia",
            icon: "palette",
            description: "Paleta de colores, acento, efecto cristal y transiciones"
        },
        {
            id: "interface",
            label: "Interfaz y Barra",
            icon: "layout",
            description: "Disposición de la barra, dock, reproductor e Isla Dinámica"
        },
        {
            id: "hub",
            label: "Hub y Clima",
            icon: "calendar",
            description: "Clima local, agenda iCal, avisos OSD y notificaciones"
        },
        {
            id: "integrations",
            label: "Integraciones y Fondos",
            icon: "plug",
            description: "Control de OBS Studio y carpetas del selector de fondos"
        }
    ]

    readonly property var currentCategoryMeta: {
        for (let i = 0; i < root.categories.length; i++) {
            if (root.categories[i].id === root.activeCategory)
                return root.categories[i];
        }
        return root.categories[0];
    }

    readonly property var scaleOptions: [
        { label: "0.9", value: 0.9 },
        { label: "1.0", value: 1.0 },
        { label: "1.1", value: 1.1 },
        { label: "1.15", value: 1.15 },
        { label: "1.25", value: 1.25 }
    ]

    readonly property int minFloatingMargin: 2
    readonly property int floatingMarginSpan: 22
    readonly property real normalizedFloatingMargin: Math.max(
        0.0,
        Math.min(1.0, (Config.barFloatingMargin - root.minFloatingMargin) / root.floatingMarginSpan)
    )
    readonly property real minOpacity: 0.4
    readonly property real opacitySpan: 0.6
    readonly property real normalizedOpacity: Math.max(
        0.0,
        Math.min(1.0, (Config.barOpacity - root.minOpacity) / root.opacitySpan)
    )
    readonly property real minPanelOpacity: 0.45
    readonly property real panelOpacitySpan: 0.55
    readonly property real normalizedPanelOpacity: Math.max(
        0.0,
        Math.min(1.0, (Config.panelOpacity - root.minPanelOpacity) / root.panelOpacitySpan)
    )

    readonly property var effectiveScreen: root.targetScreen ? root.targetScreen : (root.barWindow ? root.barWindow.screen : null)
    readonly property int screenW: root.width > 0 ? Math.round(root.width) : (root.effectiveScreen ? Math.round(root.effectiveScreen.width) : 0)
    readonly property int screenH: root.height > 0 ? Math.round(root.height) : (root.effectiveScreen ? Math.round(root.effectiveScreen.height) : 0)
    readonly property int edgePad: Math.round(Theme.spacingLg * Config.uiScale)
    readonly property int cardWidth: Math.min(
        Math.max(Math.round(320 * Config.uiScale), root.screenW - root.edgePad * 2),
        Math.min(
            Math.round(Theme.settingsWidth * Config.uiScale),
            Math.max(Math.round(Theme.settingsMinWidth * Config.uiScale), Math.round(root.screenW * 0.78))
        )
    )
    readonly property int cardHeight: Math.min(
        Math.max(Math.round(280 * Config.uiScale), root.screenH - root.edgePad * 2),
        Math.min(
            Math.round(Theme.settingsHeight * Config.uiScale),
            Math.max(Math.round(Theme.settingsMinHeight * Config.uiScale), Math.round(root.screenH * 0.80))
        )
    )
    readonly property int sidebarWidth: Math.min(
        Math.round(Theme.settingsSidebarWidth * Config.uiScale),
        Math.round(root.cardWidth * 0.34)
    )

    function close() {
        root.closeRequested();
    }

    function selectCategory(catId) {
        if (root.activeCategory === catId)
            return;
        root.activeCategory = catId;
        root.confirmingReset = false;
        settingsFlick.contentY = 0;
    }

    function selectCategoryByOffset(delta) {
        const list = root.categories;
        let idx = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === root.activeCategory) {
                idx = i;
                break;
            }
        }
        const next = Math.max(0, Math.min(list.length - 1, idx + delta));
        root.selectCategory(list[next].id);
    }

    function addWallpaperDirectory(rawDir) {
        const cleaned = Config.normalizeWallpaperDirectory(rawDir);
        if (cleaned.length === 0)
            return;
        const next = (Config.wallpaperDirectories || []).slice();
        if (next.indexOf(cleaned) === -1)
            next.push(cleaned);
        Config.setWallpaperDirectories(next);
        wallpaperDirInput.text = "";
        if (Config.enableWallpaperPicker)
            WallpaperPickerService.refresh();
    }

    function removeWallpaperDirectory(dirToRemove) {
        const current = Config.wallpaperDirectories || [];
        const next = [];
        for (let i = 0; i < current.length; i++) {
            if (current[i] !== dirToRemove)
                next.push(current[i]);
        }
        Config.setWallpaperDirectories(next);
        if (Config.enableWallpaperPicker)
            WallpaperPickerService.refresh();
    }

    function showWallpaperDirStatus(isError, message) {
        root.wallpaperDirStatusError = Boolean(isError);
        root.wallpaperDirStatusText = String(message || "");
        wallpaperDirStatusTimer.restart();
    }

    function openWallpaperDirPicker(kind) {
        if (wallpaperDirPickerProcess.running || root.pickingWallpaperDir || root.pickingAvatar || root.pickingBackupDialog)
            return;
        const targetKind = kind === "video" ? "video" : "image";
        const currentDir = targetKind === "video"
            ? Config.wallpaperVideoDir
            : Config.wallpaperImageDir;
        const title = targetKind === "video"
            ? "Elegir carpeta de fondos animados"
            : "Elegir carpeta de fondos de imagen";
        root._pickingWallpaperKind = targetKind;
        root._pickedWallpaperDir = "";
        root.activeCategory = "integrations";
        root.pickingWallpaperDir = true;
        wallpaperDirPickerProcess.command = [
            "/usr/bin/sh", "-c",
            "cand=\"$1\"; kind=\"$2\"; title=\"$3\"; "
            + "case \"$cand\" in file://*) cand=\"${cand#file://}\" ;; esac; "
            + "case \"$cand\" in \"~\") cand=\"$HOME\" ;; \"~/\"*) cand=\"$HOME/${cand#~/}\" ;; esac; "
            + "if [ -n \"$cand\" ] && [ -d \"$cand\" ]; then dir=\"$cand\"; "
            + "elif [ \"$kind\" = \"video\" ] && [ -d \"$HOME/Vídeos/fondos animados\" ]; then dir=\"$HOME/Vídeos/fondos animados\"; "
            + "elif [ \"$kind\" = \"video\" ] && [ -d \"$HOME/Vídeos\" ]; then dir=\"$HOME/Vídeos\"; "
            + "elif [ \"$kind\" = \"video\" ] && [ -d \"$HOME/Videos\" ]; then dir=\"$HOME/Videos\"; "
            + "elif [ -d \"$HOME/Imágenes\" ]; then dir=\"$HOME/Imágenes\"; "
            + "elif [ -d \"$HOME/Pictures\" ]; then dir=\"$HOME/Pictures\"; "
            + "else dir=\"$HOME\"; fi; "
            + "exec kdialog --getexistingdirectory \"$dir\" --title \"$title\"",
            "--",
            String(currentDir || ""),
            targetKind,
            title
        ];
        Qt.callLater(function() {
            if (root.pickingWallpaperDir && !wallpaperDirPickerProcess.running)
                wallpaperDirPickerProcess.running = true;
        });
    }

    function applyResetDefaults() {
        Config.resetToDefaults();
        profileNameInput.text = Config.profileName;
        root.icalDraftUrl = Config.icalUrl;
        icalUrlInput.text = Config.icalUrl;
        root.obsDraftPort = String(Config.obsPort);
        obsPortInput.text = String(Config.obsPort);
        root.obsDraftPassword = Config.obsPassword;
        obsPasswordInput.text = Config.obsPassword;
        wallpaperDirInput.text = "";
        root.confirmingReset = false;
    }

    function openAvatarPicker() {
        if (avatarPickerProcess.running)
            return;
        root._pickedAvatarPath = "";
        root.pickingAvatar = true;
        avatarPickerProcess.running = true;
    }

    function openExportBackupDialog() {
        if (exportDialogProcess.running || root.pickingBackupDialog || Config.backupBusy)
            return;
        root._pickedBackupPath = "";
        root.pickingBackupDialog = true;
        exportDialogProcess.running = true;
    }

    function openImportBackupDialog() {
        if (importDialogProcess.running || root.pickingBackupDialog || Config.backupBusy)
            return;
        root._pickedBackupPath = "";
        root.pickingBackupDialog = true;
        importDialogProcess.running = true;
    }

    function showBackupStatus(ok, message) {
        root.backupStatusError = !ok;
        root.backupStatusText = String(message || "");
        backupStatusTimer.restart();
    }

    function syncDraftInputsFromConfig() {
        profileNameInput.text = Config.profileName;
        root.icalDraftUrl = Config.icalUrl;
        icalUrlInput.text = Config.icalUrl;
        root.obsDraftPort = String(Config.obsPort);
        obsPortInput.text = String(Config.obsPort);
        root.obsDraftPassword = Config.obsPassword;
        obsPasswordInput.text = Config.obsPassword;
    }

    Timer {
        id: backupStatusTimer
        interval: 6000
        repeat: false
        onTriggered: {
            root.backupStatusText = "";
            root.backupStatusError = false;
        }
    }

    Timer {
        id: wallpaperDirStatusTimer
        interval: 6000
        repeat: false
        onTriggered: {
            root.wallpaperDirStatusText = "";
            root.wallpaperDirStatusError = false;
        }
    }

    Connections {
        target: Config

        function onConfigExportFinished(ok, message) {
            root.showBackupStatus(ok, message);
        }

        function onConfigImportFinished(ok, message) {
            if (ok) {
                root.syncDraftInputsFromConfig();
                if (Config.enableWeather)
                    WeatherService.refresh(true);
                if (Config.enableCalendarEvents)
                    CalendarEventsService.refresh(true);
                if (Config.enableWallpaperPicker)
                    WallpaperPickerService.refresh();
                WallpaperThemeService.refresh(false);
            }
            root.showBackupStatus(ok, message);
        }
    }

    Process {
        id: avatarPickerProcess
        command: [
            "/usr/bin/sh", "-c",
            "dir=\"$HOME/Imágenes\"; [ -d \"$dir\" ] || dir=\"$HOME/Pictures\"; [ -d \"$dir\" ] || dir=\"$HOME\"; exec kdialog --getopenfilename \"$dir\" \"Imágenes (*.png *.jpg *.jpeg *.webp)\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root._pickedAvatarPath = String(this.text || "").trim();
            }
        }
        onExited: function(exitCode) {
            if (exitCode === 0 && root._pickedAvatarPath.length > 0)
                Config.setProfileAvatarPath(root._pickedAvatarPath);
            root._pickedAvatarPath = "";
            root.pickingAvatar = false;
            if (root.open) {
                Qt.callLater(function() {
                    card.forceActiveFocus();
                });
            }
        }
    }

    Process {
        id: exportDialogProcess
        command: [
            "/usr/bin/sh", "-c",
            "exec kdialog --getsavefilename \"$HOME/mi-shell-kde-config.json\" \"JSON (*.json)\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root._pickedBackupPath = String(this.text || "").trim();
            }
        }
        onExited: function(exitCode) {
            const targetPath = root._pickedBackupPath;
            root._pickedBackupPath = "";
            root.pickingBackupDialog = false;
            if (exitCode === 0 && targetPath.length > 0)
                Config.exportConfigToPath(targetPath);
            if (root.open) {
                Qt.callLater(function() {
                    card.forceActiveFocus();
                });
            }
        }
    }

    Process {
        id: importDialogProcess
        command: [
            "/usr/bin/sh", "-c",
            "exec kdialog --getopenfilename \"$HOME\" \"JSON (*.json)\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root._pickedBackupPath = String(this.text || "").trim();
            }
        }
        onExited: function(exitCode) {
            const sourcePath = root._pickedBackupPath;
            root._pickedBackupPath = "";
            root.pickingBackupDialog = false;
            if (exitCode === 0 && sourcePath.length > 0)
                Config.importConfigFromPath(sourcePath);
            if (root.open) {
                Qt.callLater(function() {
                    card.forceActiveFocus();
                });
            }
        }
    }

    Process {
        id: wallpaperDirPickerProcess
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = String(this.text || "").split(/\r?\n/);
                let picked = "";
                for (let i = 0; i < lines.length; i++) {
                    const candidate = lines[i].trim();
                    if (candidate.length > 0) {
                        picked = candidate;
                        break;
                    }
                }
                root._pickedWallpaperDir = picked;
            }
        }
        onExited: function(exitCode) {
            const pickedRaw = root._pickedWallpaperDir;
            const kind = root._pickingWallpaperKind;
            root._pickedWallpaperDir = "";
            root._pickingWallpaperKind = "";
            root.pickingWallpaperDir = false;
            if (exitCode === 0 && pickedRaw.length > 0) {
                const cleanPath = Config.normalizeWallpaperDirectory(pickedRaw);
                if (cleanPath.length > 0) {
                    const saved = kind === "video"
                        ? Config.setWallpaperVideoDir(cleanPath)
                        : Config.setWallpaperImageDir(cleanPath);
                    if (saved) {
                        if (Config.enableWallpaperPicker)
                            WallpaperPickerService.refresh();
                        root.showWallpaperDirStatus(
                            false,
                            (kind === "video" ? "Carpeta de fondos animados aplicada: " : "Carpeta de fondos de imagen aplicada: ") + cleanPath
                        );
                    } else {
                        root.showWallpaperDirStatus(true, "La carpeta seleccionada no es válida.");
                    }
                } else {
                    root.showWallpaperDirStatus(true, "La carpeta seleccionada no es válida.");
                }
            }
            root.activeCategory = "integrations";
            if (root.open) {
                Qt.callLater(function() {
                    card.forceActiveFocus();
                });
            }
        }
    }

    screen: root.effectiveScreen
    visible: root.effectiveScreen !== null && !root.pickingAvatar && !root.pickingBackupDialog && !root.pickingWallpaperDir && (root.open || root.openProgress > 0.001)
    color: Theme.transparent
    exclusionMode: ExclusionMode.Ignore

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "mi-shell-settings"
    WlrLayershell.keyboardFocus: (root.open && !root.pickingAvatar && !root.pickingBackupDialog && !root.pickingWallpaperDir) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    onRequestedCategoryChanged: {
        if (root.open && root.requestedCategory.length > 0)
            root.selectCategory(root.requestedCategory);
    }

    onEffectiveScreenChanged: {
        if (!root.effectiveScreen && root.open)
            root.closeRequested();
    }

    onOpenChanged: {
        if (root.open) {
            root.confirmingReset = false;
            root.weatherSearchSubmitted = false;
            profileNameInput.text = Config.profileName;
            root.icalDraftUrl = Config.icalUrl;
            icalUrlInput.text = Config.icalUrl;
            root.obsDraftPort = String(Config.obsPort);
            obsPortInput.text = String(Config.obsPort);
            root.obsDraftPassword = Config.obsPassword;
            obsPasswordInput.text = Config.obsPassword;
            wallpaperDirInput.text = "";
            if (root.requestedCategory.length > 0)
                root.selectCategory(root.requestedCategory);
            KdeThemeService.refresh();
            WallpaperThemeService.refresh(false);
            if (Config.enableNotifications)
                NotificationService.refreshDaemonStatus();
            settingsFlick.contentY = 0;
            Qt.callLater(function() {
                card.forceActiveFocus();
            });
        } else {
            root.confirmingReset = false;
            root.weatherSearchSubmitted = false;
            WeatherService.clearSearch();
        }
    }

    // Fondo oscuro cristalino clicable para cerrar
    Rectangle {
        anchors.fill: parent
        color: Theme.settingsBackdrop
        opacity: root.openProgress

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: root.closeRequested()
        }
    }

    // Ventana principal centrada (2 columnas: categorías + contenido)
    Rectangle {
        id: card

        width: root.cardWidth
        height: root.cardHeight
        x: Math.round((root.screenW - width) / 2)
        y: Math.round((root.screenH - height) / 2)
        radius: Theme.radiusLg
        color: Theme.settingsCardBg
        border.width: Theme.borderWidth
        border.color: Theme.settingsCardBorder
        focus: true
        clip: true
        opacity: root.openProgress
        scale: Theme.animationsEnabled ? (0.97 + 0.03 * root.openProgress) : 1.0
        transform: Translate {
            y: Theme.animationsEnabled
                ? Math.round((1.0 - root.openProgress) * Theme.animSlideOffset * Config.uiScale)
                : 0
        }

        // Brillo hairline interior superior consistente con Launcher y Hub
        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: Theme.borderWidth
            anchors.left: parent.left
            anchors.leftMargin: parent.radius
            anchors.right: parent.right
            anchors.rightMargin: parent.radius
            height: Theme.borderWidth
            color: Theme.settingsCardInnerTop
            z: 5
        }

        Keys.onEscapePressed: {
            if (root.confirmingReset)
                root.confirmingReset = false;
            else
                root.closeRequested();
        }

        Keys.onUpPressed: function(event) {
            if (card.activeFocus) {
                root.selectCategoryByOffset(-1);
                event.accepted = true;
            }
        }

        Keys.onDownPressed: function(event) {
            if (card.activeFocus) {
                root.selectCategoryByOffset(1);
                event.accepted = true;
            }
        }

        // Evita que los clics dentro de la ventana cierren el panel y devuelve el foco si no es un input
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: card.forceActiveFocus()
        }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // === BARRA LATERAL IZQUIERDA ===
            Rectangle {
                Layout.preferredWidth: root.sidebarWidth
                Layout.fillHeight: true
                color: Theme.settingsSidebarBackground

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    // Cabecera de la barra lateral
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(Theme.settingsHeaderHeight * Config.uiScale)
                        Layout.leftMargin: Math.round(Theme.spacingLg * Config.uiScale)
                        Layout.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        spacing: Math.round(Theme.spacingMd * Config.uiScale)

                        Rectangle {
                            implicitWidth: Math.round(Theme.settingsIconBadgeSize * Config.uiScale)
                            implicitHeight: Math.round(Theme.settingsIconBadgeSize * Config.uiScale)
                            radius: Theme.radiusSm
                            color: Theme.accentSubtle
                            border.width: Theme.borderWidth
                            border.color: Theme.accentBorder

                            ControlGlyph {
                                anchors.centerIn: parent
                                name: "settings"
                                size: Math.round((Theme.iconSize + 1) * Config.uiScale)
                                strokeColor: Theme.surfaceAccent
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: "Configuración"
                                renderType: Text.NativeRendering
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeLg * Config.uiScale)
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "Guardado automático"
                                renderType: Text.NativeRendering
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                elide: Text.ElideRight
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        Layout.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        implicitHeight: Theme.borderWidth
                        color: Theme.divider
                    }

                    // Lista de categorías
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        Layout.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        Layout.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                        Repeater {
                            model: root.categories

                            Rectangle {
                                id: navItem
                                required property var modelData
                                readonly property bool selected: root.activeCategory === navItem.modelData.id

                                Layout.fillWidth: true
                                implicitHeight: Math.round(Theme.settingsNavItemHeight * Config.uiScale)
                                radius: Theme.radiusSm
                                color: navItem.selected
                                    ? Theme.accentSubtle
                                    : (navMouse.containsMouse ? Theme.settingsRowHover : Theme.transparent)
                                border.width: Theme.borderWidth
                                border.color: navItem.selected ? Theme.accentBorder : Theme.transparent

                                Behavior on color {
                                    ColorAnimation { duration: Theme.animFast }
                                }
                                Behavior on border.color {
                                    ColorAnimation { duration: Theme.animFast }
                                }

                                // Indicador vertical de acento en la pestaña activa
                                Rectangle {
                                    visible: navItem.selected
                                    anchors.left: parent.left
                                    anchors.leftMargin: Math.round(4 * Config.uiScale)
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.round(Theme.settingsIndicatorWidth * Config.uiScale)
                                    height: Math.round(Theme.settingsIndicatorHeight * Config.uiScale)
                                    radius: Theme.radiusPill
                                    color: Theme.surfaceAccent
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(14 * Config.uiScale)
                                    anchors.rightMargin: Math.round(10 * Config.uiScale)
                                    spacing: Math.round(Theme.spacingMd * Config.uiScale)

                                    ControlGlyph {
                                        name: navItem.modelData.icon
                                        size: Math.round(Theme.iconSize * Config.uiScale)
                                        strokeColor: navItem.selected
                                            ? Theme.surfaceAccent
                                            : (navMouse.containsMouse ? Theme.textPrimary : Theme.textMuted)
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: navItem.modelData.label
                                        renderType: Text.NativeRendering
                                        color: navItem.selected
                                            ? Theme.textPrimary
                                            : (navMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeMd * Config.uiScale)
                                        font.weight: navItem.selected ? Font.DemiBold : Font.Medium
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: navMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.selectCategory(navItem.modelData.id);
                                        card.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillHeight: true
                    }

                    // Pie de barra lateral: Restaurar valores en 2 pasos
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        Layout.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                        implicitHeight: Theme.borderWidth
                        color: Theme.divider
                    }

                    Item {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(
                            (root.confirmingReset ? resetConfirmBox.implicitHeight : resetTriggerBtn.implicitHeight)
                            + Math.round(Theme.spacingMd * Config.uiScale) * 2
                        )

                        // Botón discreto inicial
                        Rectangle {
                            id: resetTriggerBtn
                            visible: !root.confirmingReset
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            implicitHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                            radius: Theme.radiusSm
                            color: resetTriggerMouse.containsMouse ? Theme.settingsRowHover : Theme.transparent
                            border.width: Theme.borderWidth
                            border.color: resetTriggerMouse.containsMouse ? Theme.glassBorderSubtle : Theme.transparent

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                ControlGlyph {
                                    name: "refresh"
                                    size: Math.round(12 * Config.uiScale)
                                    strokeColor: resetTriggerMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                                }

                                Text {
                                    text: "Restaurar valores"
                                    renderType: Text.NativeRendering
                                    color: resetTriggerMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                id: resetTriggerMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.confirmingReset = true
                            }
                        }

                        // Confirmación en dos pasos para evitar reseteos accidentales
                        Rectangle {
                            id: resetConfirmBox
                            visible: root.confirmingReset
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                            implicitHeight: Math.round(resetConfirmCol.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                            radius: Theme.radiusSm
                            color: Theme.dangerSurface
                            border.width: Theme.borderWidth
                            border.color: Theme.dangerBorder

                            ColumnLayout {
                                id: resetConfirmCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Math.round(Theme.spacingSm * Config.uiScale)
                                spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "¿Restaurar todo?"
                                    renderType: Text.NativeRendering
                                    color: Theme.danger
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                    font.weight: Font.DemiBold
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                    SettingsButton {
                                        Layout.fillWidth: true
                                        buttonHeight: Math.round(28 * Config.uiScale)
                                        text: "Cancelar"
                                        onClicked: root.confirmingReset = false
                                    }

                                    SettingsButton {
                                        Layout.fillWidth: true
                                        buttonHeight: Math.round(28 * Config.uiScale)
                                        text: "Confirmar"
                                        danger: true
                                        onClicked: root.applyResetDefaults()
                                    }
                                }
                            }
                        }
                    }
                }

                // Separador vertical entre barra lateral y contenido
                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Theme.borderWidth
                    color: Theme.divider
                }
            }

            // === PANEL DERECHO (ENCABEZADO FIJO + CONTENIDO CON RESPIRO) ===
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Encabezado fijo de la categoría actual
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(Theme.settingsHeaderHeight * Config.uiScale)
                    Layout.leftMargin: Math.round(Theme.spacingLg * Config.uiScale + Theme.spacingSm * Config.uiScale)
                    Layout.rightMargin: Math.round(Theme.spacingLg * Config.uiScale)
                    spacing: Math.round(Theme.spacingMd * Config.uiScale)

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(2 * Config.uiScale)

                        Text {
                            Layout.fillWidth: true
                            text: root.currentCategoryMeta.label
                            renderType: Text.NativeRendering
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.settingsTitleSize * Config.uiScale)
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: root.currentCategoryMeta.description
                            renderType: Text.NativeRendering
                            color: Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                            elide: Text.ElideRight
                        }
                    }

                    // Botón × de cierre
                    Rectangle {
                        implicitWidth: Math.round(30 * Config.uiScale)
                        implicitHeight: Math.round(30 * Config.uiScale)
                        radius: Theme.radiusSm
                        color: closeMouse.containsMouse ? Theme.surfaceHover : Theme.transparent
                        border.width: Theme.borderWidth
                        border.color: closeMouse.containsMouse ? Theme.glassBorderSubtle : Theme.transparent

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        ControlGlyph {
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
                    implicitHeight: Theme.borderWidth
                    color: Theme.divider
                }

                // Área scrolleable de tarjetas
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Flickable {
                        id: settingsFlick
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(Theme.spacingLg * Config.uiScale + Theme.spacingSm * Config.uiScale)
                        anchors.rightMargin: Math.round(Theme.spacingLg * Config.uiScale)
                        clip: true
                        interactive: contentHeight > height
                        contentWidth: width
                        contentHeight: contentCol.implicitHeight + Math.round(Theme.spacingLg * Config.uiScale) * 2
                        boundsBehavior: Flickable.StopAtBounds

                        ColumnLayout {
                            id: contentCol
                            y: Math.round(Theme.spacingLg * Config.uiScale)
                            width: settingsFlick.width - (settingsFlick.contentHeight > settingsFlick.height
                                ? Math.round((Theme.settingsScrollBarWidth + Theme.spacingMd) * Config.uiScale)
                                : 0)
                            spacing: Math.round(Theme.spacingLg * Config.uiScale)

                            // =========================================================
                            // CATEGORÍA 1: APARIENCIA
                            // =========================================================
                            ColumnLayout {
                                visible: root.activeCategory === "appearance"
                                Layout.fillWidth: true
                                spacing: Math.round(Theme.spacingLg * Config.uiScale)

                                SettingsCard {
                                    title: "Paleta y color de acento"
                                    badgeText: Theme.activePalette.label

                                    // Paleta de colores (incluye Dinámica desde el fondo)
                                    SettingsRow {
                                        title: "Paleta de colores"
                                        description: "Elegí un esquema predefinido o extraé los tonos desde tu fondo de pantalla"
                                        stackContent: true
                                        hoverable: false

                                        Flow {
                                            Layout.fillWidth: true
                                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                            Repeater {
                                                model: Theme.colorPresets

                                                Rectangle {
                                                    id: presetBtn
                                                    required property var modelData
                                                    readonly property bool selected: Config.colorPreset === presetBtn.modelData.id

                                                    implicitHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                    implicitWidth: Math.round(presetRow.implicitWidth + Math.round(20 * Config.uiScale))
                                                    radius: Theme.radiusPill
                                                    color: presetBtn.selected
                                                        ? Theme.accentSubtle
                                                        : (presetMouse.containsMouse ? Theme.surfaceHover : Theme.glassOverlayBackground)
                                                    border.width: Theme.borderWidth
                                                    border.color: presetBtn.selected
                                                        ? Theme.accentBorder
                                                        : (presetMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle)

                                                    Behavior on color {
                                                        ColorAnimation { duration: Theme.animFast }
                                                    }
                                                    Behavior on border.color {
                                                        ColorAnimation { duration: Theme.animFast }
                                                    }

                                                    RowLayout {
                                                        id: presetRow
                                                        anchors.centerIn: parent
                                                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                                        // Muestra dual: fondo + acento
                                                        Item {
                                                            implicitWidth: Math.round((Theme.settingsSwatchSize + 6) * Config.uiScale)
                                                            implicitHeight: Math.round((Theme.settingsSwatchSize - 2) * Config.uiScale)

                                                            Rectangle {
                                                                width: Math.round((Theme.settingsSwatchSize - 2) * Config.uiScale)
                                                                height: width
                                                                radius: Theme.radiusPill
                                                                color: presetBtn.modelData.background
                                                                border.width: Theme.borderWidth
                                                                border.color: Theme.glassBorderStrong
                                                                anchors.left: parent.left
                                                                anchors.verticalCenter: parent.verticalCenter
                                                            }

                                                            Rectangle {
                                                                width: Math.round((Theme.settingsSwatchSize - 2) * Config.uiScale)
                                                                height: width
                                                                radius: Theme.radiusPill
                                                                color: presetBtn.modelData.accent
                                                                border.width: Theme.borderWidth
                                                                border.color: Theme.glassBorderStrong
                                                                anchors.right: parent.right
                                                                anchors.verticalCenter: parent.verticalCenter
                                                            }
                                                        }

                                                        Text {
                                                            text: presetBtn.modelData.label
                                                            renderType: Text.NativeRendering
                                                            color: presetBtn.selected ? Theme.textPrimary : Theme.textSecondary
                                                            font.family: Theme.fontFamily
                                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                            font.weight: presetBtn.selected ? Font.DemiBold : Font.Normal
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: presetMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (presetBtn.modelData.id === "dynamic")
                                                                WallpaperThemeService.refresh(false);
                                                            Config.setColorPreset(presetBtn.modelData.id);
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Vista previa de muestras dinámicas y botón Reanalizar fondo
                                        Rectangle {
                                            visible: Config.colorPreset === "dynamic"
                                            Layout.fillWidth: true
                                            implicitHeight: Math.round(dynamicBoxRow.implicitHeight + Math.round(Theme.spacingMd * Config.uiScale) * 2)
                                            radius: Theme.radiusSm
                                            color: Theme.glassOverlayBackground
                                            border.width: Theme.borderWidth
                                            border.color: Theme.glassBorderSubtle

                                            RowLayout {
                                                id: dynamicBoxRow
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.margins: Math.round(Theme.spacingMd * Config.uiScale)
                                                spacing: Math.round(Theme.spacingMd * Config.uiScale)

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: {
                                                            if (WallpaperThemeService.analyzing)
                                                                return "Analizando fondo de pantalla...";
                                                            if (WallpaperThemeService.errorMessage.length > 0)
                                                                return WallpaperThemeService.errorMessage;
                                                            if (WallpaperThemeService.hasPalette)
                                                                return WallpaperThemeService.sourceTypeLabel + ": " + WallpaperThemeService.sourceName;
                                                            return "Sin fondo analizado todavía";
                                                        }
                                                        renderType: Text.NativeRendering
                                                        color: WallpaperThemeService.errorMessage.length > 0
                                                            ? Theme.danger
                                                            : Theme.textSecondary
                                                        font.family: Theme.fontFamily
                                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                        elide: Text.ElideRight
                                                    }

                                                    RowLayout {
                                                        spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                                        Repeater {
                                                            model: [
                                                                WallpaperThemeService.backgroundHex,
                                                                WallpaperThemeService.surfaceHex,
                                                                WallpaperThemeService.surfaceElevatedHex,
                                                                WallpaperThemeService.accentHex,
                                                                WallpaperThemeService.accentSoftHex,
                                                                WallpaperThemeService.textPrimaryHex
                                                            ]

                                                            Rectangle {
                                                                required property string modelData
                                                                implicitWidth: Math.round(Theme.settingsSwatchSize * Config.uiScale)
                                                                implicitHeight: Math.round(Theme.settingsSwatchSize * Config.uiScale)
                                                                radius: Theme.radiusPill
                                                                color: modelData
                                                                border.width: Theme.borderWidth
                                                                border.color: Theme.glassBorderStrong
                                                            }
                                                        }

                                                        Text {
                                                            Layout.leftMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                                            text: WallpaperThemeService.accentHex
                                                            renderType: Text.NativeRendering
                                                            color: Theme.textMuted
                                                            font.family: Theme.monoFamily
                                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                        }
                                                    }
                                                }

                                                SettingsButton {
                                                    iconName: "refresh"
                                                    text: WallpaperThemeService.analyzing ? "Analizando..." : "Reanalizar fondo"
                                                    busy: WallpaperThemeService.analyzing
                                                    onClicked: WallpaperThemeService.refresh(true)
                                                }
                                            }
                                        }
                                    }

                                    // Sincronizar color de énfasis de KDE Plasma
                                    SettingsRow {
                                        title: "Sincronizar color de énfasis de KDE"
                                        description: KdeThemeService.hasAccent
                                            ? `Detectado en KDE: ${KdeThemeService.accentHex} (solo acento)`
                                            : "No se detectó color de énfasis en kdeglobals"
                                        descriptionMono: KdeThemeService.hasAccent
                                        showDivider: false

                                        Rectangle {
                                            visible: KdeThemeService.hasAccent
                                            implicitWidth: Math.round(Theme.settingsSwatchSize * Config.uiScale)
                                            implicitHeight: Math.round(Theme.settingsSwatchSize * Config.uiScale)
                                            radius: Theme.radiusPill
                                            color: KdeThemeService.accentColor
                                            border.width: Theme.borderWidth
                                            border.color: Theme.glassBorderStrong
                                        }

                                        SettingsSwitch {
                                            checked: Config.syncKdeAccent
                                            onToggled: function(nextValue) {
                                                if (nextValue)
                                                    KdeThemeService.refresh();
                                                Config.setSyncKdeAccent(nextValue);
                                            }
                                        }
                                    }
                                }

                                SettingsCard {
                                    title: "Modo Glass y transparencias"

                                    SettingsRow {
                                        title: "Opacidad de la barra"
                                        description: "Controla qué tanto se deja ver el fondo detrás de la barra principal"

                                        ControlSlider {
                                            Layout.preferredWidth: Math.round(Theme.settingsSliderWidth * Config.uiScale)
                                            value: root.normalizedOpacity
                                            onValueEdited: function(newVal) {
                                                Config.setBarOpacity(root.minOpacity + newVal * root.opacitySpan);
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: Math.round(Theme.settingsValueBadgeWidth * Config.uiScale)
                                            implicitHeight: Math.round(24 * Config.uiScale)
                                            radius: Theme.radiusSm
                                            color: Theme.settingsBadgeBg

                                            Text {
                                                anchors.centerIn: parent
                                                text: `${Math.round(Config.barOpacity * 100)}%`
                                                renderType: Text.NativeRendering
                                                color: Theme.textPrimary
                                                font.family: Theme.monoFamily
                                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Transparencia de paneles y popups"
                                        description: "Aplica efecto cristal a popups, tarjetas y overlays"
                                        showDivider: false

                                        ControlSlider {
                                            Layout.preferredWidth: Math.round(Theme.settingsSliderWidth * Config.uiScale)
                                            value: root.normalizedPanelOpacity
                                            onValueEdited: function(newVal) {
                                                Config.setPanelOpacity(root.minPanelOpacity + newVal * root.panelOpacitySpan);
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: Math.round(Theme.settingsValueBadgeWidth * Config.uiScale)
                                            implicitHeight: Math.round(24 * Config.uiScale)
                                            radius: Theme.radiusSm
                                            color: Theme.settingsBadgeBg

                                            Text {
                                                anchors.centerIn: parent
                                                text: `${Math.round(Config.panelOpacity * 100)}%`
                                                renderType: Text.NativeRendering
                                                color: Theme.textPrimary
                                                font.family: Theme.monoFamily
                                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            }
                                        }
                                    }
                                }

                                SettingsCard {
                                    title: "Movimiento y escritorio"

                                    SettingsRow {
                                        title: "Animaciones de la shell"
                                        description: "Velocidad de apertura, cierres y transiciones de estado"

                                        SettingsSegmented {
                                            model: [
                                                { label: "Fluida", value: "smooth" },
                                                { label: "Rápida", value: "snappy" },
                                                { label: "Ninguna", value: "none" }
                                            ]
                                            currentValue: Config.animationPreset
                                            onOptionSelected: function(val) { Config.setAnimationPreset(val); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Efectos de ventanas de KDE"
                                        description: "Animaciones de maximizar, minimizar y compositor KWin"
                                        showDivider: false

                                        SettingsButton {
                                            text: "Abrir"
                                            onClicked: {
                                                root.closeRequested();
                                                SystemService.openKdeEffects();
                                            }
                                        }
                                    }
                                }

                                SettingsCard {
                                    title: "Respaldo de configuración"

                                    SettingsRow {
                                        title: "Exportar o importar ajustes"
                                        description: "Guardá una copia en JSON de todas tus preferencias o restaurá un respaldo previo"
                                        showDivider: false

                                        SettingsButton {
                                            iconName: "export"
                                            text: exportDialogProcess.running ? "Abriendo..." : "Exportar"
                                            busy: exportDialogProcess.running || Config.backupBusy
                                            onClicked: root.openExportBackupDialog()
                                        }

                                        SettingsButton {
                                            iconName: "import"
                                            text: importDialogProcess.running ? "Abriendo..." : "Importar"
                                            busy: importDialogProcess.running || Config.backupBusy
                                            onClicked: root.openImportBackupDialog()
                                        }
                                    }

                                    Text {
                                        visible: root.backupStatusText.length > 0
                                        Layout.fillWidth: true
                                        Layout.leftMargin: Math.round(Theme.spacingLg * Config.uiScale)
                                        Layout.rightMargin: Math.round(Theme.spacingLg * Config.uiScale)
                                        Layout.bottomMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                        wrapMode: Text.WordWrap
                                        text: root.backupStatusText
                                        renderType: Text.NativeRendering
                                        color: root.backupStatusError ? Theme.danger : Theme.surfaceAccent
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    }
                                }
                            }

                            // =========================================================
                            // CATEGORÍA 2: INTERFAZ Y BARRA
                            // =========================================================
                            ColumnLayout {
                                visible: root.activeCategory === "interface"
                                Layout.fillWidth: true
                                spacing: Math.round(Theme.spacingLg * Config.uiScale)

                                SettingsCard {
                                    title: "Barra principal"

                                    SettingsRow {
                                        title: "Posición de la barra"
                                        description: "Ubicación en el borde superior o inferior de la pantalla"

                                        SettingsSegmented {
                                            model: [
                                                { label: "Arriba", value: "top" },
                                                { label: "Abajo", value: "bottom" }
                                            ]
                                            currentValue: Config.barPosition
                                            onOptionSelected: function(val) { Config.setBarPosition(val); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Estilo de barra"
                                        description: "Pegada al borde o separada con esquinas redondeadas"

                                        SettingsSegmented {
                                            model: [
                                                { label: "Acoplada", value: "docked" },
                                                { label: "Flotante", value: "floating" }
                                            ]
                                            currentValue: Config.barStyle
                                            onOptionSelected: function(val) { Config.setBarStyle(val); }
                                        }
                                    }

                                    SettingsRow {
                                        visible: Config.barStyle === "floating"
                                        title: "Margen flotante"
                                        description: "Separación entre la barra y el borde del monitor"

                                        ControlSlider {
                                            Layout.preferredWidth: Math.round(Theme.settingsSliderWidth * Config.uiScale)
                                            value: root.normalizedFloatingMargin
                                            onValueEdited: function(newVal) {
                                                Config.setBarFloatingMargin(root.minFloatingMargin + newVal * root.floatingMarginSpan);
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: Math.round(Theme.settingsValueBadgeWidth * Config.uiScale)
                                            implicitHeight: Math.round(24 * Config.uiScale)
                                            radius: Theme.radiusSm
                                            color: Theme.settingsBadgeBg

                                            Text {
                                                anchors.centerIn: parent
                                                text: `${Config.barFloatingMargin} px`
                                                renderType: Text.NativeRendering
                                                color: Theme.textPrimary
                                                font.family: Theme.monoFamily
                                                font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                            }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Escala de interfaz"
                                        description: "Multiplicador global para textos, iconos y espaciados"
                                        showDivider: false

                                        SettingsSegmented {
                                            model: root.scaleOptions
                                            currentValue: Config.uiScale
                                            monoFont: true
                                            onOptionSelected: function(val) { Config.setUiScale(val); }
                                        }
                                    }
                                }

                                SettingsCard {
                                    title: "Elementos de la barra"

                                    SettingsRow {
                                        title: "Apps en barra"
                                        description: "Aplicaciones ancladas y tareas abiertas"

                                        SettingsSwitch {
                                            checked: Config.barShowPinnedApps
                                            onToggled: function(nextValue) { Config.setBarShowPinnedApps(nextValue); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Clic del medio en barra de tareas"
                                        description: "Acción al presionar la rueda sobre una app o ventana"

                                        SettingsSegmented {
                                            model: [
                                                { label: "Nueva instancia", value: "new-instance" },
                                                { label: "Cerrar ventana", value: "close" }
                                            ]
                                            currentValue: Config.taskbarMiddleClickAction
                                            onOptionSelected: function(val) { Config.setTaskbarMiddleClickAction(val); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Bandeja del sistema"
                                        description: "Iconos de apps en segundo plano y menú contextual"
                                        showDivider: false

                                        SettingsSwitch {
                                            checked: Config.barShowTray
                                            onToggled: function(nextValue) { Config.setBarShowTray(nextValue); }
                                        }
                                    }
                                }

                                SettingsCard {
                                    title: "Reproductor de música"

                                    SettingsRow {
                                        title: "Cápsula de música"
                                        description: "Control MPRIS compacto cuando hay reproducción"

                                        SettingsSwitch {
                                            checked: Config.barShowMedia
                                            onToggled: function(nextValue) { Config.setBarShowMedia(nextValue); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Ecualizador de música"
                                        description: AudioVisualizerService.available
                                            ? "Onda en vivo con cava solo mientras suena música"
                                            : "cava no detectado en el sistema"
                                        descriptionColor: AudioVisualizerService.available ? Theme.textSecondary : Theme.danger

                                        SettingsSwitch {
                                            checked: Config.enableMusicVisualizer
                                            onToggled: function(nextValue) { Config.setEnableMusicVisualizer(nextValue); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Modo del reproductor"
                                        description: "Diseño visual del popup al controlar la música"
                                        showDivider: false

                                        SettingsSegmented {
                                            model: [
                                                { label: "Clásico", value: "classic" },
                                                { label: "Ondas", value: "waves" }
                                            ]
                                            currentValue: Config.musicPopupMode
                                            onOptionSelected: function(val) { Config.setMusicPopupMode(val); }
                                        }
                                    }
                                }

                                SettingsCard {
                                    title: "Dock, Isla Dinámica y sesión"

                                    SettingsRow {
                                        title: "Dock flotante"
                                        description: "Muestra el dock independiente además de la barra"

                                        SettingsSwitch {
                                            checked: Config.enableDock
                                            onToggled: function(nextValue) { Config.setEnableDock(nextValue); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Auto-ocultar dock"
                                        description: Config.enableDock
                                            ? "Oculta el dock hasta acercar el cursor al borde"
                                            : "Activá el dock para configurar esta opción"
                                        dimmed: !Config.enableDock

                                        SettingsSwitch {
                                            enabled: Config.enableDock
                                            checked: Config.dockAutoHide
                                            onToggled: function(nextValue) { Config.setDockAutoHide(nextValue); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Isla Dinámica"
                                        description: "Cápsula arriba-centro (luce mejor con la barra abajo)"

                                        SettingsSwitch {
                                            checked: Config.enableDynamicIsland
                                            onToggled: function(nextValue) { Config.setEnableDynamicIsland(nextValue); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Estilo de menú de sesión"
                                        description: "Menú desplegable compacto o vista centrada a pantalla completa"

                                        SettingsSegmented {
                                            model: [
                                                { label: "Compacto", value: "compact" },
                                                { label: "Pantalla completa", value: "fullscreen" }
                                            ]
                                            currentValue: Config.sessionMenuStyle
                                            onOptionSelected: function(val) { Config.setSessionMenuStyle(val); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Estilo del Launcher"
                                        description: "Alterná entre cuadrícula de iconos o lista con panel de detalle (también desde Ajustes rápidos)"

                                        SettingsSegmented {
                                            model: [
                                                { label: "Cuadrícula", value: "grid" },
                                                { label: "Lista", value: "list" }
                                            ]
                                            currentValue: Config.launcherLayout
                                            onOptionSelected: function(val) { Config.setLauncherLayout(val); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Estilo del menú de aplicaciones"
                                        description: "Mostrá el Launcher centrado o anclado en la esquina inferior izquierda estilo KDE"
                                        stackContent: true
                                        hoverable: false
                                        showDivider: false

                                        SettingsSegmented {
                                            model: [
                                                { label: "Centrado", value: "center" },
                                                { label: "Esquina inferior izquierda (estilo KDE)", value: "kde" }
                                            ]
                                            currentValue: Config.launcherStyle
                                            onOptionSelected: function(val) { Config.setLauncherStyle(val); }
                                        }
                                    }
                                }
                            }

                            // =========================================================
                            // CATEGORÍA 3: HUB Y CLIMA
                            // =========================================================
                            ColumnLayout {
                                visible: root.activeCategory === "hub"
                                Layout.fillWidth: true
                                spacing: Math.round(Theme.spacingLg * Config.uiScale)

                                SettingsCard {
                                    title: "Perfil del Hub"

                                    SettingsRow {
                                        title: "Mostrar perfil en el Hub"
                                        description: Config.showHubProfile
                                            ? `${SystemService.effectiveProfileName} · ${SystemService.profileUserHostText}`
                                            : "Oculto en la cabecera del Hub Central"

                                        SettingsSwitch {
                                            checked: Config.showHubProfile
                                            onToggled: function(nextValue) { Config.setShowHubProfile(nextValue); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Nombre visible"
                                        description: "Dejalo vacío para usar el nombre del usuario del sistema"
                                        dimmed: !Config.showHubProfile
                                        stackContent: true
                                        hoverable: false

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: false
                                            Layout.minimumHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: false
                                                Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                implicitHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                radius: Theme.radiusSm
                                                color: Theme.glassOverlayBackground
                                                border.width: Theme.borderWidth
                                                border.color: profileNameInput.activeFocus ? Theme.accentBorder : Theme.glassBorderSubtle

                                                TextInput {
                                                    id: profileNameInput
                                                    anchors.fill: parent
                                                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    renderType: Text.NativeRendering
                                                    color: Theme.textPrimary
                                                    selectionColor: Theme.surfaceActive
                                                    selectedTextColor: Theme.textPrimary
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                    clip: true

                                                    Keys.onReturnPressed: function(event) {
                                                        Config.setProfileName(profileNameInput.text);
                                                        card.forceActiveFocus();
                                                        event.accepted = true;
                                                    }
                                                    Keys.onEnterPressed: function(event) {
                                                        Config.setProfileName(profileNameInput.text);
                                                        card.forceActiveFocus();
                                                        event.accepted = true;
                                                    }
                                                    Keys.onEscapePressed: function(event) {
                                                        card.forceActiveFocus();
                                                        event.accepted = true;
                                                    }
                                                }

                                                Text {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    verticalAlignment: Text.AlignVCenter
                                                    visible: profileNameInput.text.length === 0
                                                    text: SystemService.systemUsername.length > 0
                                                        ? SystemService.systemUsername
                                                        : "Nombre de usuario"
                                                    renderType: Text.NativeRendering
                                                    color: Theme.textMuted
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            SettingsButton {
                                                Layout.fillHeight: false
                                                Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                text: "Aplicar"
                                                primary: true
                                                onClicked: {
                                                    Config.setProfileName(profileNameInput.text);
                                                    card.forceActiveFocus();
                                                }
                                            }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Foto de perfil"
                                        description: "Imagen local PNG, JPG o WEBP. Si no elegís ninguna, usa ~/.face o tus iniciales."
                                        dimmed: !Config.showHubProfile
                                        stackContent: true
                                        hoverable: false
                                        showDivider: false

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: false
                                            Layout.minimumHeight: Math.round(Theme.hubAvatarSettingsSize * Config.uiScale)
                                            spacing: Math.round(Theme.spacingMd * Config.uiScale)

                                            HubAvatar {
                                                Layout.alignment: Qt.AlignVCenter
                                                Layout.fillWidth: false
                                                Layout.fillHeight: false
                                                size: Math.round(Theme.hubAvatarSettingsSize * Config.uiScale)
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: false
                                                Layout.minimumWidth: 0
                                                Layout.alignment: Qt.AlignVCenter
                                                spacing: Math.round(1 * Config.uiScale)

                                                Text {
                                                    Layout.fillWidth: true
                                                    Layout.minimumWidth: 0
                                                    text: {
                                                        if (Config.profileAvatarPath.length > 0)
                                                            return "Imagen personalizada";
                                                        if (SystemService.defaultAvatarPath.length > 0)
                                                            return "Imagen del sistema";
                                                        return "Avatar con iniciales";
                                                    }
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
                                                    text: {
                                                        if (Config.profileAvatarPath.length > 0)
                                                            return Config.profileAvatarPath;
                                                        if (SystemService.defaultAvatarPath.length > 0)
                                                            return SystemService.defaultAvatarPath;
                                                        return `Mostrando "${SystemService.profileInitialsText}" en color de acento`;
                                                    }
                                                    renderType: Text.NativeRendering
                                                    color: Theme.textMuted
                                                    font.family: (Config.profileAvatarPath.length > 0 || SystemService.defaultAvatarPath.length > 0)
                                                        ? Theme.monoFamily
                                                        : Theme.fontFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                    elide: Text.ElideMiddle
                                                }
                                            }

                                            SettingsButton {
                                                Layout.alignment: Qt.AlignVCenter
                                                Layout.fillHeight: false
                                                Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                iconName: "wallpaper"
                                                text: avatarPickerProcess.running ? "Abriendo..." : "Elegir foto"
                                                busy: avatarPickerProcess.running
                                                onClicked: root.openAvatarPicker()
                                            }

                                            SettingsButton {
                                                visible: Config.profileAvatarPath.length > 0
                                                Layout.alignment: Qt.AlignVCenter
                                                Layout.fillHeight: false
                                                Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                text: "Quitar"
                                                onClicked: Config.setProfileAvatarPath("")
                                            }
                                        }
                                    }
                                }

                                SettingsCard {
                                    title: "Clima en calendario"

                                    SettingsRow {
                                        title: "Mostrar clima en el calendario"
                                        description: `Actual: ${Config.weatherCity} (${Config.weatherLat.toFixed(2)}, ${Config.weatherLon.toFixed(2)})`
                                        descriptionMono: true
                                        showDivider: Config.enableWeather

                                        SettingsSwitch {
                                            checked: Config.enableWeather
                                            onToggled: function(nextValue) { Config.setEnableWeather(nextValue); }
                                        }
                                    }

                                    SettingsRow {
                                        visible: Config.enableWeather
                                        title: "Buscar ciudad"
                                        description: "Consultá Open-Meteo Geocoding para fijar tu ubicación"
                                        stackContent: true
                                        hoverable: false
                                        showDivider: false

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: false
                                            Layout.minimumHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: false
                                                Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                implicitHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                radius: Theme.radiusSm
                                                color: Theme.glassOverlayBackground
                                                border.width: Theme.borderWidth
                                                border.color: weatherCityInput.activeFocus ? Theme.accentBorder : Theme.glassBorderSubtle

                                                TextInput {
                                                    id: weatherCityInput
                                                    anchors.fill: parent
                                                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    renderType: Text.NativeRendering
                                                    color: Theme.textPrimary
                                                    selectionColor: Theme.surfaceActive
                                                    selectedTextColor: Theme.textPrimary
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                    clip: true

                                                    Keys.onReturnPressed: function(event) {
                                                        root.weatherSearchSubmitted = true;
                                                        WeatherService.searchCity(weatherCityInput.text);
                                                        event.accepted = true;
                                                    }
                                                    Keys.onEnterPressed: function(event) {
                                                        root.weatherSearchSubmitted = true;
                                                        WeatherService.searchCity(weatherCityInput.text);
                                                        event.accepted = true;
                                                    }
                                                    Keys.onEscapePressed: function(event) {
                                                        WeatherService.clearSearch();
                                                        root.weatherSearchSubmitted = false;
                                                        card.forceActiveFocus();
                                                        event.accepted = true;
                                                    }
                                                }

                                                Text {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    verticalAlignment: Text.AlignVCenter
                                                    visible: weatherCityInput.text.length === 0
                                                    text: "Ej: Córdoba, Buenos Aires, Madrid..."
                                                    renderType: Text.NativeRendering
                                                    color: Theme.textMuted
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            SettingsButton {
                                                Layout.fillHeight: false
                                                Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                text: WeatherService.searching ? "Buscando..." : "Buscar"
                                                busy: WeatherService.searching
                                                onClicked: {
                                                    root.weatherSearchSubmitted = true;
                                                    WeatherService.searchCity(weatherCityInput.text);
                                                }
                                            }
                                        }

                                        Text {
                                            visible: root.weatherSearchSubmitted && !WeatherService.searching && (WeatherService.searchError || WeatherService.searchResults.length === 0)
                                            Layout.fillWidth: true
                                            text: WeatherService.searchError
                                                ? "No se pudo consultar la API de geocodificación."
                                                : "No se encontraron ciudades con ese nombre."
                                            renderType: Text.NativeRendering
                                            color: WeatherService.searchError ? Theme.danger : Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                        }

                                        ColumnLayout {
                                            visible: WeatherService.searchResults.length > 0
                                            Layout.fillWidth: true
                                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                            Repeater {
                                                model: WeatherService.searchResults

                                                Rectangle {
                                                    id: cityRow
                                                    required property var modelData
                                                    Layout.fillWidth: true
                                                    implicitHeight: Math.round(cityRowCol.implicitHeight + Math.round(Theme.spacingSm * Config.uiScale) * 2)
                                                    radius: Theme.radiusSm
                                                    color: cityRowMouse.containsMouse ? Theme.glassCardHoverBackground : Theme.glassOverlayBackground
                                                    border.width: Theme.borderWidth
                                                    border.color: cityRowMouse.containsMouse ? Theme.glassBorderStrong : Theme.glassBorderSubtle

                                                    ColumnLayout {
                                                        id: cityRowCol
                                                        anchors.fill: parent
                                                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                        anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                        anchors.topMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                        anchors.bottomMargin: Math.round(Theme.spacingSm * Config.uiScale)
                                                        spacing: 1

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: cityRow.modelData.name
                                                            renderType: Text.NativeRendering
                                                            color: Theme.textPrimary
                                                            font.family: Theme.fontFamily
                                                            font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                            font.weight: Font.Medium
                                                            elide: Text.ElideRight
                                                        }

                                                        Text {
                                                            visible: cityRow.modelData.subtitle.length > 0
                                                            Layout.fillWidth: true
                                                            text: cityRow.modelData.subtitle
                                                            renderType: Text.NativeRendering
                                                            color: Theme.textMuted
                                                            font.family: Theme.fontFamily
                                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                            elide: Text.ElideRight
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: cityRowMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            Config.setWeatherLocation(
                                                                cityRow.modelData.name,
                                                                cityRow.modelData.latitude,
                                                                cityRow.modelData.longitude
                                                            );
                                                            weatherCityInput.text = "";
                                                            root.weatherSearchSubmitted = false;
                                                            WeatherService.clearSearch();
                                                            card.forceActiveFocus();
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                SettingsCard {
                                    title: "Eventos del calendario (iCal)"

                                    SettingsRow {
                                        title: "Mostrar eventos en el Hub Central"
                                        description: {
                                            if (!Config.enableCalendarEvents)
                                                return "Desactivado";
                                            if (!CalendarEventsService.hasUrl)
                                                return "Sin URL .ics configurada";
                                            if (CalendarEventsService.loading)
                                                return "Actualizando eventos...";
                                            if (CalendarEventsService.error)
                                                return CalendarEventsService.errorMessage || "Error al cargar el feed";
                                            if (CalendarEventsService.lastUpdatedText.length > 0)
                                                return `${CalendarEventsService.eventCount} evento(s) · Actualizado ${CalendarEventsService.lastUpdatedText}`;
                                            return "Feed configurado";
                                        }
                                        descriptionColor: (Config.enableCalendarEvents && CalendarEventsService.error)
                                            ? Theme.danger
                                            : Theme.textSecondary
                                        showDivider: Config.enableCalendarEvents

                                        SettingsSwitch {
                                            checked: Config.enableCalendarEvents
                                            onToggled: function(nextValue) { Config.setEnableCalendarEvents(nextValue); }
                                        }
                                    }

                                    SettingsRow {
                                        visible: Config.enableCalendarEvents
                                        title: "URL de suscripción .ics"
                                        description: "Pegá la dirección pública o secreta en formato iCal (Google Calendar, etc.). Se actualiza cada 30 min."
                                        stackContent: true
                                        hoverable: false
                                        showDivider: false

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: false
                                            Layout.minimumHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: false
                                                Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                implicitHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                radius: Theme.radiusSm
                                                color: Theme.glassOverlayBackground
                                                border.width: Theme.borderWidth
                                                border.color: icalUrlInput.activeFocus ? Theme.accentBorder : Theme.glassBorderSubtle

                                                TextInput {
                                                    id: icalUrlInput
                                                    anchors.fill: parent
                                                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    renderType: Text.NativeRendering
                                                    color: Theme.textPrimary
                                                    selectionColor: Theme.surfaceActive
                                                    selectedTextColor: Theme.textPrimary
                                                    font.family: Theme.monoFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                    clip: true
                                                    onTextChanged: root.icalDraftUrl = text

                                                    Keys.onReturnPressed: function(event) {
                                                        Config.setIcalUrl(icalUrlInput.text);
                                                        if (String(icalUrlInput.text || "").trim().length > 0)
                                                            CalendarEventsService.refresh();
                                                        card.forceActiveFocus();
                                                        event.accepted = true;
                                                    }
                                                    Keys.onEnterPressed: function(event) {
                                                        Config.setIcalUrl(icalUrlInput.text);
                                                        if (String(icalUrlInput.text || "").trim().length > 0)
                                                            CalendarEventsService.refresh();
                                                        card.forceActiveFocus();
                                                        event.accepted = true;
                                                    }
                                                    Keys.onEscapePressed: function(event) {
                                                        card.forceActiveFocus();
                                                        event.accepted = true;
                                                    }
                                                }

                                                Text {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    verticalAlignment: Text.AlignVCenter
                                                    visible: icalUrlInput.text.length === 0
                                                    text: "https://calendar.google.com/.../basic.ics"
                                                    renderType: Text.NativeRendering
                                                    color: Theme.textMuted
                                                    font.family: Theme.monoFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            SettingsButton {
                                                Layout.fillHeight: false
                                                Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                text: CalendarEventsService.loading ? "Probando..." : "Probar"
                                                busy: CalendarEventsService.loading
                                                onClicked: {
                                                    const trimmed = String(icalUrlInput.text || "").trim();
                                                    if (trimmed !== Config.icalUrl)
                                                        Config.setIcalUrl(trimmed);
                                                    else if (trimmed.length > 0)
                                                        CalendarEventsService.refresh();
                                                    card.forceActiveFocus();
                                                }
                                            }
                                        }
                                    }
                                }

                                SettingsCard {
                                    title: "Notificaciones y OSD"

                                    SettingsRow {
                                        title: "OSD en pantalla"
                                        description: Config.enableDynamicIsland
                                            ? "Mostrado dentro de la Isla Dinámica"
                                            : "Cartel breve al cambiar volumen, micrófono o Luz nocturna"

                                        SettingsSwitch {
                                            checked: Config.enableOsd
                                            onToggled: function(nextValue) { Config.setEnableOsd(nextValue); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "Notificaciones propias"
                                        description: {
                                            if (!Config.enableNotifications)
                                                return "Desactivadas";
                                            if (NotificationService.daemonActive)
                                                return "Daemon activo en org.freedesktop.Notifications";
                                            if (NotificationService.conflictOwner.length > 0)
                                                return `Bus en uso por ${NotificationService.conflictOwner} (ceder desde Plasma)`;
                                            if (NotificationService.checkingBus)
                                                return "Verificando disponibilidad del bus D-Bus...";
                                            return "En espera del bus org.freedesktop.Notifications";
                                        }
                                        descriptionColor: (Config.enableNotifications && NotificationService.conflictOwner.length > 0)
                                            ? Theme.danger
                                            : Theme.textSecondary

                                        SettingsButton {
                                            visible: Config.enableNotifications && NotificationService.conflictOwner.length > 0
                                            buttonHeight: Math.round(28 * Config.uiScale)
                                            iconName: "refresh"
                                            text: "Reintentar"
                                            onClicked: NotificationService.refreshDaemonStatus()
                                        }

                                        SettingsSwitch {
                                            checked: Config.enableNotifications
                                            onToggled: function(nextValue) { Config.setEnableNotifications(nextValue); }
                                        }
                                    }

                                    SettingsRow {
                                        title: "No molestar"
                                        description: "Silencia los popups y guarda los avisos en el historial"
                                        dimmed: !Config.enableNotifications
                                        showDivider: false

                                        SettingsSwitch {
                                            enabled: Config.enableNotifications
                                            checked: Config.doNotDisturb
                                            onToggled: function(nextValue) { Config.setDoNotDisturb(nextValue); }
                                        }
                                    }
                                }
                            }

                            // =========================================================
                            // CATEGORÍA 4: INTEGRACIONES Y FONDOS
                            // =========================================================
                            ColumnLayout {
                                visible: root.activeCategory === "integrations"
                                Layout.fillWidth: true
                                spacing: Math.round(Theme.spacingLg * Config.uiScale)

                                SettingsCard {
                                    title: "OBS Studio (WebSocket)"

                                    SettingsRow {
                                        title: "Control directo de OBS Studio"
                                        description: ObsService.statusText + (ObsService.connected && ObsService.isActive
                                            ? (" · " + (ObsService.paused ? "En pausa " : "Grabando ") + ObsService.elapsedText)
                                            : "")
                                        descriptionColor: ObsService.authError ? Theme.danger : Theme.textSecondary
                                        showDivider: Config.enableObsControl

                                        Rectangle {
                                            implicitWidth: Math.round(Theme.obsDotSize * Config.uiScale)
                                            implicitHeight: Math.round(Theme.obsDotSize * Config.uiScale)
                                            radius: Theme.radiusPill
                                            color: {
                                                if (!Config.enableObsControl)
                                                    return Theme.textMuted;
                                                if (ObsService.authError)
                                                    return Theme.danger;
                                                if (ObsService.connected)
                                                    return Theme.obsConnectedColor;
                                                return Theme.textMuted;
                                            }
                                        }

                                        SettingsSwitch {
                                            checked: Config.enableObsControl
                                            onToggled: function(nextValue) { Config.setEnableObsControl(nextValue); }
                                        }
                                    }

                                    SettingsRow {
                                        visible: Config.enableObsControl
                                        title: "Conexión WebSocket v5"
                                        description: `Endpoint local ws://${Config.obsHost}:${Config.obsPort}. Reconexión automática silenciosa cada 6 s.`
                                        descriptionMono: false
                                        stackContent: true
                                        hoverable: false
                                        showDivider: false

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: false
                                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                            ColumnLayout {
                                                Layout.preferredWidth: Math.round(Theme.obsPortInputWidth * Config.uiScale + 14 * Config.uiScale)
                                                Layout.fillHeight: false
                                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                                Text {
                                                    text: "Puerto"
                                                    renderType: Text.NativeRendering
                                                    color: Theme.textSecondary
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                    font.weight: Font.Medium
                                                }

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: false
                                                    Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                    implicitHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                    radius: Theme.radiusSm
                                                    color: Theme.glassOverlayBackground
                                                    border.width: Theme.borderWidth
                                                    border.color: obsPortInput.activeFocus ? Theme.accentBorder : Theme.glassBorderSubtle

                                                    TextInput {
                                                        id: obsPortInput
                                                        anchors.fill: parent
                                                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                        anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                        verticalAlignment: TextInput.AlignVCenter
                                                        renderType: Text.NativeRendering
                                                        color: Theme.textPrimary
                                                        selectionColor: Theme.surfaceActive
                                                        selectedTextColor: Theme.textPrimary
                                                        font.family: Theme.monoFamily
                                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                        clip: true
                                                        text: String(Config.obsPort)
                                                        inputMethodHints: Qt.ImhDigitsOnly
                                                        onTextChanged: root.obsDraftPort = text
                                                        onEditingFinished: Config.setObsPort(Number(obsPortInput.text))
                                                        Keys.onReturnPressed: function(event) {
                                                            Config.setObsPort(Number(obsPortInput.text));
                                                            Config.setObsPassword(obsPasswordInput.text);
                                                            ObsService.syncConfig();
                                                            card.forceActiveFocus();
                                                            event.accepted = true;
                                                        }
                                                        Keys.onEnterPressed: function(event) {
                                                            Config.setObsPort(Number(obsPortInput.text));
                                                            Config.setObsPassword(obsPasswordInput.text);
                                                            ObsService.syncConfig();
                                                            card.forceActiveFocus();
                                                            event.accepted = true;
                                                        }
                                                        Keys.onEscapePressed: function(event) {
                                                            card.forceActiveFocus();
                                                            event.accepted = true;
                                                        }
                                                    }
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: false
                                                spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                                Text {
                                                    text: "Contraseña WebSocket"
                                                    renderType: Text.NativeRendering
                                                    color: Theme.textSecondary
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                    font.weight: Font.Medium
                                                }

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: false
                                                    Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                    implicitHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                    radius: Theme.radiusSm
                                                    color: Theme.glassOverlayBackground
                                                    border.width: Theme.borderWidth
                                                    border.color: obsPasswordInput.activeFocus ? Theme.accentBorder : Theme.glassBorderSubtle

                                                    TextInput {
                                                        id: obsPasswordInput
                                                        anchors.fill: parent
                                                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                        anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                        verticalAlignment: TextInput.AlignVCenter
                                                        renderType: Text.NativeRendering
                                                        echoMode: TextInput.Password
                                                        color: Theme.textPrimary
                                                        selectionColor: Theme.surfaceActive
                                                        selectedTextColor: Theme.textPrimary
                                                        font.family: Theme.monoFamily
                                                        font.pixelSize: Math.round(Theme.fontSizeSm * Config.uiScale)
                                                        clip: true
                                                        text: Config.obsPassword
                                                        onTextChanged: root.obsDraftPassword = text
                                                        onEditingFinished: Config.setObsPassword(obsPasswordInput.text)
                                                        Keys.onReturnPressed: function(event) {
                                                            Config.setObsPort(Number(obsPortInput.text));
                                                            Config.setObsPassword(obsPasswordInput.text);
                                                            ObsService.syncConfig();
                                                            card.forceActiveFocus();
                                                            event.accepted = true;
                                                        }
                                                        Keys.onEnterPressed: function(event) {
                                                            Config.setObsPort(Number(obsPortInput.text));
                                                            Config.setObsPassword(obsPasswordInput.text);
                                                            ObsService.syncConfig();
                                                            card.forceActiveFocus();
                                                            event.accepted = true;
                                                        }
                                                        Keys.onEscapePressed: function(event) {
                                                            card.forceActiveFocus();
                                                            event.accepted = true;
                                                        }
                                                    }

                                                    Text {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                        anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                        verticalAlignment: Text.AlignVCenter
                                                        visible: obsPasswordInput.text.length === 0
                                                        text: "Sin contraseña"
                                                        renderType: Text.NativeRendering
                                                        color: Theme.textMuted
                                                        font.family: Theme.fontFamily
                                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                            }

                                            SettingsButton {
                                                Layout.alignment: Qt.AlignBottom
                                                Layout.fillHeight: false
                                                Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                text: "Aplicar"
                                                primary: true
                                                onClicked: {
                                                    Config.setObsPort(Number(obsPortInput.text));
                                                    Config.setObsPassword(obsPasswordInput.text);
                                                    ObsService.syncConfig();
                                                    card.forceActiveFocus();
                                                }
                                            }
                                        }
                                    }
                                }

                                SettingsCard {
                                    title: "Selector de fondos"

                                    SettingsRow {
                                        title: "Selector rápido de fondos"
                                        description: Config.enableWallpaperPicker
                                            ? (WallpaperPickerService.items.length > 0
                                                ? `${WallpaperPickerService.items.length} fondo(s) detectado(s) para Plasma 6`
                                                : "Habilitado · disponible desde el Centro de Control o IPC")
                                            : "Desactivado"
                                        showDivider: Config.enableWallpaperPicker

                                        SettingsSwitch {
                                            checked: Config.enableWallpaperPicker
                                            onToggled: function(nextValue) { Config.setEnableWallpaperPicker(nextValue); }
                                        }
                                    }

                                    SettingsRow {
                                        visible: Config.enableWallpaperPicker
                                        title: "Carpeta de fondos de imagen"
                                        description: Config.wallpaperImageDir.length > 0
                                            ? Config.wallpaperImageDir
                                            : "Sin carpeta asignada"
                                        descriptionMono: Config.wallpaperImageDir.length > 0

                                        SettingsButton {
                                            iconName: "folder"
                                            text: (wallpaperDirPickerProcess.running && root._pickingWallpaperKind === "image")
                                                ? "Abriendo..."
                                                : "Elegir carpeta"
                                            busy: root.pickingWallpaperDir
                                            onClicked: root.openWallpaperDirPicker("image")
                                        }
                                    }

                                    SettingsRow {
                                        visible: Config.enableWallpaperPicker
                                        title: "Carpeta de fondos animados"
                                        description: Config.wallpaperVideoDir.length > 0
                                            ? Config.wallpaperVideoDir
                                            : "Sin carpeta asignada"
                                        descriptionMono: Config.wallpaperVideoDir.length > 0

                                        SettingsButton {
                                            iconName: "folder"
                                            text: (wallpaperDirPickerProcess.running && root._pickingWallpaperKind === "video")
                                                ? "Abriendo..."
                                                : "Elegir carpeta"
                                            busy: root.pickingWallpaperDir
                                            onClicked: root.openWallpaperDirPicker("video")
                                        }
                                    }

                                    Text {
                                        visible: Config.enableWallpaperPicker && root.wallpaperDirStatusText.length > 0
                                        Layout.fillWidth: true
                                        Layout.leftMargin: Math.round(Theme.spacingLg * Config.uiScale)
                                        Layout.rightMargin: Math.round(Theme.spacingLg * Config.uiScale)
                                        Layout.topMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                        Layout.bottomMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                        wrapMode: Text.WordWrap
                                        text: root.wallpaperDirStatusText
                                        renderType: Text.NativeRendering
                                        color: root.wallpaperDirStatusError ? Theme.danger : Theme.surfaceAccent
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                    }

                                    SettingsRow {
                                        visible: Config.enableWallpaperPicker
                                        title: "Carpetas analizadas"
                                        description: "Directorios donde se buscan videos e imágenes para fondos"
                                        stackContent: true
                                        hoverable: false
                                        showDivider: false

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: Math.round(Theme.spacingXs * Config.uiScale)

                                            Repeater {
                                                model: Config.wallpaperDirectories

                                                Rectangle {
                                                    id: wallDirItem
                                                    required property string modelData

                                                    Layout.fillWidth: true
                                                    implicitHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                    radius: Theme.radiusSm
                                                    color: Theme.glassOverlayBackground
                                                    border.width: Theme.borderWidth
                                                    border.color: Theme.glassBorderSubtle

                                                    RowLayout {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                        anchors.rightMargin: Math.round(Theme.spacingXs * Config.uiScale)
                                                        spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                                        ControlGlyph {
                                                            name: "wallpaper"
                                                            size: Math.round(12 * Config.uiScale)
                                                            strokeColor: Theme.textMuted
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: wallDirItem.modelData
                                                            renderType: Text.NativeRendering
                                                            color: Theme.textPrimary
                                                            font.family: Theme.monoFamily
                                                            font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                            elide: Text.ElideMiddle
                                                        }

                                                        Rectangle {
                                                            implicitWidth: Math.round(24 * Config.uiScale)
                                                            implicitHeight: Math.round(24 * Config.uiScale)
                                                            radius: Theme.radiusSm
                                                            color: removeDirMouse.containsMouse ? Theme.dangerSurface : Theme.transparent

                                                            ControlGlyph {
                                                                anchors.centerIn: parent
                                                                name: "close"
                                                                size: Math.round(10 * Config.uiScale)
                                                                strokeColor: removeDirMouse.containsMouse ? Theme.danger : Theme.textMuted
                                                            }

                                                            MouseArea {
                                                                id: removeDirMouse
                                                                anchors.fill: parent
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: root.removeWallpaperDirectory(wallDirItem.modelData)
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: false
                                            Layout.minimumHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                            spacing: Math.round(Theme.spacingSm * Config.uiScale)

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: false
                                                Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                implicitHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                radius: Theme.radiusSm
                                                color: Theme.glassOverlayBackground
                                                border.width: Theme.borderWidth
                                                border.color: wallpaperDirInput.activeFocus ? Theme.accentBorder : Theme.glassBorderSubtle

                                                TextInput {
                                                    id: wallpaperDirInput
                                                    anchors.fill: parent
                                                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    renderType: Text.NativeRendering
                                                    color: Theme.textPrimary
                                                    selectionColor: Theme.surfaceActive
                                                    selectedTextColor: Theme.textPrimary
                                                    font.family: Theme.monoFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                    clip: true

                                                    Keys.onReturnPressed: function(event) {
                                                        root.addWallpaperDirectory(wallpaperDirInput.text);
                                                        event.accepted = true;
                                                    }
                                                    Keys.onEnterPressed: function(event) {
                                                        root.addWallpaperDirectory(wallpaperDirInput.text);
                                                        event.accepted = true;
                                                    }
                                                    Keys.onEscapePressed: function(event) {
                                                        card.forceActiveFocus();
                                                        event.accepted = true;
                                                    }
                                                }

                                                Text {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    anchors.rightMargin: Math.round(Theme.spacingMd * Config.uiScale)
                                                    verticalAlignment: Text.AlignVCenter
                                                    visible: wallpaperDirInput.text.length === 0
                                                    text: "~/Imágenes/fondos"
                                                    renderType: Text.NativeRendering
                                                    color: Theme.textMuted
                                                    font.family: Theme.monoFamily
                                                    font.pixelSize: Math.round(Theme.fontSizeXs * Config.uiScale)
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            SettingsButton {
                                                Layout.fillHeight: false
                                                Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                text: "Agregar"
                                                onClicked: root.addWallpaperDirectory(wallpaperDirInput.text)
                                            }

                                            SettingsButton {
                                                Layout.fillHeight: false
                                                Layout.preferredHeight: Math.round(Theme.settingsInputHeight * Config.uiScale)
                                                iconName: "refresh"
                                                text: WallpaperPickerService.scanning ? "Escaneando..." : "Reescanear"
                                                busy: WallpaperPickerService.scanning
                                                onClicked: WallpaperPickerService.refresh()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Indicador sutil de desplazamiento cuando el contenido excede la altura
                    Rectangle {
                        visible: settingsFlick.contentHeight > settingsFlick.height
                        anchors.right: parent.right
                        anchors.rightMargin: Math.round(Theme.spacingSm * Config.uiScale)
                        width: Math.round(Theme.settingsScrollBarWidth * Config.uiScale)
                        radius: Theme.radiusPill
                        color: Theme.borderStrong
                        y: Math.round((settingsFlick.contentY / Math.max(1, settingsFlick.contentHeight)) * settingsFlick.height)
                        height: Math.round(Math.max(
                            Math.round(28 * Config.uiScale),
                            (settingsFlick.height / Math.max(1, settingsFlick.contentHeight)) * settingsFlick.height
                        ))
                    }
                }
            }
        }
    }
}
