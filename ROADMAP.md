# Roadmap — `mi-shell-KDE`

Plan de evolución modular de la desktop shell sobre Fedora + KDE Plasma 6 (Wayland) + Quickshell.

## Fase 0 — Auditoría y entorno base (Completada)
- Verificación de Fedora 45, KDE Plasma 6.8.4, Qt 6.12.1, Wayland y monitor `1920x1080 @ 60 Hz`.
- Instalación de `quickshell 0.2.1` desde el repositorio oficial de Fedora 45.
- Verificación de PipeWire (`wpctl`) y herramientas del sistema.

## Fase 1 — Arquitectura modular + MVP funcional (Completada)
- Estructura desacoplada: `shell.qml`, `config/Config.qml`, `theme/Theme.qml`, `services/`, `modules/bar/`, `scripts/`.
- Barra minimalista oscura configurable (`"top"` / `"bottom"`, opacidad `0.92`):
  - Izquierda: botón/logo de inicio, indicador interactivo de escritorios virtuales reales de KWin (D-Bus) y botón de Vista General (`Overview`).
  - Centro: fecha y hora con popup de calendario mensual navegable (`Esc` + clic afuera).
  - Derecha: CPU y RAM, control de volumen PipeWire (clic para mutear, rueda para ajustar) y menú de sesión (bloquear, reiniciar, apagar con confirmación, `Esc` + clic afuera).
- Scripts `install.sh` (symlink) y `dev.sh` (ejecución con logs en terminal).

## Fase 2 — Launcher de apps + historial del portapapeles (Completada)
- `modules/launcher/`: lanzador rápido de aplicaciones (`DesktopEntries`: sistema, usuario y Flatpak) con búsqueda instantánea/difusa, iconos reales y navegación completa por teclado.
- `services/AppsService.qml` y `services/ClipboardService.qml` integrados con KDE Klipper (vía `busctl` / `qdbus-qt6` / `dbus-monitor`).
- Pestaña secundaria para historial del portapapeles (búsqueda, copiar con clic/`Enter` y limpiar historial con confirmación).
- Toggle desde `Config.qml` (`enableLauncher`) y comandos IPC (`quickshell ipc -c mi-shell-KDE call launcher ...`).

## Fase 3 — Dock + widget de música MPRIS (Completada)
- `modules/dock/`: dock flotante minimalista configurable (`bottom` / `left` / `right`, `autoHide`, `dockBottomOffset` y `pinnedApps` / alias `dockPinnedApps`). Queda como módulo opcional apagado por defecto (`enableDock: false`) al unificarse en la barra única.
- `modules/media/`: componentes compartidos (`MusicPopup.qml`, `RoundedImage.qml`, `MediaGlyph.qml`) reutilizables tanto desde la barra (`top`/`bottom`) como desde el dock.
- `services/MediaService.qml` usando `Quickshell.Services.Mpris` (detección de reproductores activos, selector, metadatos, carátula, progreso y controles).
- Apps ancladas (`dev.zed.Zed.desktop` incluido) y cápsula compacta de música integradas en la barra única.

## Fase 4 — Panel de ajustes rápidos / Control Center (Completada)
- Servicios livianos en `services/`:
  - `NetworkService.qml` (`nmcli`): estado de red Wi-Fi/Ethernet, toggle Wi-Fi y lista rápida de redes cercanas con botón conectar/desconectar.
  - `BluetoothService.qml` (`bluetoothctl`): estado del adaptador, toggle encender/apagar y dispositivos emparejados con conectar/desconectar.
  - `SystemService.qml` ampliado (`Quickshell.Services.Pipewire`): salidas y entradas reales de audio, cambio de predeterminado con un clic, volumen y mute de salida y micrófono.
  - `ControlService.qml`: perfiles de energía vía D-Bus (`tuned-ppd` / `org.freedesktop.UPower.PowerProfiles`), toggle de Luz nocturna de KDE Plasma (KWin D-Bus + `kwriteconfig6`) y toggle "Mantener despierto" (`systemd-inhibit` con liberación limpia).
- `modules/controlcenter/`: popup flotante minimalista (`Overlay`, `WlrKeyboardFocus.Exclusive`, `Esc` + clic afuera, posicionado tanto en `"top"` como `"bottom"`) con sliders de audio/micrófono, selectores inline de dispositivos, cuadrícula de toggles rápidos y subvistas desplegables para Wi-Fi y Bluetooth.
- Comando IPC: `quickshell ipc -c mi-shell-KDE call controlcenter toggle`.

## Fase 5 — Bandeja del sistema, configuración visual, persistencia y uso diario (Completada)
- **Bandeja del sistema (`SystemTray`):** `modules/bar/TrayStrip.qml` y `modules/bar/TrayMenu.qml` usando `Quickshell.Services.SystemTray` y `QsMenuOpener` (iconos reales, tooltips, clic izquierdo para activar, clic derecho para menú contextual con submenús, checkboxes y cierre con `Esc`/clic afuera), activable con `Config.barShowTray`.
- **Persistencia ampliada + acento de KDE:** `config/Config.qml` guarda y carga `barPosition`, `uiScale`, `barOpacity`, `barShowPinnedApps`, `barShowMedia`, `barShowTray`, `enableDock`, `dockAutoHide`, `dockBottomOffset`, `syncKdeAccent` y `pinnedApps` en `~/.config/mi-shell-KDE/user-config.json`, más `resetToDefaults()`. `services/KdeThemeService.qml` lee `~/.config/kdeglobals` (`AccentColor` o respaldo en `[Colors:Selection]` → `BackgroundNormal`) y lo conecta de forma opcional a `theme/Theme.qml` preservando el contraste oscuro.
- **Panel de configuración visual (`modules/settings/`):** `Settings.qml` y `SettingsSwitch.qml` (capa `Overlay`, `WlrKeyboardFocus.Exclusive`, `Esc`/clic afuera, scroll en 1080p) con controles en vivo y confirmación inline para restaurar valores por defecto. Accesible desde el engranaje del `ControlCenter` y vía IPC (`quickshell ipc -c mi-shell-KDE call settings toggle`).
- **Autostart y documentación de uso diario:** `scripts/autostart.sh` (`--enable`, `--disable`, `--status`) basado en servicio systemd de usuario (`graphical-session.target`) y guía actualizada en `README.md`.

## Fase 6 — Pulido estético y personalización avanzada (Completada)
- **Barra acoplada vs flotante:** `barStyle` (`"docked"` por defecto / `"floating"`) y `barFloatingMargin` persistidos en `user-config.json`. En `"docked"` la barra va pegada al borde (`exclusiveZone` exacto igual al alto de la barra, sin bordes redondeados y con borde sutil de 1 px hacia las ventanas); todos los popups (`CalendarPopup`, `SessionPopup`, `ControlCenter`, `MusicPopup`, `TaskContextMenu`, `TrayMenu`) se posicionan mediante `barWindow.popupEdgeOffset` para mantener siempre la misma separación visual en `"docked"`/`"floating"` y `"top"`/`"bottom"`.
- **Paletas de colores en vivo:** `colorPreset` persistido con 5 paletas oscuras equilibradas (`"monochrome"`, `"tokyo-night"`, `"catppuccin-mocha"`, `"nord"`, `"gruvbox-dark"`) definidas en una fuente única en `theme/Theme.qml` y compatibles con `syncKdeAccent` (solo pisa el acento).
- **Ecualizador de música (`cava`):** `services/AudioVisualizerService.qml` detecta `cava` (`available: false` sin warnings si falta) y lo ejecuta en modo `raw/ascii` (16 barras, 35 FPS) únicamente cuando `Config.enableMusicVisualizer` y `MediaService.isPlaying` están activos, con cierre limpio al pausar/salir. Componente `modules/media/AudioVisualizer.qml` integrado en `MusicPopup.qml` y versión compacta (5 barras) en la cápsula de música de `Bar.qml`.
- **Animaciones de la shell y efectos de KWin:** `animationPreset` (`"smooth"` / `"snappy"` / `"none"`) vinculado a `Theme.animFast`, `Theme.animNormal` y `Theme.animSlow`, con transiciones de entrada/salida (opacidad + leve escala/desplazamiento) en `Launcher`, `ControlCenter`, `Settings`, `MusicPopup`, `CalendarPopup` y `SessionPopup`, más botón directo al módulo nativo `kcm_kwin_effects` (`kcmshell6 kcm_kwin_effects`).
- **Panel de Configuración ampliado (`modules/settings/Settings.qml`):** controles de estilo de barra y margen flotante condicional, muestras visuales de paleta, selector de animaciones, botón de efectos de ventanas de KDE, interruptor del ecualizador con estado de detección de `cava` y `resetToDefaults()` actualizado.

## Fase 7 — Puente nativo de ventanas en Rust (Completada)
- **Crate nativo liviano (`native/kwin-window-bridge/`):** reemplazo completo de `scripts/kwin-window-bridge.py` (Python + GLib/GI) por el binario nativo `mi-shell-kde-window-bridge` usando `zbus` (runtime `async-io`, sin `tokio`), `serde` y `serde_json`. Perfil release optimizado por tamaño (`opt-level = "s"`, `lto = true`, `codegen-units = 1`, `strip = true`), resultando en un ejecutable de **1.6 MB**.
- **Paridad total de protocolo y ciclo de vida:** registra `org.kde.miShellKDE.Windows` (`/Windows`, método `update` preservando minúsculas con `#[zbus(name = "update")]`), carga `mi-shell-kde-windows` en `org.kde.kwin.Scripting`, reporta ventanas por `stdout` y ejecuta `refresh`, `activate`, `minimize`, `close`, `restart_watcher` y `quit` desde `stdin`. Limpieza garantizada ante `EOF`, `SIGTERM`, `SIGINT`, pérdida de nombre D-Bus o `BrokenPipe` en `stdout` (descarga el script de KWin y borra el directorio temporal).
- **Compilación e integración:** `scripts/build-native.sh` compila e instala de forma atómica en `~/.local/bin/mi-shell-kde-window-bridge` (invocado automáticamente desde `scripts/install.sh`). `.gitignore` excluye `native/**/target/` y binarios compilados. `services/WindowService.qml` lanza el nuevo binario nativo y se eliminó `scripts/kwin-window-bridge.py`.
- **Benchmark real de RAM (`VmRSS`):** **3 804 kB (3.7 MB)** frente a **33 920 kB (33.1 MB)** de la versión Python + GLib/GI (**88.8% menos memoria**, ~29.4 MB ahorrados). En vivo dentro de Quickshell: **3 824 kB**.

## Fase 8 — OSD en pantalla, notificaciones propias e Isla Dinámica opcional (Completada)
- **OSD en pantalla (`services/OsdService.qml` + `modules/osd/`):** cartel flotante minimalista en capa `Overlay` (`mask: Region {}`, `WlrKeyboardFocus.None`, `enableOsd: true` persistido) que aparece ~1.8 s ante cambios reales de volumen/mute de salida, volumen/mute de micrófono y Luz nocturna, ignorando las lecturas iniciales al arrancar. Se oculta automáticamente cuando `enableDynamicIsland` está activa para evitar duplicados.
- **Notificaciones propias con historial y "No molestar" (`services/NotificationService.qml` + `modules/notifications/`):**
  - Verificación previa de dueño en `org.freedesktop.Notifications` antes de montar `NotificationServer` (en esta sesión quedó libre/activable y Quickshell tomó el bus limpiamente). Si `plasmashell` u otro daemon ya lo posee, no cuelga ni llena los logs y expone `daemonActive` / `conflictOwner` visibles en `Settings.qml` e historial.
  - Popups apilados en la esquina superior derecha respetando `barPosition` y `popupEdgeOffset` (máximo 4 visibles, `mask: Region` click-through alrededor), icono real, urgencia sutil, botones de acción reales (`NotificationAction.invoke()`), cierre con clic y pausa del temporizador al pasar el cursor.
  - Toggle persistido `doNotDisturb` integrado en `ControlCenter.qml`, `Settings.qml` y cabecera del historial (silencia popups pero conserva avisos en el historial).
  - Icono discreto de campana en `Bar.qml` con punto indicador de no leídas, panel de historial con "Limpiar todo" y cierre con `Esc`/clic afuera.
  - Comandos IPC: `notifications toggleDnd`, `notifications toggleHistory`, `notifications clear`.
- **Isla Dinámica opcional (`modules/island/`):** apagada por defecto (`enableDynamicIsland: false` persistido), flotante arriba-centro en capa `Overlay` (`barPosition: "bottom"` recomendado). En reposo muestra reloj corto o mini estado de música + `AudioVisualizer` compacto; se expande suavemente con controles rápidos de música + ecualizador o indicador OSD integrado (cierre por `Esc`, clic afuera o inactividad). Comandos IPC: `island toggle`, `island expand`, `island collapse`.
- **Configuración (`modules/settings/Settings.qml`):** nueva sección con interruptores en vivo de OSD, Notificaciones propias (con estado D-Bus real y botón de reintento si hay conflicto), No molestar e Isla Dinámica, más `resetToDefaults()` actualizado (`user-config.json` v4).

## Fase 9 — Bridge unificado en Rust, Glass global, Clima y Calculadora (Completada)
- **Cirugía fina en Rust y estabilidad de procesos (`native/kwin-window-bridge/` + `services/KWinService.qml` + `services/ClipboardService.qml`):**
  - Seguimiento reactivo de `org.kde.KWin.VirtualDesktopManager` (`desktops`, `current`, señales `currentChanged`, `desktopCreated`, `desktopRemoved`, `desktopDataChanged`, `countChanged` y `NameOwnerChanged` de `org.kde.KWin`) integrado en `mi-shell-kde-window-bridge` usando la conexión `zbus` existente. Maneja tanto `a(uss)` real de KWin 6 como `a(iss)`.
  - Eliminado completamente el proceso externo `dbus-monitor` de `KWinService.qml`. `mi-shell-kde-window-bridge` mantiene **~3.8 MB** de `VmRSS` (0 warnings, 0 errores en release).
  - `ClipboardService.qml` ahora se inicializa desde `shell.qml` e incluye reintento con backoff y espera de `WAYLAND_DISPLAY`, asegurando `wl-paste` activo de forma estable desde el arranque de `mi-shell-kde.service` y 0 procesos huérfanos al cerrar.
- **Transparencias globales ("Glass") (`config/Config.qml` + `theme/Theme.qml` + `modules/`):**
  - `panelOpacity` (`0.82` por defecto, rango `0.45`–`1.00`, persistido en `user-config.json` v5 y contemplado en `resetToDefaults()`).
  - Tokens translúcidos en `theme/Theme.qml` (`glassSurface`, `glassCardBackground`, `glassCardHoverBackground`, `glassCardActiveBackground`, `glassOverlayBackground`, `glassTrackBackground`, `glassBorderSubtle`, `glassBorder`, `glassBorderStrong`) aplicados en `Launcher`, `ControlCenter`, `Settings`, `CalendarPopup`, `MusicPopup`, `SessionPopup`, `TaskContextMenu`, `TrayMenu`, `NotificationToast`, `NotificationHistory`, `Osd` y `DynamicIsland`, con slider en vivo en `Settings.qml`.
- **Clima minimalista en calendario (`services/WeatherService.qml` + `modules/bar/CalendarPopup.qml` + `modules/settings/Settings.qml`):**
  - Open-Meteo vía `XMLHttpRequest` nativo (sin API key ni procesos extra), actualización cada 30 min, manejo silencioso sin red, botón discreto de refresco manual y mapeo WMO en español con iconos vectoriales monocromos en `IconGlyph.qml`.
  - Por defecto `enableWeather: true`, `weatherCity: "Quilmes"`, `weatherLat: -34.7206`, `weatherLon: -58.2546`.
  - Interruptor y buscador rápido de ciudad con la API de geocodificación de Open-Meteo en `Settings.qml`.
- **Calculadora rápida en el Launcher (`services/CalcService.qml` + `modules/launcher/Launcher.qml`):**
  - Evaluador aritmético seguro en JavaScript puro (parser recursivo descendente sin `eval()` ni `Function`) que soporta `+`, `-`, `*`, `/`, `%`, `^`, paréntesis y decimales con punto o coma.
  - Muestra tarjeta destacada arriba de todo en la pestaña **Aplicaciones** cuando hay al menos un operador válido; `Enter` o clic copia el resultado vía `ClipboardService.copyItem(...)` y cierra el launcher.

## Fase 10 — Fluidez visual, estética Glass, limpieza del Launcher y QoL en barra de tareas (Completada)
- **Animaciones ágiles ("Snappy") y apertura sin tirones:** duraciones ajustadas en `theme/Theme.qml` (`"smooth"`: `85/120/180 ms`, `"snappy"`: `60/90/130 ms`, `Easing.OutCubic`, `animSlideOffset: 6`). `Launcher.qml` y `ControlCenter.qml` difieren refrescos externos tras el primer frame de apertura, `ListView` del launcher incorpora `cacheBuffer`, y los iconos `IconImage` usan `asynchronous: true` junto con `backer.cache: true`.
- **Estética Glass pulida (blur nativo verificado):** Quickshell `0.2.1` no expone `org_kde_kwin_blur` ni `ext_background_effect_v1` sobre `PanelWindow` / `WlrLayershell` (aunque KWin 6.8.4 tiene cargado el efecto `blur`), por lo que no se añadieron propiedades inexistentes ni hacks. Se refinó el contraste de bordes translúcidos y se agregó el brillo interior superior sutil (`Theme.glassInnerHighlight`) en todos los popups y overlays.
- **Limpieza del Launcher:** eliminado `services/CalcService.qml`, su entrada en `services/qmldir`, la tarjeta/lógica de calculadora en `modules/launcher/Launcher.qml` y el glifo `calc` en `LauncherGlyph.qml`.
- **Volumen con rueda y clic del medio (`BarPill.qml` + `Bar.qml` + `SystemService.qml` + `OsdService.qml`):** la rueda ajusta volumen en pasos redondeados de `5%` (`0%`–`100%`) y tanto clic izquierdo como clic del medio alternan `mute`, disparando siempre el OSD propio (`OsdService.showVolumeFeedback()`).
- **Clic del medio en íconos de barra de tareas y Dock (`Config.qml` + `WindowService.qml` + `Bar.qml` + `Dock.qml` + `Settings.qml`):** `Config.taskbarMiddleClickAction` (`"new-instance"` por defecto / `"close"`, `user-config.json` v6, incluido en `resetToDefaults()`), selector en **Configuración → BARRA** y soporte en `Dock.qml` vía `WindowService.closeAppWindow(app)`.
- **Reordenar apps ancladas desde la UI (`Config.qml` + `TaskContextMenu.qml` + `Bar.qml`):** `Config.pinnedIndex(desktopId)` y `Config.movePinnedApp(fromIndex, toIndex)` con validación de límites y persistencia atómica. Acciones **Mover a la izquierda** / **Mover a la derecha** en `TaskContextMenu.qml` (deshabilitadas en extremos o si no está anclada) y arrastre horizontal directo en la barra con umbral de `8 px` escalados sin afectar clics normales.

## Fase 11A — Telemetría de hardware en Rust y Hub Central unificado (Completada)
- **Telemetría nativa en Rust (`native/kwin-window-bridge/src/telemetry.rs`):** lectura directa del kernel sin subprocesos externos ni crates adicionales (`CPU` por `/proc/stat` + `k10temp`/`coretemp`/`thermal_zone`, `RAM` por `/proc/meminfo`, `GPU`/`VRAM` `amdgpu` por `/sys/class/drm/card*/device` + `hwmon` `edge`/`junction` + RPM de ventilador), emitiendo eventos JSON `"type": "telemetry"` cada 2 s sobre el mismo proceso (`VmRSS` ~4 MB).
- **Rendimiento en vivo (`services/SystemService.qml` + `modules/bar/HardwarePopup.qml` + `modules/bar/Bar.qml`):** eliminado el polling redundante de CPU/RAM en QML. La píldora `CPU | RAM | GPU` despliega `HardwarePopup.qml` con tarjetas Glass (CPU, RAM, GPU, VRAM) y mini gráficos de historial de 30 muestras en `Canvas` liviano que pausan el redibujado cuando el popup está cerrado.
- **Feed iCal RFC 5545 (`services/icalParser.js` + `services/CalendarEventsService.qml` + `config/Config.qml`):** `Config.enableCalendarEvents` (`true`) y `Config.icalUrl` (`""`) persistidos en `user-config.json` v7 y contemplados en `resetToDefaults()`. Parser JS puro reutilizable (testeado con Node.js) con soporte para líneas plegadas, `VALUE=DATE`, UTC `Z` a hora local, `TZID` y `RRULE` semanal/mensual/anual. Descarga vía `XMLHttpRequest` cada 30 min con refresco manual.
- **Hub Central unificado (`modules/bar/CalendarPopup.qml` + `modules/settings/Settings.qml` + `shell.qml`):** dos columnas limpias: calendario mensual interactivo (puntos en días con eventos y selección de día) + clima Open-Meteo + bloque de eventos iCal a la izquierda, y **Centro de Notificaciones** integrado (*No molestar*, *Limpiar* e historial) a la derecha. La campana de la barra e IPC `notifications toggleHistory` abren este mismo Hub enfocado en notificaciones sin duplicar ventanas (`NotificationHistory` desmontado de `shell.qml`). Campo de URL iCal con botón **Probar** en `Settings.qml`.

## Fase 11B — Control directo de OBS Studio, Reproductor Ondas y Menú de Sesión a pantalla completa (Completada)
- **Control directo de OBS WebSocket v5 en Rust (`native/kwin-window-bridge/src/obs.rs` + `services/ObsService.qml`):** cliente liviano sin dependencias extra ni TLS (RFC 6455, SHA-1, SHA-256, Base64, flujo `Hello` op 0 → `Identify` op 1 → `Identified` op 2, `GetRecordStatus` y `RecordStateChanged`). Reconexión silenciosa cada 6 s cuando OBS está cerrado, manejo de código `4009` (error de contraseña), comandos por `stdin` (`obs_config`, `obs_toggle_record`, `obs_toggle_pause`, `obs_stop_record`) y eventos JSON `"type": "obs"`. Verificado contra servidor mock local en Python (`1.8 MB` de binario release, `3 988 kB` de `VmRSS` en vivo).
- **UI limpia de OBS (`Bar.qml` + `CalendarPopup.qml` + `Settings.qml`):** píldora compacta roja/ámbar + cronómetro `MM:SS` en la barra visible solo al grabar o pausar (clic izq pausa/reanuda, clic der detiene); franja **Grabar / Pausar / Detener** en el Hub Central visible solo con OBS conectado; sección **OBS STUDIO (WEBSOCKET)** en `Settings.qml`. Preferencias `enableObsControl`, `obsHost`, `obsPort` y `obsPassword` persistidas en `user-config.json` v8.
- **Reproductor de música con 2 modos (`modules/media/MusicPopup.qml`):** `Config.musicPopupMode` (`"classic"` por defecto / `"waves"`, persistido en `user-config.json` v8) con botón discreto en la cabecera del popup para alternar al vuelo entre **Clásico** (intacto) y **Ondas** (carátula destacada + visualizador reactivo de `cava` con tokens Glass/acento, sin gastar CPU cuando el popup está cerrado o en pausa).
- **Menú de sesión con 2 estilos (`modules/bar/SessionPopup.qml` + `shell.qml` + `Settings.qml`):** `Config.sessionMenuStyle` (`"compact"` por defecto / `"fullscreen"`, persistido en `user-config.json` v8). Modo **Compacto** intacto; modo **Pantalla completa** como overlay `PanelWindow` cristalino con 4 tarjetas centradas (**Bloquear**, **Cerrar sesión**, **Reiniciar**, **Apagar**), confirmación inline para reinicio/apagado, navegación por teclado (`Tab` / flechas / `Enter`) y cierre con `Esc` o clic afuera. IPC añadido: `session toggle` / `session close`.

## Pulido visual y correcciones en vivo (Completada)
- **Paleta dinámica desde el fondo (`services/WallpaperThemeService.qml` + `Config.qml` + `Theme.qml` + `Settings.qml`):**
  - Vigila `~/.config/plasma-org.kde.plasma.desktop-appletsrc` por eventos (`FileView` + debounce de `400 ms`, 0% CPU en reposo).
  - Soporta fondos estáticos (`org.kde.image` / `org.kde.slideshow`, incluyendo paquetes con `contents/images/`) y videos de `luisbocanegra.smart.video.wallpaper.reborn` (`VideoUrls` / `LastVideo`, extrayendo un fotograma representativo con `ffmpeg` cacheado por ruta y `mtime`).
  - Deriva una paleta oscura estilo Material You descartando píxeles extremos/grises y asegurando contraste WCAG AA (`background`, `surface`, `surfaceElevated`, `surfaceHover`, `surfaceActive`, `accent`, `accentSoft`, `textPrimary`, `textSecondary`, `textMuted`, `danger`).
  - Integrada como `colorPreset: "dynamic"` (**Dinámica (Fondo)**) con vista previa de muestras y botón **Reanalizar fondo** en `Settings.qml`, además de mayor opacidad/contraste de lectura en tokens Glass de `Theme.qml`.
- **Cierre con tecla `Meta` en Launcher (`modules/launcher/Launcher.qml`):** detecta `Super_L`/`Super_R`/`Meta` soltada sola (con margen de gracia de `180 ms` al abrir y cancelación automática ante cualquier combo) para cerrar el launcher de forma inmediata tanto desde el contenedor raíz como desde el campo de búsqueda.
- **Notificaciones con auto-cierre real y posición reactiva (`services/NotificationService.qml` + `NotificationPopups.qml` + `NotificationToast.qml`):** temporización centralizada en `NotificationService` (normalizando segundos/ms entre `3000` y `15000 ms`, `5000 ms` por defecto, pausa real en hover y limpieza de toasts sin borrar el historial) y anclaje automático en esquina superior derecha (`barPosition: "top"`) o inferior derecha con apilado invertido (`barPosition: "bottom"`).

## Cierre estable — `v1.0.0` (Completada)
- **Fix de 1 clic en "Detener" de OBS (`obs.rs` + `ObsService.qml` + `Bar.qml` + `CalendarPopup.qml`):**
  - `ObsService.stopRecord()` nunca queda bloqueado por `busy` ni por el temporizador anti-rebote (`busyTimer.stop(); root.busy = false;`).
  - Los botones **Detener** en `Bar.qml` y `CalendarPopup.qml` usan `preventStealing: true`, `enabled: ObsService.connected`, ocultan el tooltip al presionar y disparan en `onPressed` para evitar que `Flickable`, tooltips o pérdida de foco absorban el primer clic.
  - Nuevo test en Rust `test_idle_socket_first_command_stop_record_immediate` validando que el primer `StopRecord` en un socket TCP inactivo se escribe y flushea en `<100 ms` sin un segundo despertar de `eventfd`.
- **Selector de Emojis en el Launcher (`modules/launcher/emojiData.js` + `Launcher.qml` + `LauncherGlyph.qml` + `ClipboardService.qml` + `shell.qml`):**
  - 3.ª pestaña **Emojis** junto a **Aplicaciones** y **Portapapeles** con IPC `launcher openEmojis` y ciclado por `Tab`/`Shift+Tab`.
  - Catálogo liviano embebido (184 emojis en categorías *Caras, Gestos, Corazones, Objetos, Tecnología, Símbolos*) con palabras clave en español e inglés.
  - Lista de recientes persistida en `user-config.json` v9 (`Config.recentEmojis`).
  - Copia directa con `wl-copy` mediante `ClipboardService.copyEphemeral(...)` sin ensuciar el historial del portapapeles, con aviso discreto inline y cierre limpio.
- **Selector rápido de fondos en la shell (`services/WallpaperPickerService.qml` + `modules/wallpaper/WallpaperPicker.qml` + `ControlCenter.qml` + `shell.qml` + `config/Config.qml`):**
  - Grilla Glass 16:9 accesible desde el botón **Fondos** en `ControlCenter.qml` y por IPC `wallpaper toggle` (`open` / `close`), blindada con `Variants`/`validScreens` en Wayland.
  - Detecta automáticamente la carpeta activa de `luisbocanegra.smart.video.wallpaper.reborn` junto con `Config.wallpaperDirectories`, con filtros **Todos / Videos / Imágenes**.
  - Miniaturas `320×180` cacheadas en `~/.cache/mi-shell-KDE/wallpaper-thumbs/` (`ffmpeg` para videos solo la primera vez, Pillow para imágenes, carga asíncrona y 0% CPU en reposo).
  - Aplicación vía `qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript` respetando el formato exacto de `VideoUrls` (v2.18.0) para videos y `org.kde.image` para imágenes, disparando `WallpaperThemeService.refresh(true)` al instante para actualizar la paleta `"dynamic"`.

## Rediseño de Configuración — `v1.0.1` (Completada)
- **Panel de Configuración centrado (`modules/settings/`):** ventana de 2 columnas con barra lateral de categorías (*Apariencia*, *Interfaz y Barra*, *Hub y Clima*, *Integraciones y Fondos*), tarjetas cristalinas (`SettingsCard.qml`, `SettingsRow.qml`, `SettingsButton.qml`, `SettingsSegmented.qml`), indicadores de acento y confirmación de reseteo en 2 pasos.

## Launcher pulido y Selector de Fondos unificado — `v1.1.0` (Completada)
- **4.ª pestaña Fondos en el Launcher (`Launcher.qml` + `LauncherGlyph.qml` + `WallpaperPickerService.qml`):**
  - Integración completa del selector de fondos junto a **Apps**, **Portapapeles** y **Emojis** (`Tab` / `Shift+Tab` ciclan entre las 4 pestañas) reutilizando `WallpaperPickerService.qml` sin duplicar escaneos ni cachés.
  - Búsqueda en tiempo real por nombre de archivo (`WallpaperPickerService.filter(typeFilter, query)` insensible a mayúsculas y tildes), filtros compactos (`Todos` / `Videos` / `Imágenes`) y botón **Reescanear**.
  - Grilla 16:9 con carga asíncrona (`asynchronous: true`), badges `VIDEO`/`IMG`, borde e insignia `Activo`, navegación completa por teclado (`↑↓←→`, `Re Pág`/`Av Pág`, `Enter`), vista previa inferior, aviso discreto `Fondo aplicado` sin cerrar la ventana y actualización de `WallpaperThemeService` solo cuando la paleta `"dynamic"` está activa.
- **Unificación de IPC y menos ventanas en RAM (`shell.qml` + `ControlCenter.qml`):**
  - Retirada la instancia duplicada de `WallpaperPicker` de `shell.qml`.
  - Añadido `launcher openWallpapers`; el botón **Fondos** de `ControlCenter.qml` y el IPC `wallpaper toggle` / `open` / `close` redirigen directo a la pestaña **Fondos** del Launcher.
- **Pulido visual coherente con `Settings.qml` (`theme/Theme.qml` + `Launcher.qml`):**
  - Tarjeta más espaciosa que se adapta con fluidez a la grilla de Fondos, halo exterior sutil, brillo interior superior (`glassInnerHighlight`), barra de búsqueda protagonista con botón `×` de limpieza y selector segmentado tipo píldora para las 4 pestañas.
  - Filas de Apps con mejor respiro e indicador vertical de acento, ítems de Portapapeles estilo tarjeta, barra de categorías limpia en Emojis y pie de ayuda contextual con atajos.
  - Preservado el antirrebote de `Meta` (`_lastMetaCloseMs` / `_openedAtMs`), cancelación en combos (`Meta+L`, etc.) y blindaje `Variants` de Wayland.
  - Auditado con `0` colores/fuentes hardcodeados en `modules/launcher/`, `31/31` textos con `Text.NativeRendering`, `0` errores/warnings QML y consumo de memoria estable (~130 MB cgroup con todas las pestañas ejercitadas).

## Launcher Dual — `v1.2.0` (Completada)
- **Configuración, Ajustes e IPC (`Config.qml` + `Settings.qml` + `shell.qml`):**
  - Nueva preferencia persistida `Config.launcherLayout` (`"compact"` | `"fullscreen"`, `user-config.json` v10).
  - Selector `SettingsSegmented` **Estilo del Launcher** (*Compacto* / *Pantalla completa*) en **Configuración → Interfaz y Barra**.
  - Nuevo comando IPC `launcher toggleLayout`, manteniendo intactos `toggle`, `open`, `close`, `openClipboard`, `openEmojis`, `openWallpapers` y `wallpaper toggle`.
- **Arquitectura modular bajo demanda (`modules/launcher/` + `services/AppsService.qml`):**
  - Un único `PanelWindow` en `Launcher.qml` con `Variants` / `targetScreen` intacto, preservando antirrebote `Meta` y lanzamiento aislado en `app.slice`.
  - Subcomponentes registrados en `qmldir` y cargados con `Loader` solo para la pestaña y layout activos: `LauncherCompactList.qml`, `LauncherAppGrid.qml`, `LauncherClipboardGrid.qml`, `LauncherEmojiGrid.qml` y `LauncherWallpaperGrid.qml` (con guardas de `model` para transiciones limpias sin warnings).
  - Glifos `expand` / `collapse` en `LauncherGlyph.qml`, botón en cabecera y atajo `Ctrl+M` / `F11` para alternar en vivo sin cerrar el Launcher.
  - `AppsService.qml` expone `primaryCategory` en español para la barra inferior de detalles.
- **Pulido visual en ambos modos (`theme/Theme.qml` + `modules/launcher/`):**
  - **Compacto:** pestañas segmentadas repartidas de forma simétrica a todo el ancho, acciones contextuales en sub-barra dedicada y mayor opacidad del fondo (`launcherSurfaceBg` / `launcherBackdrop`) para evitar transparencia molesta sobre ventanas claras.
  - **Pantalla completa:** velo oscuro (`launcherFullscreenBackdrop`, opacidad `0.88`) con halo radial superior sutil en `Canvas` (0 CPU en reposo), buscador centrado protagonista (`620×52 px`), banda **Fijadas** + grilla de Apps de **6 columnas** (5 en pantallas angostas) con íconos de `56 px`, escala sutil (`1.04`) y barra inferior con descripción/`Flatpak`/categoría; **Portapapeles** en grilla de **2 columnas**; **Emojis** en 10–12 columnas con vista previa prominente; **Fondos** 16:9 en **4 columnas** con aviso `Fondo aplicado`.
- **Limpieza y verificación:**
  - Eliminado el módulo huérfano `modules/wallpaper/` (`WallpaperPicker.qml` y `qmldir`).
  - `0` colores/fuentes hardcodeados en `modules/launcher/` y `modules/settings/`, `46/46` `Text`/`TextInput` con `Text.NativeRendering`, `Math.round(...)` en todas las medidas escaladas y `qmllint-qt6` limpio sin warnings propios.
  - Probados por IPC todos los modos y pestañas en `mi-shell-kde.service`: `0` errores/warnings QML y memoria estable (**~127 MB** cgroup).

## Rediseño del Launcher — `v1.3.0` (Completada)
- **Alternancia de vista en Ajustes rápidos (sin `Ctrl+M`):**
  - `Config.launcherLayout` actualizado a `"grid"` (por defecto) | `"list"` (`user-config.json` v11), migrando automáticamente `"fullscreen"` → `"grid"` y `"compact"` → `"list"`.
  - Agregados `Config.recentApps` y `Config.hiddenApps` (persistidos con helpers `addRecentApp`, `isHiddenApp` y `toggleHiddenApp`).
  - Nuevo toggle directo **Launcher: Cuadrícula / Lista** en `ControlCenter.qml` con glifos vectoriales `grid`/`list` en `ControlGlyph.qml`, sincronizado con `Settings.qml` y el IPC `launcher toggleLayout`.
  - Eliminado por completo el atajo `Ctrl+M` / `F11` y sus referencias en el pie de ayuda.
- **Tarjeta flotante centrada, opaca y de 3 columnas (`Launcher.qml` + `Theme.qml`):**
  - Tarjeta de `880 × 560 px`, esquinas `22 px`, doble halo de sombra exterior, borde hairline y fondo denso mate (`launcherCardBg`, opacidad `0.95` y teñido sutil con `Theme.background` en paleta `"dynamic"`) rodeada por scrim suave click-away.
  - Cabecera unificada en 1 sola fila: buscador tipo píldora (con `×` y chip `Esc`), botón compacto **Cuadrícula / Lista** y pestañas tipo píldora (**Apps**, **Emojis**, **Portapapeles**, **Fondos**).
  - Rail vertical izquierdo de categorías reales (`AppsService.availableCategories`) con glifos vectoriales en `LauncherGlyph.qml` y tooltip discreto.
  - Índice alfabético vertical **A–Z** clicable y arrastrable a la derecha en Apps Cuadrícula.
- **Vistas modulares bajo demanda (`Loader`):**
  - `LauncherAppGrid.qml`: fila superior limpia **Fijadas** (o **Recientes**), grilla virtualizada de **5 columnas** con íconos grandes sin cajas en reposo y enlace sutil para mostrar/ocultar apps ocultas.
  - `LauncherAppList.qml` (reemplaza `LauncherCompactList.qml`): vista dividida con lista vertical escaneable + panel derecho de detalle (ícono grande, descripción, categoría, badges y botones **Abrir**, **Fijar/Desfijar**, **Ocultar**).
  - Menú contextual de clic derecho (**Abrir**, **Fijar/Desfijar**, **Ocultar/Mostrar**) dentro de la tarjeta.
  - `LauncherEmojiGrid.qml`, `LauncherClipboardGrid.qml` y `LauncherWallpaperGrid.qml` adaptados a la misma tarjeta `880 × 560 px` sin saltos de tamaño.
- **Verificación:**
  - `0` colores/fuentes hardcodeados en `modules/launcher/` y `modules/controlcenter/`, `91/91` `Text`/`TextInput` con `Text.NativeRendering`, `0` errores en `qmllint-qt6` y `0` warnings/errores QML en `mi-shell-kde.service`.
  - Probados por IPC `launcher toggle`, `launcher toggleLayout`, `launcher openEmojis`, `launcher openClipboard`, `launcher openWallpapers`, `controlcenter toggle` y `settings toggle`; memoria estable (**~123.3 MB** cgroup).

## Hub Central unificado — `v1.4.0` (Completada)
- **Un solo Hub flotante con carga bajo demanda (`modules/hub/` + `theme/Theme.qml` + `config/Config.qml`):**
  - Nuevo interruptor `Config.enableHub: true` y tokens dedicados en `Theme.qml` reutilizando el lenguaje visual exacto de la tarjeta mate opaca de `Launcher.qml` (`840 × 540 px`, radio `22 px`, doble halo exterior, brillo hairline interior y scrim click-away).
  - Rail vertical izquierdo (`54 px`) con botones circulares (`36 × 36 px`) para las 4 secciones (`calendar`, `performance`, `music`, `quicksettings`), tooltips discretos, puntos indicadores de notificaciones/OBS y botón inferior directo a **Configuración**.
  - 4 subvistas desacopladas cargadas exclusivamente vía `Loader` (desmontadas al cambiar de pestaña o cerrar el Hub): `HubCalendarView.qml`, `HubPerformanceView.qml`, `HubMusicView.qml` y `HubQuickSettingsView.qml`.
- **Lectura liviana de uptime (`services/SystemService.qml`):**
  - Lectura directa de `/proc/uptime` vía `FileView` (sin subprocesos) expuesta como `SystemService.uptimeText` (`Activo X h Y min`).
- **Integración limpia en `Bar.qml` y `shell.qml`:**
  - Retirados los montajes duplicados de `CalendarPopup`, `HardwarePopup`, `MusicPopup` (desde `Bar.qml`; se conserva para `Dock.qml` opcional) y `ControlCenter` (desde `shell.qml`), preservando intactos `NotificationPopups` (`NotificationToast`) y las notificaciones flotantes.
  - Clics en Fecha/Hora, CPU/RAM/GPU, Música, Campana, OBS y Ajustes rápidos abren o alternan la pestaña correspondiente sin parpadear.
  - Nuevo IPC `hub toggle` / `hub open <tab>` / `hub close`, manteniendo retrocompatibilidad total en `controlcenter`, `calendar`, `music`, `performance` y `notifications toggleHistory`.
- **Verificación:**
  - `0` colores/fuentes hardcodeados en `modules/hub/`, `102/102` `Text`/`TextInput` con `Text.NativeRendering`, `0` errores y `0` warnings `Quick.layout-positioning` en `qmllint-qt6`.
  - Probadas por IPC todas las pestañas del Hub, alternancia sin parpadeo, compatibilidad heredada y apertura de `settings`, con `0` errores/warnings en `journalctl --user -u mi-shell-kde.service` y `log.qslog`, y memoria heap (`anon`) estable (**~108.7 MB**).

## Notificaciones interactivas con redirección y foco en KWin — `v1.5.0` (Completada)
- **Foco fiable en KWin (`native/kwin-window-bridge/src/main.rs` + `services/WindowService.qml`):**
  - El script `activate` en Rust cambia primero al escritorio virtual destino (solo si la ventana no está en el escritorio actual), desminimiza si hace falta y aplica `workspace.activeWindow = w`, con 2 nuevos tests unitarios (`12/12` en `cargo test`, `0` warnings en release).
  - `WindowService` añade emparejamiento puntuado de notificaciones (`findAppForNotification`, `findWindowForNotification`, `activateWindowForNotification`) usando `desktopEntry`, `resourceClass`, `resourceName`, `appName`, grupos de alias comunes (`brave`/`brave-browser`/`brave-origin`, etc.) y título de ventana como fallback para web apps/PWAs.
- **Acciones vivas y cascada de activación (`services/NotificationService.qml`):**
  - `NotificationServer` habilita `actionsSupported: true`, `actionIconsSupported: true` y `bodyHyperlinksSupported: true` (verificado vía `GetCapabilities`).
  - Expirar un popup visual o recibir avisos en *No molestar* ya **no** llama a `expire()`/`dismiss()`: las notificaciones siguen vivas en `_liveObjects` mientras permanecen en el historial (liberándose al superar el máximo, descartar, limpiar o abrir).
  - `activateNotification(id)` invoca `"default"` si sigue viva, garantiza el foco en KWin (con delay de `75 ms` tras `default.invoke()`, o inmediato sin `"default"`), lanza la app aislada vía `AppsService.launch(...)` si no hay `"default"` ni ventana abierta, y emite `notificationActivated(id)` para cerrar el Hub limpiamente.
  - `invokeAction(id, actionIdentifier)` dispara acciones explícitas y enfoca la ventana cuando corresponde (evitando robar foco en acciones de fondo como copiar, descartar o marcar como leído).
- **UI clickeable en toasts y Hub (`modules/notifications/NotificationToast.qml` + `modules/hub/HubCalendarView.qml` + `modules/hub/Hub.qml`):**
  - Tarjetas clickeables con hover sutil y `Qt.PointingHandCursor`, botón `×` independiente (`z: 10`) y fila inferior compacta de botones de acción (`Layout.fillHeight: false`, altura fija, `Layout.minimumWidth: 0`, `clip: true`).
  - `Hub.qml` escucha `NotificationService.onNotificationActivated` para cerrarse automáticamente y dejar visible la ventana enfocada.
- **Verificación:**
  - `0` colores/fuentes hardcodeados y `0` textos sin `Text.NativeRendering` en `modules/notifications/` y `modules/hub/`, `0` errores y `0` warnings reales en `qmllint-qt6`, `12/12` tests en Rust.
  - Verificado en vivo en `mi-shell-kde.service` con `notify-send` y `dbus-monitor`: los avisos permanecen vivos tras expirar el toast y `notifications clear` emite `NotificationClosed` limpiamente; `0` errores/warnings en `journalctl` y `log.log`, bridge nativo en **~4.0 MB** de `VmRSS`.

## Perfil personalizable en el Hub Central — `v1.6.0` (Completada)
- **Configuración y detección liviana (`config/Config.qml` + `services/SystemService.qml`):**
  - Nuevas claves persistidas en `user-config.json` v12: `showHubProfile` (`true`), `profileName` (`""`, usa `$USER` si está vacío) y `profileAvatarPath` (`""`, usa `~/.face.icon`/`~/.face` o iniciales).
  - Detección única al iniciar en `SystemService.qml` (sin polling ni subprocesos repetitivos) de `systemUsername`, `systemHostname` (`/proc/sys/kernel/hostname` vía `FileView`) y `defaultAvatarPath` (`~/.face.icon` / `~/.face`), junto con helpers `localPathToFileUrl`, `profileInitials`, `effectiveProfileName`, `effectiveAvatarUrl` y `profileSubtitle`.
- **Cabecera de perfil en el Hub (`theme/Theme.qml` + `modules/hub/HubAvatar.qml` + `modules/hub/Hub.qml`):**
  - Tokens centralizados en `Theme.qml` (`hubProfileBarHeight: 56`, `hubAvatarSize: 38`, `hubAvatarSettingsSize: 44`, `hubAvatarDecodeSize: 96`, bordes/fondos y `hubCardTotalHeight` que suma la cabecera cuando `Config.showHubProfile` es `true` para conservar intacto el alto útil de las 4 subvistas).
  - Componente reutilizable `HubAvatar.qml` con recorte circular vía `QtQuick.Effects` `MultiEffect`, decodificación asíncrona acotada a `96×96 px`, borde hairline de acento y fallback automático a iniciales.
  - Barra superior con avatar, nombre en negrita, subtítulo `usuario@host · uptime`, chip de pestaña activa, botón `×` de cierre y salto directo a **Configuración → Hub y Clima** al hacer clic en el bloque de perfil.
- **Selector en Configuración (`modules/settings/Settings.qml` + `shell.qml`):**
  - Tarjeta **Perfil del Hub** arriba de todo en la pestaña **Hub y Clima** (respetando el layout de `SettingsRow.qml` de `v1.4.1`): toggle de visibilidad, input de **Nombre visible** con botón **Aplicar** y fila **Foto de perfil** con vista previa circular en vivo (`44×44 px`), botón **Elegir foto** (`kdialog --getopenfilename` asíncrono ocultando temporalmente la superficie `Overlay` para que el diálogo nativo reciba foco/clics en Wayland) y botón **Quitar**.
- **Verificación:**
  - `0` colores/fuentes hardcodeados y `0` textos sin `Text.NativeRendering` en `modules/hub/` y `modules/settings/`, `Math.round(...)` en todas las dimensiones escaladas y `qmllint-qt6` sin errores ni warnings nuevos.
  - Reinicio limpio de `mi-shell-kde.service`, pruebas IPC de `hub open calendar`, `performance`, `music`, `quicksettings` y `settings open`/`close` con `0` errores/warnings en `journalctl --user -u mi-shell-kde.service` y memoria cgroup estable (**~133.3 MB**, pico `180.6 MB`).

## Pulido estable, respaldo y empaquetado reproducible — `v1.8.0` (Completada)
- **Retiro limpio del experimento de `v1.7.0`:**
  - Archivado intacto en la rama local `archive/v1.7.0-tiling` antes de revertir limpiamente `v1.6.0..v1.7.0` en `main` (sin `git push --force`).
  - Compatibilidad verificada con `user-config.json` v13: las claves `tiling*` se ignoran al leer y se normalizan a `version: 12` al guardar, preservando perfil, avatar, clima, iCal y apps fijadas.
  - Descarga en vivo de `mi-shell-kde-tiling` en KWin, eliminación de `$XDG_RUNTIME_DIR/mi-shell-kde-tiling.js`, `cargo test` (`12/12`, `0` warnings) y reinstalación de `~/.local/bin/mi-shell-kde-window-bridge` (`1.8 MB`).
- **Purga de deuda técnica y warnings:**
  - Eliminados 4 componentes huérfanos ya reemplazados por el Hub Central (`CalendarPopup.qml`, `HardwarePopup.qml`, `ControlCenter.qml` y `NotificationHistory.qml`) y actualizados sus `qmldir`, conservando `ControlGlyph.qml`, `ControlSlider.qml`, `MusicPopup.qml` y `Dock.qml`.
  - Agregado `pragma ComponentBehavior: Bound` en `HubQuickSettingsView.qml`, `Settings.qml` y `shell.qml`, y corregido `ControlService.qml` (`exitStatus === 0`), logrando **0 warnings reales** en `qmllint-qt6` sobre los archivos clave.
  - Auditoría de `0` colores/fuentes hardcodeados y `0` `Text`/`TextInput` sin `Text.NativeRendering` en todo `modules/*/*.qml`.
  - Auditoría de timers y memoria: `cava`, sparklines y reloj de uptime pausan cuando no corresponden; memoria en reposo **128.1 MB** cgroup (**103.8 MB** `anon`), **133.9 MB** (**109.5 MB** `anon`) tras ejercitar Hub y Configuración, y bridge nativo en **4.0 MB** (`VmRSS`).
- **Exportar e importar configuración (`Config.qml` + `Settings.qml` + `ControlGlyph.qml` + `shell.qml`):**
  - Nuevos métodos `exportConfigToPath(filePath)` e `importConfigFromPath(filePath)` con escritura atómica, validación estricta del JSON antes de modificar estado activo y señales de feedback (`configExportFinished` / `configImportFinished`), además de IPC `config exportConfig` / `importConfig`.
  - Tarjeta **Respaldo de configuración** al final de *Apariencia* en `Settings.qml` usando `kdialog` nativo (ocultando temporalmente `Overlay` y soltando foco exclusivo mientras el diálogo está abierto) con glifos vectoriales `export` / `import` y aviso discreto de éxito o error.
- **Empaquetado reproducible:**
  - `install.sh`: chequeo de dependencias obligatorias/opcionales en Fedora con comando exacto de `dnf install`, compilación del bridge Rust, symlink idempotente (con respaldo si hubiera carpeta real) y activación de `mi-shell-kde.service`.
  - `uninstall.sh`: detiene/deshabilita y elimina la unidad systemd, symlink y binario Rust; conserva `user-config.json` por defecto y borra config/caché solo con `--purge`.
  - `scripts/doctor.sh`: diagnóstico en 1 comando (entorno, symlink, binario/RSS, servicio systemd, memoria cgroup `actual`/`anon`/`pico`, herramientas, `qmllint-qt6` y `journalctl` de la instancia activa).

## Selector de carpetas nativo y Launcher estilo KDE — `v1.9.0` (Completada)
- **Fix del selector de carpetas de fondos (`config/Config.qml` + `services/WallpaperPickerService.qml` + `modules/settings/Settings.qml` + `modules/controlcenter/ControlGlyph.qml`):**
  - Nuevas claves persistidas compatibles con `user-config.json` v12 (`wallpaperImageDir` y `wallpaperVideoDir`, sincronizadas con `wallpaperDirectories` e inferidas automáticamente desde configuraciones existentes).
  - Saneamiento estricto (`normalizeWallpaperDirectory`, `_cleanSingleWallpaperEntry` y `_sanitizeWallpaperDirectories`): elimina `file://`, decodifica URIs, descarta saltos de línea/archivos multimedia arrastrados desde Dolphin y limpia automáticamente entradas corruptas previas (más guarda defensiva en Python dentro de `WallpaperPickerService.qml`).
  - Flujo asíncrono idéntico al de `v1.6.0`/`v1.8.0` para **Carpeta de fondos de imagen** y **Carpeta de fondos animados** (glifo `folder`): oculta temporalmente la ventana `Overlay` de `Settings`, suelta `WlrKeyboardFocus.Exclusive`, ejecuta `kdialog --getexistingdirectory` con fallbacks seguros (`$HOME/Vídeos/fondos animados` → `$HOME/Vídeos` → `$HOME/Videos` → `$HOME/Imágenes` → `$HOME/Pictures` → `$HOME`), persiste y refresca la lista solo si `exitCode === 0`, reabre `Settings` en la categoría `integrations`, restaura foco y muestra aviso breve de la ruta aplicada.
- **Modo de Launcher estilo KDE (`config/Config.qml` + `theme/Theme.qml` + `modules/launcher/` + `modules/settings/Settings.qml` + `shell.qml`):**
  - Preferencia persistida `Config.launcherStyle` (`"center"` por defecto | `"kde"`, sanitizador, `setLauncherStyle`, `resetToDefaults()`, exportación/importación JSON, preservando `user-config.json` v12).
  - Tokens dedicados en `theme/Theme.qml` (`launcherKde*`) y márgenes coordinados dinámicamente con la posición/estilo de barra y dock opcional para no encimarse ni cortarse en 1080p.
  - Nueva vista compacta `LauncherKdeAppList.qml` (registrada en `qmldir` y cargada bajo demanda) reutilizando el 100% de `Launcher.qml`, `AppsService`, búsqueda, íconos, menú contextual y pestañas (`Emojis`, `Portapapeles`, `Fondos`). Conserva intacto el modo `"center"` y en `"kde"` ofrece cabecera autoenfocada, pestañas **Aplicaciones / Fijadas / Recientes**, panel lateral de categorías, lista scrolleable con descripción breve y barra inferior discreta con perfil y acciones rápidas de sesión (`lock`, `reboot`, `power` con confirmación inline).
  - Selector **Estilo del menú de aplicaciones** (*Centrado* / *Esquina inferior izquierda (estilo KDE)*) en **Configuración → Interfaz y Barra** e IPC en vivo `launcher setStyle <center|kde>`.
- **Verificación:**
  - Auditoría estática: `0` colores/fuentes hardcodeados en `modules/launcher/`, `modules/settings/` y `ControlGlyph.qml`, `100%` de `Text`/`TextInput` con `Text.NativeRendering` y `0` warnings reales en `qmllint-qt6` tras añadir `pragma ComponentBehavior: Bound` en `Launcher.qml` y `LauncherKdeAppList.qml`.
  - Probados por IPC `launcher open` (`center` y `kde`), `launcher setStyle`, `openWallpapers`, `openEmojis`, `openClipboard`, cambio en vivo y `settings open`/`close` en `mi-shell-kde.service`; saneamiento automático de `user-config.json` v12 verificado y `./scripts/doctor.sh` OK (`126.4 MB` cgroup, `107.4 MB` `anon`, bridge `4096 kB` RSS, `0` errores/warnings QML).

## Futuras ideas (por explorar)
- Perfiles de tema guardables o compartibles por archivo JSON.
- Atajos de teclado configurables desde `Settings.qml` con generador de reglas de KWin/Plasma.
- Soporte multi-monitor pulido para posiciones independientes de barra y notificaciones.
- Notificaciones agrupadas por aplicación con contador y expansión inline en el Hub.
