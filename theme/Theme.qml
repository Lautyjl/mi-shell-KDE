pragma Singleton

import QtQuick
import Quickshell
import "../config"
import "../services"

Singleton {
    id: root

    // Paleta minimalista oscura (negro / grafito / blanco)
    readonly property color background: "#0d0e11"
    readonly property color surface: "#15171c"
    readonly property color surfaceElevated: "#1c1f26"
    readonly property color surfaceHover: "#252932"
    readonly property color surfaceActive: "#2f3440"

    // Color de acento: monocromático por defecto o sincronizado con KDE Plasma
    readonly property color _defaultAccent: "#f2f4f7"
    readonly property bool usingKdeAccent: Config.syncKdeAccent && KdeThemeService.hasAccent
    readonly property color surfaceAccent: root.usingKdeAccent
        ? KdeThemeService.accentColor
        : root._defaultAccent
    readonly property real _accentLuminance: (
        0.2126 * root.surfaceAccent.r
        + 0.7152 * root.surfaceAccent.g
        + 0.0722 * root.surfaceAccent.b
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
    readonly property color textPrimary: "#f5f7fa"
    readonly property color textSecondary: "#b0b7c3"
    readonly property color textMuted: "#737b89"
    readonly property color textInverse: root._accentLuminance > 0.52 ? "#0d0e11" : "#f5f7fa"

    // Bordes y divisores
    readonly property color borderSubtle: Qt.rgba(1, 1, 1, 0.08)
    readonly property color borderStrong: Qt.rgba(1, 1, 1, 0.16)
    readonly property color divider: Qt.rgba(1, 1, 1, 0.12)

    // Acentos semánticos discretos (solo para confirmaciones / estados críticos)
    readonly property color danger: "#e06c75"
    readonly property color dangerSurface: Qt.rgba(0.878, 0.424, 0.459, 0.16)
    readonly property color dangerBorder: Qt.rgba(0.878, 0.424, 0.459, 0.40)

    // Opacidad global (barOpacity conectada en vivo a Config.barOpacity)
    readonly property real barOpacity: Config.barOpacity
    readonly property real popupOpacity: 0.96
    readonly property real mutedOpacity: 0.55
    readonly property real scrimOpacity: 0.45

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
    readonly property int launcherWidth: 620
    readonly property int launcherHeight: 500
    readonly property int launcherItemHeight: 48
    readonly property int launcherIconSize: 28
    readonly property int launcherTopOffset: 96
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
    readonly property int barMediaArtSize: 20
    readonly property int barMediaButtonSize: 22
    readonly property int barMediaTitleMaxWidth: 132
    readonly property int barMediaMaxWidth: 210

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

    // Panel de configuración visual (Fase 5)
    readonly property int settingsWidth: 460
    readonly property int settingsMaxHeight: 720
    readonly property int settingsRowHeight: 42
    readonly property int settingsSwitchWidth: 38
    readonly property int settingsSwitchHeight: 22
    readonly property int settingsSwitchThumbSize: 16
    readonly property int settingsSegmentHeight: 30
    readonly property int settingsSwatchSize: 16
    readonly property int settingsScrollBarWidth: 4

    // Duraciones de animación (ms)
    readonly property int animFast: 120
    readonly property int animNormal: 180
    readonly property int animSlow: 240

    // Colores calculados con opacidad lista para usar en módulos
    readonly property color transparent: "transparent"
    readonly property color barBackground: Qt.rgba(background.r, background.g, background.b, barOpacity)
    readonly property color popupBackground: Qt.rgba(surface.r, surface.g, surface.b, popupOpacity)
    readonly property color scrimBackground: Qt.rgba(background.r, background.g, background.b, scrimOpacity)
    readonly property color pillBackground: Qt.rgba(surfaceElevated.r, surfaceElevated.g, surfaceElevated.b, 0.90)
    readonly property color pillHoverBackground: Qt.rgba(surfaceHover.r, surfaceHover.g, surfaceHover.b, 0.96)
    readonly property color pillActiveBackground: Qt.rgba(surfaceActive.r, surfaceActive.g, surfaceActive.b, 1.0)
    readonly property color badgeBackground: Qt.rgba(surfaceElevated.r, surfaceElevated.g, surfaceElevated.b, 0.95)
    readonly property color accentHoverOverlay: Qt.rgba(textInverse.r, textInverse.g, textInverse.b, 0.10)
}
