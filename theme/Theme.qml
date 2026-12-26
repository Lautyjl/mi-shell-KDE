pragma Singleton

import QtQuick
import Quickshell
import "../config"
import "../services"

Singleton {
    id: root

    // Paletas oscuras equilibradas para uso diario (fuente única para Theme y Settings)
    readonly property var colorPresets: [
        {
            id: "monochrome",
            label: "Monocromo",
            background: "#0d0e11",
            surface: "#15171c",
            surfaceElevated: "#1c1f26",
            surfaceHover: "#252932",
            surfaceActive: "#2f3440",
            accent: "#f2f4f7",
            textPrimary: "#f5f7fa",
            textSecondary: "#b0b7c3",
            textMuted: "#737b89",
            danger: "#e06c75"
        },
        {
            id: "tokyo-night",
            label: "Tokyo Night",
            background: "#1a1b26",
            surface: "#1f2335",
            surfaceElevated: "#24283b",
            surfaceHover: "#2f3549",
            surfaceActive: "#3b4261",
            accent: "#7aa2f7",
            textPrimary: "#c0caf5",
            textSecondary: "#9aa5ce",
            textMuted: "#6f7799",
            danger: "#f7768e"
        },
        {
            id: "catppuccin-mocha",
            label: "Catppuccin",
            background: "#11111b",
            surface: "#181825",
            surfaceElevated: "#1e1e2e",
            surfaceHover: "#313244",
            surfaceActive: "#45475a",
            accent: "#cba6f7",
            textPrimary: "#cdd6f4",
            textSecondary: "#a6adc8",
            textMuted: "#73778d",
            danger: "#f38ba8"
        },
        {
            id: "nord",
            label: "Nord",
            background: "#242933",
            surface: "#2e3440",
            surfaceElevated: "#353c4a",
            surfaceHover: "#3b4252",
            surfaceActive: "#434c5e",
            accent: "#88c0d0",
            textPrimary: "#eceff4",
            textSecondary: "#d8dee9",
            textMuted: "#8e99ad",
            danger: "#bf616a"
        },
        {
            id: "gruvbox-dark",
            label: "Gruvbox",
            background: "#1d2021",
            surface: "#282828",
            surfaceElevated: "#32302f",
            surfaceHover: "#3c3836",
            surfaceActive: "#504945",
            accent: "#fabd2f",
            textPrimary: "#ebdbb2",
            textSecondary: "#bdae93",
            textMuted: "#8d8174",
            danger: "#fb4934"
        },
        WallpaperThemeService.palette
    ]

    readonly property var activePalette: {
        const list = root.colorPresets;
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === Config.colorPreset)
                return list[i];
        }
        return list[0];
    }

    // Superficies base reactivas al preset activo
    readonly property color background: root.activePalette.background
    readonly property color surface: root.activePalette.surface
    readonly property color surfaceElevated: root.activePalette.surfaceElevated
    readonly property color surfaceHover: root.activePalette.surfaceHover
    readonly property color surfaceActive: root.activePalette.surfaceActive

    // Color de acento: preset activo o sincronizado con KDE Plasma
    readonly property color _defaultAccent: root.activePalette.accent
    readonly property bool usingKdeAccent: Config.syncKdeAccent && KdeThemeService.hasAccent
    readonly property color surfaceAccent: root.usingKdeAccent
        ? KdeThemeService.accentColor
        : root._defaultAccent
    readonly property real _accentLuminance: (
        0.2126 * root.surfaceAccent.r
        + 0.7152 * root.surfaceAccent.g
        + 0.0722 * root.surfaceAccent.b
    )
    readonly property color accentSoft: root.activePalette.accentSoft
        ? root.activePalette.accentSoft
        : Qt.rgba(
            root.surfaceAccent.r * 0.72 + root.textPrimary.r * 0.28,
            root.surfaceAccent.g * 0.72 + root.textPrimary.g * 0.28,
            root.surfaceAccent.b * 0.72 + root.textPrimary.b * 0.28,
            1.0
        )
    readonly property color accentSubtle: Qt.rgba(
        root.surfaceAccent.r,
        root.surfaceAccent.g,
        root.surfaceAccent.b,
        0.16
    )
    readonly property color accentBorder: Qt.rgba(
        root.surfaceAccent.r,
        root.surfaceAccent.g,
        root.surfaceAccent.b,
        0.48
    )

    // Texto
    readonly property color textPrimary: root.activePalette.textPrimary
    readonly property color textSecondary: root.activePalette.textSecondary
    readonly property color textMuted: root.activePalette.textMuted
    readonly property color textInverse: root._accentLuminance > 0.52 ? root.background : root.textPrimary

    // Bordes y divisores translúcidos (capa "glass" con contraste fino sobre fondos claros y oscuros)
    readonly property color borderSubtle: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.13)
    readonly property color borderStrong: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.24)
    readonly property color glassBorderSubtle: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.15)
    readonly property color glassBorder: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.22)
    readonly property color glassBorderStrong: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.30)
    readonly property color glassInnerHighlight: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.12)
    readonly property color glassInnerBottom: Qt.rgba(background.r, background.g, background.b, 0.28)
    readonly property color divider: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.15)

    // Acentos semánticos discretos (solo para confirmaciones / estados críticos / OBS)
    readonly property color danger: root.activePalette.danger
    readonly property color dangerSurface: Qt.rgba(danger.r, danger.g, danger.b, 0.18)
    readonly property color dangerBorder: Qt.rgba(danger.r, danger.g, danger.b, 0.44)
    readonly property color obsRecordingColor: "#ef4444"
    readonly property color obsRecordingSurface: Qt.rgba(obsRecordingColor.r, obsRecordingColor.g, obsRecordingColor.b, 0.18)
    readonly property color obsRecordingBorder: Qt.rgba(obsRecordingColor.r, obsRecordingColor.g, obsRecordingColor.b, 0.48)
    readonly property color obsPausedColor: "#f59e0b"
    readonly property color obsPausedSurface: Qt.rgba(obsPausedColor.r, obsPausedColor.g, obsPausedColor.b, 0.18)
    readonly property color obsPausedBorder: Qt.rgba(obsPausedColor.r, obsPausedColor.g, obsPausedColor.b, 0.48)
    readonly property color obsConnectedColor: "#22c55e"
    readonly property int obsDotSize: 8
    readonly property int obsPortInputWidth: 78
    readonly property int obsButtonHeight: 26

    // Opacidad global (barOpacity y panelOpacity conectadas en vivo a Config)
    readonly property real barOpacity: Config.barOpacity
    readonly property real panelOpacity: Config.panelOpacity
    readonly property real popupOpacity: root.panelOpacity
    readonly property real mutedOpacity: 0.55
    readonly property real scrimOpacity: 0.44

    // Tipografía (fuentes instaladas verificadas en Fedora)
    readonly property string fontFamily: "Noto Sans"
    readonly property string monoFamily: "Fira Code"
    readonly property int fontSizeXs: 10
    readonly property int fontSizeSm: 11
    readonly property int fontSizeMd: 12
    readonly property int fontSizeLg: 14
    readonly property int fontSizeTitle: 15

    // Radios de borde
    readonly property int radiusSm: 6
    readonly property int radiusMd: 10
    readonly property int radiusLg: 14
    readonly property int radiusPill: 999

    // Espaciados y dimensiones base (se multiplican por Config.uiScale)
    readonly property int barHeight: 38
    readonly property int barMarginHorizontal: 10
    readonly property int barMarginVertical: 6
    readonly property int barPaddingHorizontal: 8
    readonly property int pillHeight: 28
    readonly property int pillPaddingHorizontal: 10
    readonly property int spacingXs: 4
    readonly property int spacingSm: 6
    readonly property int spacingMd: 10
    readonly property int spacingLg: 14
    readonly property int popupGap: 8
    readonly property int popupPadding: 14
    readonly property int iconSize: 14
    readonly property int borderWidth: 1
    readonly property int launcherWidth: 680
    readonly property int launcherHeight: 540
    readonly property int launcherWallpaperWidth: 820
    readonly property int launcherWallpaperHeight: 590
    readonly property int launcherItemHeight: 54
    readonly property int launcherClipboardItemHeight: 58
    readonly property int launcherIconSize: 32
    readonly property int launcherTopOffset: 84
    readonly property int launcherPadding: 16
    readonly property int launcherSearchHeight: 46
    readonly property int launcherTabTrackHeight: 34
    readonly property int launcherTabItemHeight: 28
    readonly property int launcherIconButtonSize: 28
    readonly property int launcherClearSearchSize: 22
    readonly property int launcherIndicatorWidth: 3
    readonly property int launcherIndicatorHeight: 22
    readonly property int launcherFooterHeight: 34
    readonly property int launcherWallpaperPreviewHeight: 36
    readonly property int launcherWallpaperBadgeHeight: 18
    readonly property int launcherWallpaperGridColumns: 3
    readonly property int launcherWallpaperCardSpacing: 10
    readonly property int launcherWallpaperCardFooterHeight: 28
    readonly property color launcherSurfaceBg: Qt.rgba(
        surface.r,
        surface.g,
        surface.b,
        Math.min(0.98, Math.max(0.86, panelOpacity + 0.12))
    )
    readonly property color launcherBackdrop: Qt.rgba(background.r, background.g, background.b, 0.64)
    readonly property color launcherTabTrackBg: Qt.rgba(background.r, background.g, background.b, 0.48)
    readonly property color launcherShadowRing: Qt.rgba(background.r, background.g, background.b, 0.42)
    readonly property color launcherRowHoverBg: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.06)
    readonly property color launcherSearchBg: Qt.rgba(
        surfaceElevated.r,
        surfaceElevated.g,
        surfaceElevated.b,
        Math.min(0.98, Math.max(0.76, panelOpacity + 0.04))
    )
    readonly property color launcherKeycapBg: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.085)
    readonly property color launcherFooterBg: Qt.rgba(background.r, background.g, background.b, 0.34)
    readonly property color launcherBadgeBg: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.07)

    // Launcher modo Pantalla completa (v1.2.0)
    readonly property real launcherFullscreenBackdropOpacity: 0.88
    readonly property color launcherFullscreenBackdrop: Qt.rgba(
        background.r,
        background.g,
        background.b,
        launcherFullscreenBackdropOpacity
    )
    readonly property color launcherFullscreenHaloColor: Qt.rgba(surfaceAccent.r, surfaceAccent.g, surfaceAccent.b, 0.095)
    readonly property color launcherFullscreenHaloMidColor: Qt.rgba(surfaceAccent.r, surfaceAccent.g, surfaceAccent.b, 0.032)
    readonly property color launcherFullscreenSearchBg: Qt.rgba(
        surfaceElevated.r,
        surfaceElevated.g,
        surfaceElevated.b,
        0.90
    )
    readonly property color launcherFullscreenIconPlateBg: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.055)
    readonly property color launcherFullscreenIconPlateBorder: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.095)
    readonly property color launcherFullscreenTileHoverBg: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.07)
    readonly property color launcherFullscreenTileSelectedBg: Qt.rgba(
        surfaceElevated.r,
        surfaceElevated.g,
        surfaceElevated.b,
        0.94
    )
    readonly property color launcherFullscreenPinnedBg: Qt.rgba(
        surface.r,
        surface.g,
        surface.b,
        0.52
    )
    readonly property color launcherFullscreenDetailBarBg: Qt.rgba(
        surfaceElevated.r,
        surfaceElevated.g,
        surfaceElevated.b,
        0.68
    )
    readonly property color launcherFullscreenSeparator: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.11)
    readonly property int launcherFullscreenStageMaxWidth: 1180
    readonly property int launcherFullscreenStageMarginV: 42
    readonly property int launcherFullscreenSearchWidth: 620
    readonly property int launcherFullscreenSearchHeight: 52
    readonly property int launcherFullscreenSearchFontSize: 16
    readonly property int launcherFullscreenTabTrackWidth: 500
    readonly property int launcherFullscreenTabTrackHeight: 38
    readonly property int launcherFullscreenTabItemHeight: 30
    readonly property int launcherFullscreenAppColumns: 6
    readonly property int launcherFullscreenAppColumnsCompact: 5
    readonly property int launcherFullscreenAppWideThreshold: 920
    readonly property int launcherFullscreenAppIconSize: 56
    readonly property int launcherFullscreenAppPlateSize: 78
    readonly property int launcherFullscreenAppPlateRadius: 18
    readonly property int launcherFullscreenAppCellHeight: 134
    readonly property int launcherFullscreenAppCardRadius: 14
    readonly property int launcherFullscreenAppCardGap: 10
    readonly property real launcherFullscreenAppCardHoverScale: 1.04
    readonly property int launcherFullscreenAppCardAnimMs: animationsEnabled ? 120 : 0
    readonly property int launcherFullscreenPinnedIconSize: 38
    readonly property int launcherFullscreenPinnedPlateSize: 54
    readonly property int launcherFullscreenPinnedCellWidth: 104
    readonly property int launcherFullscreenPinnedCellHeight: 88
    readonly property int launcherFullscreenClipboardColumns: 2
    readonly property int launcherFullscreenClipboardCellHeight: 114
    readonly property int launcherFullscreenClipboardCardGap: 12
    readonly property int launcherFullscreenEmojiColumnsMin: 10
    readonly property int launcherFullscreenEmojiColumnsMax: 12
    readonly property int launcherFullscreenEmojiCellSize: 58
    readonly property int launcherFullscreenEmojiFontSize: 28
    readonly property int launcherFullscreenEmojiPreviewHeight: 48
    readonly property int launcherFullscreenWallpaperColumns: 4
    readonly property int launcherFullscreenWallpaperCardSpacing: 14
    readonly property int launcherFullscreenWallpaperCardFooterHeight: 34
    readonly property int launcherFullscreenWallpaperPreviewHeight: 44
    readonly property int launcherFullscreenDetailBarHeight: 44
    readonly property int launcherFullscreenOpenAnimMs: animationsEnabled ? 150 : 0
    readonly property int launcherFullscreenCloseAnimMs: animationsEnabled ? 110 : 0
    readonly property int dockButtonSize: 46
    readonly property int dockIconSize: 34
    readonly property int dockPadding: 6
    readonly property int dockMarginSide: 8
    readonly property int dockAutoHideEdgeSize: 6
    readonly property int dockAutoHideOffset: 80
    readonly property int dockMusicPillMaxWidth: 210
    readonly property int dockMusicArtSize: 32
    readonly property int dockMusicButtonSize: 28
    readonly property int musicPopupWidth: 340
    readonly property int musicPopupArtSize: 88
    readonly property int musicPopupControlSize: 34
    readonly property int musicPopupPlaySize: 42
    readonly property int musicProgressHeight: 6
    readonly property int musicProgressHitHeight: 18

    // Barra única (apps ancladas, barra de tareas y cápsula compacta de música)
    readonly property int barDividerHeight: 16
    readonly property int barAppButtonSize: 28
    readonly property int barAppIconSize: 20
    readonly property int barTaskIndicatorWidth: 6
    readonly property int barTaskIndicatorMultiWidth: 10
    readonly property int barTaskIndicatorActiveWidth: 14
    readonly property int barTaskIndicatorHeight: 2
    readonly property int taskContextMenuWidth: 224
    readonly property int taskContextMenuRowHeight: 32
    readonly property int launcherPinButtonSize: 28
    readonly property int launcherEmojiCellSize: 50
    readonly property int launcherEmojiFontSize: 24
    readonly property int launcherEmojiCategoryHeight: 26
    readonly property int launcherEmojiPreviewHeight: 36
    readonly property int wallpaperPickerWidth: 780
    readonly property int wallpaperPickerHeight: 540
    readonly property int wallpaperGridColumns: 3
    readonly property int wallpaperCardSpacing: 10
    readonly property int wallpaperThumbWidth: 232
    readonly property int wallpaperThumbHeight: 130
    readonly property int wallpaperCardFooterHeight: 28
    readonly property color wallpaperBadgeBg: Qt.rgba(background.r, background.g, background.b, 0.78)
    readonly property int barMediaArtSize: 20
    readonly property int barMediaButtonSize: 22
    readonly property int barMediaTitleMaxWidth: 132
    readonly property int barMediaMaxWidth: 236

    // Ecualizador de música (Fase 6)
    readonly property int vizBarWidth: 3
    readonly property int vizBarGap: 3
    readonly property int vizPopupHeight: 28
    readonly property int vizMiniBarWidth: 2
    readonly property int vizMiniBarGap: 2
    readonly property int vizMiniHeight: 14

    // Centro de Ajustes Rápidos (Fase 4)
    readonly property int controlCenterWidth: 364
    readonly property int controlCenterMaxHeight: 640
    readonly property int controlCenterToggleHeight: 54
    readonly property int controlCenterSliderHeight: 6
    readonly property int controlCenterSliderHitHeight: 20
    readonly property int controlCenterThumbSize: 14
    readonly property int controlCenterIconBadgeSize: 30
    readonly property int controlCenterRowHeight: 38
    readonly property int controlCenterListMaxHeight: 196

    // Bandeja del sistema (Fase 5)
    readonly property int trayButtonSize: 24
    readonly property int trayIconSize: 16
    readonly property int trayMenuWidth: 248
    readonly property int trayMenuRowHeight: 30
    readonly property int trayMenuMaxHeight: 440
    readonly property int trayMenuIconSize: 16
    readonly property int trayMenuCheckSize: 14

    // Panel de configuración visual (v1.0.1: ventana centrada de 2 columnas con categorías y tarjetas)
    readonly property int settingsWidth: 820
    readonly property int settingsHeight: 580
    readonly property int settingsMaxWidthLimit: 840
    readonly property int settingsMaxHeight: 600
    readonly property int settingsMinWidth: 520
    readonly property int settingsMinHeight: 400
    readonly property int settingsSidebarWidth: 224
    readonly property int settingsHeaderHeight: 64
    readonly property int settingsNavItemHeight: 38
    readonly property int settingsIndicatorWidth: 3
    readonly property int settingsIndicatorHeight: 20
    readonly property int settingsIconBadgeSize: 32
    readonly property int settingsTitleSize: 18
    readonly property int settingsRowHeight: 48
    readonly property int settingsRowPaddingH: 16
    readonly property int settingsRowPaddingV: 12
    readonly property int settingsInputHeight: 32
    readonly property int settingsSwitchWidth: 38
    readonly property int settingsSwitchHeight: 22
    readonly property int settingsSwitchThumbSize: 16
    readonly property int settingsSegmentHeight: 30
    readonly property int settingsSegmentPadding: 3
    readonly property int settingsSliderWidth: 168
    readonly property int settingsValueBadgeWidth: 46
    readonly property int settingsSwatchSize: 16
    readonly property int settingsScrollBarWidth: 4
    readonly property real settingsBackdropOpacity: 0.56
    readonly property color settingsBackdrop: Qt.rgba(background.r, background.g, background.b, settingsBackdropOpacity)
    readonly property color settingsSidebarBackground: Qt.rgba(
        background.r,
        background.g,
        background.b,
        Math.min(0.96, Math.max(0.58, panelOpacity * 0.86))
    )
    readonly property color settingsRowHover: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.05)
    readonly property color settingsSegmentTrackBg: Qt.rgba(background.r, background.g, background.b, 0.42)
    readonly property color settingsBadgeBg: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.08)

    // OSD en pantalla (Fase 8)
    readonly property int osdWidth: 252
    readonly property int osdHeight: 56
    readonly property int osdBottomMargin: 76
    readonly property int osdIconSize: 18
    readonly property int osdBarHeight: 6

    // Notificaciones e historial (Fase 8)
    readonly property int notifWidth: 344
    readonly property int notifEdgeGap: 12
    readonly property int notifStackSpacing: 8
    readonly property int notifIconSize: 32
    readonly property int notifActionHeight: 26
    readonly property int notifHistoryWidth: 376
    readonly property int notifHistoryMaxHeight: 540
    readonly property int notifBadgeSize: 6
    readonly property int notifUrgencyBarWidth: 3
    readonly property int notifProgressHeight: 2

    // Isla Dinámica opcional (Fase 8)
    readonly property int islandTopMargin: 8
    readonly property int islandCompactHeight: 34
    readonly property int islandCompactMinWidth: 88
    readonly property int islandCompactMaxWidth: 236
    readonly property int islandOsdWidth: 276
    readonly property int islandOsdHeight: 50
    readonly property int islandExpandedWidth: 344
    readonly property int islandMediaArtSize: 44
    readonly property int islandMiniArtSize: 18
    readonly property int islandControlSize: 30
    readonly property int islandPlaySize: 34
    readonly property int islandRadiusExpanded: 20

    // Duraciones de animación (ms) vinculadas a Config.animationPreset (Fase 10: más ágiles)
    readonly property bool animationsEnabled: Config.animationPreset !== "none"
    readonly property int animFast: {
        if (Config.animationPreset === "none")
            return 0;
        if (Config.animationPreset === "snappy")
            return 60;
        return 85;
    }
    readonly property int animNormal: {
        if (Config.animationPreset === "none")
            return 0;
        if (Config.animationPreset === "snappy")
            return 90;
        return 120;
    }
    readonly property int animSlow: {
        if (Config.animationPreset === "none")
            return 0;
        if (Config.animationPreset === "snappy")
            return 130;
        return 180;
    }
    readonly property int animSlideOffset: 6

    // Clima minimalista en calendario (Fase 9)
    readonly property int weatherIconSize: 22
    readonly property int weatherRefreshButtonSize: 24
    readonly property int weatherInputHeight: 34

    // Popup de rendimiento de hardware (Fase 11A)
    readonly property int hardwarePopupWidth: 368
    readonly property int hardwareCardPadding: 10
    readonly property int hardwareChartHeight: 42
    readonly property int hardwareChartLineWidth: 2
    readonly property int hardwareHistoryMaxSamples: 30
    readonly property color hardwareTempWarnColor: danger
    readonly property color chartGridColor: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.08)
    readonly property color chartCpuColor: surfaceAccent
    readonly property color chartCpuFill: Qt.rgba(surfaceAccent.r, surfaceAccent.g, surfaceAccent.b, 0.18)
    readonly property color chartRamColor: textPrimary
    readonly property color chartRamFill: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.13)
    readonly property color chartGpuColor: textSecondary
    readonly property color chartGpuFill: Qt.rgba(textSecondary.r, textSecondary.g, textSecondary.b, 0.15)
    readonly property color chartVramColor: Qt.rgba(
        surfaceAccent.r * 0.65 + textSecondary.r * 0.35,
        surfaceAccent.g * 0.65 + textSecondary.g * 0.35,
        surfaceAccent.b * 0.65 + textSecondary.b * 0.35,
        1.0
    )
    readonly property color chartVramFill: Qt.rgba(chartVramColor.r, chartVramColor.g, chartVramColor.b, 0.16)

    // Hub Central unificado (Calendario + Clima + Eventos iCal + Notificaciones, Fase 11A)
    readonly property int hubWidth: 688
    readonly property int hubLeftColumnWidth: 308
    readonly property int hubMaxHeight: 600
    readonly property int hubEventDotSize: 4
    readonly property int hubEventsMaxHeight: 152
    readonly property int hubNotifMinHeight: 160
    readonly property int hubFocusBorderWidth: 1

    // Reproductor de música modo Ondas (Fase 11B)
    readonly property int musicWavesPopupWidth: 360
    readonly property int musicWavesArtSize: 120
    readonly property int musicWavesHeight: 84
    readonly property int musicWavesBarWidth: 5
    readonly property int musicWavesBarGap: 4
    readonly property color musicWaveFillTop: Qt.rgba(surfaceAccent.r, surfaceAccent.g, surfaceAccent.b, 0.34)
    readonly property color musicWaveFillBottom: Qt.rgba(surfaceAccent.r, surfaceAccent.g, surfaceAccent.b, 0.04)
    readonly property color musicWaveLineSecondary: Qt.rgba(surfaceAccent.r, surfaceAccent.g, surfaceAccent.b, 0.42)
    readonly property color musicWaveBaseline: Qt.rgba(textPrimary.r, textPrimary.g, textPrimary.b, 0.14)

    // Menú de sesión a pantalla completa (Fase 11B)
    readonly property int sessionFullscreenCardSize: 152
    readonly property int sessionFullscreenCardGap: 20
    readonly property int sessionFullscreenIconSize: 34
    readonly property int sessionFullscreenTitleSize: 24
    readonly property color sessionFullscreenBackdrop: Qt.rgba(
        background.r,
        background.g,
        background.b,
        Math.min(0.88, Math.max(0.62, panelOpacity * 0.92))
    )
    readonly property color sessionFullscreenCardBg: Qt.rgba(
        surfaceElevated.r,
        surfaceElevated.g,
        surfaceElevated.b,
        Math.min(0.92, Math.max(0.45, panelOpacity * 0.80))
    )
    readonly property color sessionFullscreenCardFocusBg: Qt.rgba(
        surfaceActive.r,
        surfaceActive.g,
        surfaceActive.b,
        Math.min(0.96, Math.max(0.60, panelOpacity * 0.95))
    )

    // Colores calculados con opacidad lista para usar en módulos (efecto glass legible sobre ventanas abiertas)
    readonly property color transparent: "transparent"
    readonly property color barBackground: Qt.rgba(background.r, background.g, background.b, barOpacity)
    readonly property color popupBackground: Qt.rgba(
        surface.r,
        surface.g,
        surface.b,
        Math.min(0.97, Math.max(0.60, panelOpacity + 0.06))
    )
    readonly property color glassSurface: popupBackground
    readonly property color glassCardBackground: Qt.rgba(
        surfaceElevated.r,
        surfaceElevated.g,
        surfaceElevated.b,
        Math.min(0.97, Math.max(0.56, panelOpacity * 0.92))
    )
    readonly property color glassCardHoverBackground: Qt.rgba(
        surfaceHover.r,
        surfaceHover.g,
        surfaceHover.b,
        Math.min(0.98, Math.max(0.64, panelOpacity * 0.96))
    )
    readonly property color glassCardActiveBackground: Qt.rgba(
        surfaceActive.r,
        surfaceActive.g,
        surfaceActive.b,
        Math.min(0.99, Math.max(0.70, panelOpacity * 0.99))
    )
    readonly property color glassOverlayBackground: Qt.rgba(
        background.r,
        background.g,
        background.b,
        Math.min(0.96, Math.max(0.52, panelOpacity * 0.88))
    )
    readonly property color glassTrackBackground: Qt.rgba(
        surfaceHover.r,
        surfaceHover.g,
        surfaceHover.b,
        Math.min(0.95, Math.max(0.50, panelOpacity * 0.86))
    )
    readonly property color scrimBackground: Qt.rgba(background.r, background.g, background.b, scrimOpacity)
    readonly property color pillBackground: Qt.rgba(
        surfaceElevated.r,
        surfaceElevated.g,
        surfaceElevated.b,
        Math.min(0.92, Math.max(0.40, barOpacity * 0.86))
    )
    readonly property color pillHoverBackground: Qt.rgba(
        surfaceHover.r,
        surfaceHover.g,
        surfaceHover.b,
        Math.min(0.96, Math.max(0.52, barOpacity * 0.94))
    )
    readonly property color pillActiveBackground: Qt.rgba(
        surfaceActive.r,
        surfaceActive.g,
        surfaceActive.b,
        Math.min(0.98, Math.max(0.58, panelOpacity * 0.96))
    )
    readonly property color badgeBackground: Qt.rgba(
        surfaceElevated.r,
        surfaceElevated.g,
        surfaceElevated.b,
        Math.min(0.94, Math.max(0.38, panelOpacity * 0.84))
    )
    readonly property color accentHoverOverlay: Qt.rgba(textInverse.r, textInverse.g, textInverse.b, 0.10)
}
