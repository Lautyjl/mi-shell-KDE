# mi-shell-KDE `v1.9.0`

Desktop shell propia, minimalista oscura y 100% modular para **Fedora Linux + KDE Plasma 6 (Wayland)** construida con **Quickshell (QML / Qt6)**.

> Release estable **v1.9.0**. No reemplaza ni modifica el panel nativo de KDE Plasma: convive en paralelo para probar e iterar de forma segura.

## Requisitos verificados
- Fedora Linux 45 (KDE Plasma Desktop Edition)
- KDE Plasma 6.8.4 / KWin 6.8.4 (Wayland)
- Qt 6.12.1
- Quickshell `0.2.1` (`sudo dnf install -y quickshell`)
- PipeWire (`wpctl` / `Quickshell.Services.Pipewire`)
- Toolchain de Rust (`cargo` / `rustc`) para compilar el puente nativo de ventanas (`native/kwin-window-bridge/`)
- Opcional para ecualizador de música: `cava` (`0.10.2` verificado en Fedora 45, salida `raw/ascii`)
- Herramientas de red, Bluetooth y sistema: `nmcli`, `bluetoothctl`, `systemd-inhibit`, `kwriteconfig6`, `kcmshell6`, `qdbus-qt6`, `busctl`
- Clima opcional sin API key ni procesos extra: Open-Meteo (vía `XMLHttpRequest` nativo de QML)
- Perfiles de energía vía D-Bus (`org.freedesktop.UPower.PowerProfiles` / `tuned-ppd` en Fedora 45)
- Fuentes usadas por el tema: `Noto Sans` y `Fira Code`

## Estructura del proyecto
```text
mi-shell-KDE/
├── shell.qml                   # Punto de entrada mínimo (carga módulos activos + IPC)
├── config/
│   ├── qmldir
│   └── Config.qml              # Interruptores, posición, escala y parámetros
├── theme/
│   ├── qmldir
│   └── Theme.qml               # Colores, fuentes, radios, opacidad y espaciados
├── services/
│   ├── qmldir
│   ├── TimeService.qml         # Reloj, fechas y calendario mensual en español
│   ├── SystemService.qml       # Telemetría hardware (vía Rust), audio PipeWire y sesión
│   ├── KWinService.qml         # Escritorios virtuales (reactivo vía bridge Rust) y Vista General
│   ├── AppsService.qml         # Aplicaciones reales (.desktop sistema, usuario y Flatpak)
│   ├── ClipboardService.qml    # Historial del portapapeles nativo (wl-clipboard con reconexión)
│   ├── WeatherService.qml      # Clima actual y geocodificación (Open-Meteo, cada 30 min)
│   ├── CalendarEventsService.qml # Feed iCal (.ics) cada 30 min + parser RFC 5545 en JS puro
│   ├── icalParser.js           # Parser RFC 5545 (.pragma library) reutilizable y testeado
│   ├── MediaService.qml        # Control de reproductores MPRIS (metadatos, seek, selector)
│   ├── NetworkService.qml      # Red Wi-Fi/Ethernet vía nmcli (toggle + lista de redes)
│   ├── BluetoothService.qml    # Adaptador y dispositivos emparejados vía bluetoothctl
│   ├── ControlService.qml      # Perfiles de energía (D-Bus), Luz nocturna (KWin) y Keep Awake
│   ├── WindowService.qml       # Ventanas abiertas y tareas reales (KWin 6 bridge)
│   ├── ObsService.qml          # Estado y control de OBS Studio WebSocket v5 (vía Rust)
│   ├── KdeThemeService.qml     # Lectura reactiva del color de énfasis desde kdeglobals
│   ├── WallpaperThemeService.qml # Paleta dinámica oscura desde el fondo activo (imagen o video)
│   ├── WallpaperPickerService.qml # Escáner, caché de miniaturas y aplicación de fondos KDE Plasma 6
│   ├── AudioVisualizerService.qml # Ecualizador en vivo con cava (solo mientras reproduce)
│   ├── OsdService.qml          # Estado centralizado del OSD (volumen, mic, Luz nocturna)
│   └── NotificationService.qml # NotificationServer (con chequeo D-Bus) + historial y DND
├── modules/
│   ├── bar/
│   │   ├── qmldir
│   │   ├── Bar.qml             # Barra única completa (apps ancladas + bandeja + música + controles)
│   │   ├── BarPill.qml         # Contenedor interactivo reutilizable
│   │   ├── IconGlyph.qml       # Iconos vectoriales monocromos (sin depender de Nerd Fonts)
│   │   ├── SessionPopup.qml    # Popup de sesión con confirmación (Esc + clic afuera)
│   │   ├── TaskContextMenu.qml # Menú contextual de apps ancladas / ventanas abiertas
│   │   ├── TrayStrip.qml       # Bandeja del sistema real (Quickshell.Services.SystemTray)
│   │   └── TrayMenu.qml        # Menú contextual DBusMenu con submenús (QsMenuOpener)
│   ├── settings/
│   │   ├── qmldir
│   │   ├── Settings.qml        # Panel visual de configuración en vivo (Overlay, Esc + clic afuera)
│   │   └── SettingsSwitch.qml  # Interruptor reutilizable estilizado con Theme.qml
│   ├── osd/
│   │   ├── qmldir
│   │   └── Osd.qml             # Cartel OSD minimalista (Overlay, click-through, sin foco)
│   ├── notifications/
│   │   ├── qmldir
│   │   ├── NotificationGlyph.qml   # Iconos vectoriales monocromos de notificaciones
│   │   ├── NotificationToast.qml   # Toast individual con acciones reales y pausa en hover
│   │   └── NotificationPopups.qml  # Pila superior derecha respetando barPosition
│   ├── island/
│   │   ├── qmldir
│   │   └── DynamicIsland.qml   # Cápsula opcional arriba-centro (música + OSD integrado)
│   ├── media/
│   │   ├── qmldir
│   │   ├── MediaGlyph.qml      # Iconos vectoriales monocromos de música
│   │   ├── RoundedImage.qml    # Contenedor con esquinas redondeadas (carátula + respaldo)
│   │   ├── AudioVisualizer.qml # Barras minimalistas de ecualizador (normal y compacto)
│   │   └── MusicPopup.qml      # Popup MPRIS compartido (anclado en barra o dock)
│   ├── controlcenter/
│   │   ├── qmldir
│   │   ├── ControlGlyph.qml    # Iconos vectoriales monocromos de ajustes rápidos
│   │   └── ControlSlider.qml   # Slider reutilizable con rueda del ratón
│   ├── dock/                   # Módulo opcional apagado por defecto (enableDock: false)
│   │   ├── qmldir
│   │   ├── Dock.qml            # Dock flotante configurable + cápsula compacta de música
│   │   └── DockGlyph.qml       # Iconos vectoriales monocromos de música
│   ├── hub/                    # Hub Central unificado v1.4.0–v1.6.0 (carga bajo demanda)
│   │   ├── qmldir
│   │   ├── Hub.qml             # Tarjeta flotante centrada (840×540 + cabecera de perfil 56 px) + rail izquierdo
│   │   ├── HubAvatar.qml       # Avatar circular reutilizable (MultiEffect, 96×96 async o iniciales)
│   │   ├── HubCalendarView.qml # Calendario mensual, reloj/uptime, clima, notificaciones y eventos
│   │   ├── HubPerformanceView.qml # Telemetría nativa 2×2 (CPU, RAM, GPU, VRAM) con sparklines
│   │   ├── HubMusicView.qml    # Reproductor MPRIS (modos Clásico y Ondas con cava)
│   │   └── HubQuickSettingsView.qml # Audio, OBS 1-clic, Wi-Fi, BT, energía, luz nocturna, Launcher y Fondos
│   └── launcher/
│       ├── qmldir
│       ├── emojiData.js           # Catálogo liviano de emojis con búsqueda en español e inglés
│       ├── Launcher.qml           # Tarjeta flotante centrada (880×560) de 3 columnas limpias
│       ├── LauncherGlyph.qml      # Iconos vectoriales monocromos (categorías y controles)
│       ├── LauncherAppGrid.qml    # Grilla 5 col. de Apps + fila Fijadas/Recientes + índice A–Z
│       ├── LauncherAppList.qml    # Lista vertical + panel lateral de detalle y acciones
│       ├── LauncherKdeAppList.qml # Vista compacta estilo Kickoff (categorías + lista) para modo "kde"
│       ├── LauncherClipboardGrid.qml # Grilla 2 col. de tarjetas de Portapapeles
│       ├── LauncherEmojiGrid.qml  # Grilla densa de Emojis + vista previa inferior
│       └── LauncherWallpaperGrid.qml # Galería 16:9 de Fondos (3 col.)
├── native/
│   └── kwin-window-bridge/     # Crate Rust (zbus/async-io) para ventanas, escritorios y telemetría
│       ├── Cargo.toml
│       └── src/
│           ├── main.rs
│           ├── obs.rs          # Cliente liviano OBS WebSocket v5 (RFC 6455 + SHA-1/SHA-256)
│           └── telemetry.rs    # Lectura nativa de CPU, RAM, GPU y VRAM (/proc + /sys)
├── install.sh                  # Instalador completo (dependencias, bridge Rust, symlink y systemd)
├── uninstall.sh                # Desinstalador seguro (conserva user-config.json salvo --purge)
├── scripts/
│   ├── install.sh              # Crea symlink en ~/.config/quickshell/mi-shell-KDE y compila binarios nativos
│   ├── build-native.sh         # Compila e instala ~/.local/bin/mi-shell-kde-window-bridge (release)
│   ├── doctor.sh               # Diagnóstico rápido (entorno, RSS, cgroup, qmllint-qt6 y logs)
│   ├── dev.sh                  # Lanza quickshell con logs en la terminal
│   └── autostart.sh            # Gestiona el servicio systemd de usuario (enable/disable/status)
├── AGENTS.md                   # Reglas permanentes para futuras sesiones
└── ROADMAP.md                  # Plan de fases futuras
```

## Instalación, diagnóstico y desinstalación

### Instalación en un comando (`./install.sh`)
Verifica las dependencias obligatorias en Fedora / KDE Plasma 6 Wayland (`quickshell`, `cargo`, `rustc`, `ffmpeg`, `kdialog`, `wl-paste`, `python3`, `qdbus-qt6`, `systemctl`) e informa opcionales (`cava`, `spectacle`, `cliphist`), compila e instala `~/.local/bin/mi-shell-kde-window-bridge`, crea el symlink idempotente en `~/.config/quickshell/mi-shell-KDE` (respaldando si hubiera una carpeta no-symlink) y habilita/arranca `mi-shell-kde.service`:
```bash
./install.sh
```
Si solo querés enlazar y compilar sin tocar systemd, o solo recompilar el binario nativo:
```bash
./scripts/install.sh
./scripts/build-native.sh
```

### Diagnóstico rápido (`./scripts/doctor.sh`)
Reporta versiones del entorno, estado del symlink, binario Rust y su RSS real, `user-config.json`, estado de `mi-shell-kde.service`, memoria del cgroup (`actual`, `anon`, `pico`), herramientas instaladas, chequeo de `qmllint-qt6` y errores recientes en `journalctl`:
```bash
./scripts/doctor.sh
```

### Desinstalación segura (`./uninstall.sh`)
Detiene y deshabilita `mi-shell-kde.service`, elimina la unidad systemd, el symlink en `~/.config/quickshell/mi-shell-KDE` y `~/.local/bin/mi-shell-kde-window-bridge`. Por defecto **conserva** `~/.config/mi-shell-KDE/user-config.json` (agregá `--purge` si querés borrar también configuración y caché):
```bash
./uninstall.sh
# o para borrar todo:
./uninstall.sh --purge
```

### Respaldo de configuración (Exportar / Importar)
En **Configuración → Apariencia → Respaldo de configuración** podés exportar todas tus preferencias a un archivo `.json` o importar un respaldo previo usando el diálogo nativo `kdialog`. La importación valida y sanitiza el JSON antes de aplicarlo (ignorando claves obsoletas como `tiling*` de versiones anteriores). También está disponible por IPC:
```bash
quickshell ipc -c mi-shell-KDE call config exportConfig "$HOME/mi-shell-kde-config.json"
quickshell ipc -c mi-shell-KDE call config importConfig "$HOME/mi-shell-kde-config.json"
```

### Modo desarrollo con logs en consola
```bash
./scripts/dev.sh
```
Presioná `Ctrl+C` en la terminal para cerrarla.

## Controles de la barra única
- **Izquierda:**
  - Botón/logo de inicio: abre/cierra el **launcher propio** (si `Config.enableLauncher` es `false`, usa KRunner como respaldo).
  - Indicador interactivo de **escritorios virtuales reales de KDE Plasma 6** (vía KWin D-Bus): **clic** para cambiar de escritorio, **rueda del ratón** para recorrerlos.
  - Botón discreto de **Vista General (`Overview`)**: muestra todas las ventanas abiertas con un clic.
  - Separador sutil y **barra de tareas real** (`Config.barShowPinnedApps`, apps ancladas de `Config.pinnedApps` + ventanas abiertas agrupadas sin duplicar):
    - **Clic izquierdo inteligente:** si la app no está abierta la lanza; si tiene 1 ventana la minimiza si es la activa visible o la enfoca/desminimiza; si tiene 2 o más ventanas cicla entre ellas (priorizando ventanas no minimizadas si ninguna estaba activa).
    - **Clic medio:** abre una nueva instancia de la app (si tiene entrada `.desktop`).
    - **Clic derecho:** abre el menú contextual (`TaskContextMenu`) con acciones de ventana y opción para anclar/desanclar.
- **Centro:**
  - Fecha y hora: clic para abrir/cerrar el **Hub Central** (calendario mensual interactivo con puntos en días con eventos, clima Open-Meteo, eventos iCal `.ics` y **Centro de Notificaciones** integrado con *No molestar* y *Limpiar*, cierre con `Esc` o clic afuera).
  - Cápsula compacta de **música MPRIS** (`Config.barShowMedia`, visible solo cuando hay reproducción activa): mini carátula, título corto con elipsis, mini ecualizador (`cava`), botón rápido play/pause y clic para abrir el `MusicPopup` compartido (funciona tanto con `barPosition: "top"` como `"bottom"`).
- **Derecha:**
  - **Bandeja del sistema** (`Config.barShowTray`): iconos reales de aplicaciones en segundo plano (`Quickshell.Services.SystemTray`: Flameshot, Steam, etc.) con tooltip al pasar el cursor, clic izquierdo para activar, clic medio para acción secundaria, rueda del ratón para scroll y clic derecho para abrir el menú contextual real (`QsMenuOpener`, con submenús, checkboxes, cierre por `Esc` y clic afuera).
  - Indicadores `CPU`, `RAM` y `GPU` (si está disponible): clic abre el popup **Rendimiento** (`HardwarePopup.qml`) con tarjetas, temperaturas, RPM y gráficos en tiempo real.
  - Control de volumen (PipeWire): **clic** para silenciar/activar, **rueda del ratón** para subir/bajar.
  - Botón discreto de **Notificaciones** (campana, visible con `Config.enableNotifications`): muestra puntito indicador si hay avisos sin leer y estado tachado cuando **No molestar** está activo; clic abre el mismo **Hub Central** enfocado en la columna de notificaciones (sin duplicar ventanas).
  - Botón de **Ajustes Rápidos** (`ControlCenter`): abre/cierra el centro de control (incluye toggle de **No molestar** y engranaje en el header para abrir la Configuración).
  - Botón de sesión: **Bloquear**, **Reiniciar** y **Apagar** (con confirmación antes de reiniciar o apagar, cierre con `Esc` o clic afuera).

## Hub Central Unificado (`v1.4.0`–`v1.6.0`)
Los popups de **Calendario / Notificaciones / Eventos**, **Rendimiento**, **Música** y **Ajustes rápidos** viven ahora integrados en un único **Hub Central flotante y centrado** (`modules/hub/`, `840 × 540 px` de área útil + `56 px` de cabecera de perfil opcional, radio `22 px`, acabado mate denso `0.98`, borde hairline y doble halo exterior compartiendo el lenguaje visual de `Launcher.qml`).

- **Barra de perfil personalizable (`v1.6.0`):** visible en las 4 subvistas (`Config.showHubProfile`), con avatar circular `38 × 38 px` (`HubAvatar.qml`, decodificado asíncrono acotado a `96 × 96` con recorte `MultiEffect` y fallback automático a iniciales en color acento o `~/.face.icon` / `~/.face`), nombre visible (`Config.profileName` o `$USER`), línea `usuario@host · uptime`, chip de pestaña activa, botón `×` de cierre y clic sobre el bloque de perfil para abrir **Configuración → Hub y Clima → Perfil del Hub** (selector nativo `kdialog --getopenfilename` y vista previa circular en vivo).
- **Carga bajo demanda (`Loader`):** solo la pestaña activa está instanciada en memoria; al cerrar el Hub o cambiar de sección se desmontan las subvistas inactivas para minimizar RAM.
- **Rail lateral izquierdo (`54 px`):** 4 botones circulares para cambiar entre **Calendario**, **Rendimiento**, **Música** y **Ajustes rápidos** (con tooltip discreto e indicadores de notificaciones/OBS), más un botón inferior separado para abrir **Configuración** cerrando el Hub limpiamente.
- **Secciones:**
  - **Calendario:** 2 columnas limpias (grilla mensual `L M X J V S D` con día actual relleno en acento y puntos de eventos iCal a la izquierda; reloj digital grande + uptime desde `/proc/uptime`, píldora de clima, selector segmentado **Notificaciones | Eventos** y botones **No molestar** / **Limpiar** a la derecha).
  - **Rendimiento:** grilla 2×2 para CPU, RAM, GPU y VRAM con temperaturas, RPM/hotspot y sparklines en tiempo real.
  - **Música:** carátula grande, controles centrados, barra de progreso interactiva y switch **Clásico / Ondas** (`cava`) sincronizado con `Config.musicPopupMode`.
  - **Ajustes rápidos:** sliders de audio/micrófono con selectores inline, toggles de Wi-Fi, Bluetooth, Energía, Luz nocturna, Despierto y No molestar, toggle **Launcher: Cuadrícula / Lista**, acceso directo a **Fondos** y bloque de **OBS Studio** con botón **Abrir OBS** y **Detener en 1 clic**.
- **Retrocompatibilidad IPC y atajos en barra:** hacer clic en Fecha/Hora, CPU/RAM/GPU, Música, Campana o Ajustes rápidos en `Bar.qml` abre el Hub directamente en esa pestaña (cerrándolo si ya estaba abierta en la misma, o cambiando sin parpadear si estaba en otra). Se mantienen los IPC `controlcenter`, `calendar`, `music`, `performance` y `notifications toggleHistory`, además del nuevo:

```bash
# Abrir/cerrar el Hub Central en la última pestaña activa
quickshell ipc -c mi-shell-KDE call hub toggle

# Abrir una pestaña específica: calendar | performance | music | quicksettings
quickshell ipc -c mi-shell-KDE call hub open performance

# Cerrar el Hub
quickshell ipc -c mi-shell-KDE call hub close
```

## Launcher (`v1.3.0` / `v1.9.0`): Centrado o esquina inferior izquierda (estilo KDE)
El launcher (`modules/launcher/`) soporta **dos estilos configurables en vivo** mediante `Config.launcherStyle` (`user-config.json` v12):

- **Centrado (`"center"`, por defecto):** tarjeta flotante grande, centrada y densa/opaca (`880 × 560 px`, esquinas `22 px`, doble halo discreto y scrim suave de cierre afuera) para que el texto de ventanas abiertas atrás nunca ensucie la lectura.
- **Esquina inferior izquierda estilo KDE (`"kde"`, `v1.9.0`):** tarjeta compacta estilo Kickoff (`640 × 520 px`, esquinas `16 px`) anclada en la esquina inferior izquierda coordinando automáticamente márgenes con la barra y el dock opcional. Incluye cabecera de búsqueda autoenfocada, pestañas **Aplicaciones / Fijadas / Recientes** (con accesos compactos a **Emojis**, **Portapapeles** y **Fondos**), panel lateral de categorías reales con lista scrolleable de apps (`LauncherKdeAppList.qml`) y barra inferior discreta con perfil y acciones rápidas de sesión (**Bloquear**, **Reiniciar** y **Apagar** con confirmación inline).

Alterná el estilo en **Configuración → Interfaz y Barra → Estilo del menú de aplicaciones** o vía IPC (`launcher setStyle <center|kde>`).

La vista de aplicaciones se alterna en **1 clic** desde **Ajustes rápidos (`ControlCenter`) → Launcher: Cuadrícula / Lista**, desde la cabecera del propio Launcher, desde **Configuración → Interfaz y Barra → Estilo del Launcher** o vía IPC (`launcher toggleLayout`). Los valores anteriores de `Config.launcherLayout` se migran automáticamente (`"fullscreen"` → `"grid"`, `"compact"` → `"list"`).

- **Cabecera unificada en 1 fila:** buscador tipo píldora con chip `Esc`, botón compacto **Cuadrícula / Lista** y pestañas tipo píldora (**Apps**, **Emojis**, **Portapapeles**, **Fondos**).
- **3 columnas limpias:** rail vertical de categorías reales (`AppsService.availableCategories`) con tooltips a la izquierda, área principal bajo demanda (`Loader` por pestaña/vista para minimizar RAM) e índice alfabético **A–Z** arrastrable a la derecha en modo Cuadrícula.
- **Apps — Cuadrícula (`"grid"`, por defecto):** fila superior limpia **Fijadas** (o **Recientes** si no hay fijadas), grilla virtualizada de **5 columnas** con íconos de `50 px` sin recuadros en reposo y menú contextual de clic derecho (*Abrir*, *Fijar/Desfijar*, *Ocultar/Mostrar*).
- **Apps — Lista (`"list"`):** vista dividida de 2 paneles con lista escaneable a la izquierda y panel de detalle a la derecha (ícono grande, descripción, categoría, badge `Flatpak`/`AppImage` y botones **Abrir**, **Fijar/Desfijar**, **Ocultar**).
- **Emojis, Portapapeles y Fondos:** viven dentro de la misma tarjeta `880 × 560 px` sin saltos de tamaño (Emojis en 11–13 columnas, Portapapeles en 2 columnas con borrado/limpieza y Fondos en galería 16:9 de 3 columnas con filtros y aviso `Fondo aplicado`).

### Atajos dentro del launcher
- **Escribir:** filtra al instante en la pestaña activa (insensible a mayúsculas y tildes).
- **`↑` / `↓` (y `←` / `→` en cuadrículas, Emojis, Portapapeles y Fondos con búsqueda vacía, `Re Pág` / `Av Pág`):** navega entre resultados.
- **`Enter`:** abre la aplicación, copia el elemento del portapapeles / emoji (con `wl-copy` sin contaminar el historial en emojis) o aplica el fondo manteniendo la ventana abierta para seguir probando.
- **`Tab` / `Shift+Tab`:** recorre las pestañas **Apps**, **Emojis**, **Portapapeles** y **Fondos**.
- **Clic derecho en apps:** abre el menú contextual limpio (**Abrir**, **Fijar/Desfijar**, **Ocultar/Mostrar**).
- **`Meta / Esc` o clic afuera:** cierra el launcher (soltar `Meta` sola lo cierra con margen de gracia anti-rebote, sin afectar combos como `Meta+Tab` o `Meta+L`).

### Control por IPC (para atajos de teclado en KDE)
Con la shell en ejecución podés invocar el launcher desde terminal o desde **Preferencias del sistema → Teclado → Atajos → Añadir nuevo → Comando o guion**:

```bash
# Abrir/cerrar el launcher en la pestaña Apps
quickshell ipc -c mi-shell-KDE call launcher toggle

# Alternar entre vista Cuadrícula y Lista (persistido, modo centrado)
quickshell ipc -c mi-shell-KDE call launcher toggleLayout

# Cambiar el estilo del Launcher en vivo: center | kde
quickshell ipc -c mi-shell-KDE call launcher setStyle kde
quickshell ipc -c mi-shell-KDE call launcher setStyle center

# Abrir directamente en Apps
quickshell ipc -c mi-shell-KDE call launcher open

# Abrir directamente en el historial del portapapeles
quickshell ipc -c mi-shell-KDE call launcher openClipboard

# Abrir directamente en el selector de emojis
quickshell ipc -c mi-shell-KDE call launcher openEmojis

# Abrir directamente en la pestaña Fondos
quickshell ipc -c mi-shell-KDE call launcher openWallpapers

# Cerrar el launcher si está abierto
quickshell ipc -c mi-shell-KDE call launcher close
```

## Selector rápido de fondos (integrado en Launcher `v1.1.0`)
Accesible como 4.ª pestaña **Fondos** del Launcher, desde el botón **Fondos** en **Ajustes Rápidos (`ControlCenter`)** o vía IPC (`launcher openWallpapers` / `wallpaper toggle`):
- Reutiliza `WallpaperPickerService.qml` sin duplicar ventanas en `shell.qml`, escaneos ni cachés de miniaturas (ahorrando memoria).
- Usa la misma barra de búsqueda del Launcher para filtrar fondos por nombre de archivo, con filtros compactos **Todos / Videos / Imágenes** y botón **Reescanear**.
- Escanea automáticamente la carpeta de videos configurada en `luisbocanegra.smart.video.wallpaper.reborn` junto con `Config.wallpaperDirectories` (y las rutas dedicadas `Config.wallpaperImageDir` y `Config.wallpaperVideoDir`, por defecto `~/Imágenes` y `~/Vídeos/fondos animados`), soportando videos (`.mp4`, `.webm`, `.mkv`) e imágenes (`.jpg`, `.jpeg`, `.png`, `.webp`).
- En **Configuración → Integraciones y Fondos → Selector de fondos**, ambos botones (**Carpeta de fondos de imagen** y **Carpeta de fondos animados**) ocultan temporalmente la ventana `Overlay`, sueltan el foco exclusivo y abren `kdialog --getexistingdirectory` de forma asíncrona con fallbacks seguros (`$HOME/Imágenes` → `$HOME/Pictures` → `$HOME`), saneando cualquier prefijo `file://` o salto de línea antes de persistir y refrescar la lista al instante.
- Genera y cachea miniaturas pequeñas `320×180` en `~/.cache/mi-shell-KDE/wallpaper-thumbs/` (con `ffmpeg` para videos solo la primera vez y Pillow para imágenes; 0% CPU en reposo y carga asíncrona en QML).
- Aplica el fondo en KDE Plasma 6 vía `qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript`, dispara `WallpaperThemeService.refresh(true)` cuando la paleta `"dynamic"` está activa, muestra un aviso discreto (`Fondo aplicado`) y mantiene el Launcher abierto para seguir probando fondos cómodamente.

```bash
# Abrir/cerrar la pestaña Fondos del Launcher (alias heredado compatible)
quickshell ipc -c mi-shell-KDE call wallpaper toggle

# Abrir o cerrar la pestaña Fondos explícitamente
quickshell ipc -c mi-shell-KDE call wallpaper open
quickshell ipc -c mi-shell-KDE call wallpaper close
```

## Dock opcional y música MPRIS (Fase 3)
`modules/dock/` queda disponible como módulo opcional apagado por defecto (`enableDock: false`) porque las apps ancladas y la cápsula de música ya están integradas en la barra única. `MusicPopup.qml`, `RoundedImage.qml` y `MediaGlyph.qml` viven ahora en `modules/media/` y funcionan tanto con la barra (`top`/`bottom`) como con el dock.

### Opciones relevantes en `config/Config.qml`
- `enableDock`: activa/desactiva el dock opcional (`false` por defecto).
- `barShowPinnedApps`: muestra/oculta las apps ancladas en la barra única (`true` por defecto).
- `barShowMedia`: muestra/oculta la cápsula compacta de música en la barra única (`true` por defecto).
- `pinnedApps`: lista compartida de IDs `.desktop` reales (`brave-origin.desktop`, `kitty.desktop`, `org.kde.dolphin.desktop`, `dev.zed.Zed.desktop`, `md.obsidian.Obsidian.desktop`, `systemsettings.desktop`). Se mantiene el alias `dockPinnedApps`.
- `dockPosition` / `dockAutoHide` / `dockBottomOffset`: opciones del dock opcional cuando se habilita.

### Popup de música (`modules/media/MusicPopup.qml`)
Al hacer clic en la cápsula de música se abre el panel completo en capa `Overlay` (cierre con `Esc` o clic afuera, `Espacio` para reproducir/pausar) con carátula grande, título/artista/álbum, barra de progreso interactiva (cuando el reproductor permite *seek*), controles anterior/play-pause/siguiente y selector de reproductor cuando hay más de uno activo.

## Centro de Ajustes Rápidos (Fase 4)
`modules/controlcenter/` ofrece un panel flotante unificado (`enableControlCenter: true`, capa `Overlay`, `Esc` y clic afuera) con:
- **Audio (PipeWire):** sliders de salida y micrófono con botón mute rápido y selector desplegable inline de dispositivos predeterminados.
- **Toggles rápidos:** Wi-Fi (`nmcli`), Bluetooth (`bluetoothctl`), Perfil de energía (`tuned-ppd` / `org.freedesktop.UPower.PowerProfiles`), Luz nocturna de KDE Plasma (KWin D-Bus + `kwriteconfig6`) y Mantener despierto (`systemd-inhibit` limpio).
- **Subvistas inline:** lista de redes Wi-Fi cercanas con conectar/desconectar y lista de dispositivos Bluetooth emparejados con conectar/desconectar.

### Control por IPC del Centro de Ajustes Rápidos
```bash
# Abrir/cerrar el Centro de Ajustes Rápidos
quickshell ipc -c mi-shell-KDE call controlcenter toggle

# Abrir o cerrar explícitamente
quickshell ipc -c mi-shell-KDE call controlcenter open
quickshell ipc -c mi-shell-KDE call controlcenter close
```

## Configuración visual, persistencia y acento de KDE (Fase 5)
`modules/settings/` (`Config.enableSettings: true`) ofrece un panel flotante en capa `Overlay` (`Esc` y clic afuera, con scroll automático en 1080p) accesible desde el engranaje en el header del `ControlCenter` o vía IPC:

```bash
quickshell ipc -c mi-shell-KDE call settings toggle
```

Todos los cambios se aplican en vivo y se guardan automáticamente fuera del repositorio en `~/.config/mi-shell-KDE/user-config.json`:
- **Barra:** `barPosition` (`"top"` / `"bottom"`), `barStyle` (`"docked"` acoplada sin espacio muerto / `"floating"` flotante), `barFloatingMargin` (`2`–`24 px`, visible en modo flotante), `uiScale` (`0.9`, `1.0`, `1.1`, `1.15`, `1.25`), `barOpacity` (`0.40` – `1.00`), `panelOpacity` (`0.45` – `1.00`, efecto glass global en popups, tarjetas y overlays).
- **Interruptores:** `barShowPinnedApps`, `barShowMedia`, `barShowTray`, `enableMusicVisualizer` (ecualizador con `cava`), `enableDock`, `dockAutoHide`, `syncKdeAccent`, `enableOsd`, `enableNotifications`, `doNotDisturb`, `enableDynamicIsland` y `enableWeather` (con buscador de ciudad vía Open-Meteo).
- **Apariencia y animaciones (Fase 6):** `colorPreset` (`"monochrome"`, `"tokyo-night"`, `"catppuccin-mocha"`, `"nord"`, `"gruvbox-dark"`, `"dynamic"`) con muestras visuales, `animationPreset` (`"smooth"`, `"snappy"`, `"none"`) y botón directo **"Efectos de ventanas de KDE"** (`kcmshell6 kcm_kwin_effects`). En modo **Dinámica (Fondo)**, `WallpaperThemeService.qml` detecta fondos estáticos (`org.kde.image` / `org.kde.slideshow`) y animados (`luisbocanegra.smart.video.wallpaper.reborn` vía `ffmpeg`, extrayendo un único fotograma cacheado por ruta y `mtime`), deriva una paleta oscura con contraste WCAG AA, muestra vista previa de colores y botón **Reanalizar fondo**.
- `dockBottomOffset` y `pinnedApps`.
- Botón **"Restaurar valores por defecto"** con confirmación inline (`Config.resetToDefaults()`).

Con `syncKdeAccent` activado (apagado por defecto para conservar el acento de cada paleta), `services/KdeThemeService.qml` lee y vigila `~/.config/kdeglobals` (`[General] → AccentColor`, con respaldo en `[Colors:Selection] → BackgroundNormal`) y pisa **solo** el color de acento en `theme/Theme.qml` ajustando automáticamente el contraste del texto (`Theme.textInverse`).

## OSD, Notificaciones propias e Isla Dinámica (Fase 8)

### OSD en pantalla (`modules/osd/`)
- Activado por defecto (`enableOsd: true`), en capa `Overlay`, completamente transparente al mouse (`mask: Region {}`) y sin robar foco de teclado.
- Aparece ~1.8 s cuando cambia el **volumen/mute de salida**, el **volumen/mute del micrófono** o el estado de **Luz nocturna** (ignorando las lecturas iniciales al arrancar la shell).
- Si `enableDynamicIsland` está activa, el OSD flotante aparte se desactiva automáticamente y se muestra dentro de la Isla Dinámica para no duplicar carteles.

### Notificaciones propias (`services/NotificationService.qml` + `modules/notifications/`)
- Activadas por defecto (`enableNotifications: true`).
- Antes de montar `NotificationServer`, el servicio comprueba vía D-Bus quién posee `org.freedesktop.Notifications`:
  - Si está libre (como ocurre cuando el applet de notificaciones de Plasma no está activo), toma el bus automáticamente (`daemonActive: true`).
  - Si `plasmashell` u otro daemon (`dunst`, `mako`, etc.) ya lo tiene tomado, **no cuelga ni ensucia los logs**: muestra el propietario real (`conflictOwner`) en **Configuración** y en el historial con un botón para reintentar.
- **Notificaciones interactivas con redirección y foco real en KWin (`v1.5.0`):**
  - `NotificationServer` anuncia `actions`, `action-icons` y `body-hyperlinks`, conservando vivo el objeto D-Bus en `_liveObjects` al expirar el temporizador visual del toast (y bajo *No molestar*) hasta que el usuario abre, descarta o limpia el historial (o supera el límite máximo).
  - **Clic inteligente en cascada (`NotificationService.activateNotification`):** invoca primero la acción nativa `"default"` si sigue viva (ej. cambiar a la pestaña exacta en Brave/Chromium), garantiza luego el foco en KWin vía `WindowService` / `mi-shell-kde-window-bridge` (delay breve de `75 ms` si hubo `"default"`, inmediato si no), emparejando por `desktopEntry`, `resourceClass`, `resourceName`, `appName`, alias comunes (`brave`/`brave-browser`/`brave-origin`, etc.) y título de ventana para apps web/PWA; si no había `"default"` ni ventana abierta, lanza la app vía `AppsService.launch(...)`.
  - **Foco garantizado en KWin (`native/kwin-window-bridge`):** `activate` cambia primero al escritorio virtual de la ventana (si no está ya en el actual), la desminimiza si hace falta y la enfoca.
  - **Botones de acción vivos (`invokeAction`):** tanto en `NotificationToast.qml` como en el historial del Hub (`HubCalendarView.qml`), toda la tarjeta es clickeable (cierra el Hub automáticamente al abrir una notificación), el botón `×` permanece independiente y las acciones explícitas distintas de `"default"` se renderizan en una fila inferior compacta.
- **Popups (toasts):** esquina superior derecha con `barPosition: "top"` o esquina inferior derecha (apilado invertido sobre la barra) con `barPosition: "bottom"`, respetando `popupEdgeOffset` (máximo 4 visibles), icono real, urgencia sutil, botones de acción reales si la app los incluye, auto-cierre centralizado en `NotificationService` (normalizado entre `3 s` y `15 s`, `5 s` por defecto, conservando siempre el aviso y su acción viva en el historial) y pausa del temporizador al pasar el mouse.
- **No molestar (`doNotDisturb`):** toggle persistido disponible en **Ajustes Rápidos**, **Configuración** y el historial; silencia los popups pero sigue guardando las notificaciones en el historial.
- **Cómo ceder el bus desde KDE Plasma (si en alguna sesión `plasmashell` toma `org.freedesktop.Notifications`):**
  1. Clic derecho en el panel nativo de Plasma → *Entrar en modo de edición*.
  2. Quitá el applet **Notificaciones** (o la bandeja del sistema si incluye el servicio de notificaciones) desde *Mostrar elementos* / *Configurar Bandeja del sistema → Elementos → Notificaciones → Desactivado*.
  3. Cerrá y reabrí sesión (o reiniciá `plasmashell`) y pulsá el botón de reintentar en **Configuración → Notificaciones propias**.

### Isla Dinámica opcional (`modules/island/`)
- Desactivada por defecto (`enableDynamicIsland: false`), pensada especialmente para usar con `barPosition: "bottom"`.
- Cápsula flotante arriba-centro en capa `Overlay`: en reposo muestra reloj corto (o mini estado de música + ecualizador cuando reproduce) y al hacer clic (o al entrar un evento OSD) se expande suavemente con controles rápidos de música o el indicador OSD integrado.

### Control por IPC de Fase 8
```bash
# Alternar No molestar
quickshell ipc -c mi-shell-KDE call notifications toggleDnd

# Abrir/cerrar historial de notificaciones
quickshell ipc -c mi-shell-KDE call notifications toggleHistory

# Limpiar todo el historial
quickshell ipc -c mi-shell-KDE call notifications clear

# Activar/desactivar la Isla Dinámica opcional
quickshell ipc -c mi-shell-KDE call island toggle

# Expandir o contraer la Isla Dinámica manualmente
quickshell ipc -c mi-shell-KDE call island expand
quickshell ipc -c mi-shell-KDE call island collapse
```

## Fase 9 — Bridge unificado en Rust, Glass global, Clima y Calculadora

- **Escritorios virtuales en Rust (`native/kwin-window-bridge/`):** el mismo binario `mi-shell-kde-window-bridge` escucha señales de `org.kde.KWin.VirtualDesktopManager` usando su conexión `zbus` (soportando tanto `a(uss)` real de KWin 6 como `a(iss)`), eliminando el proceso externo `dbus-monitor`.
- **Estabilidad de `ClipboardService.qml`:** arranque explícito desde `shell.qml` y reintento automático con backoff ante arranque temprano de Wayland o salida inesperada de `wl-paste`, manteniendo 0 procesos huérfanos al cerrar la shell.
- **Transparencias globales ("Glass"):** `Config.panelOpacity` (`0.82` por defecto, rango `0.45`–`1.00`) y tokens translúcidos en `theme/Theme.qml` (`glassSurface`, `glassCardBackground`, `glassCardHoverBackground`, `glassOverlayBackground`, `glassBorderSubtle`, `glassBorderStrong`) aplicados en todos los popups, tarjetas y overlays, con slider en vivo en **Configuración**.
- **Clima minimalista en calendario (`WeatherService.qml`):** Open-Meteo sin API key (temperatura, sensación térmica, máxima/mínima, descripción corta en español e iconos vectoriales monocromos cada 30 min), configurable con `enableWeather` y buscador de ciudad en **Configuración** (geocodificación de Open-Meteo). Por defecto: `Quilmes` (`-34.7206, -58.2546`).
- **Calculadora rápida en Launcher (`CalcService.qml`):** *(removida en Fase 10 para mantener el Launcher enfocado en Aplicaciones y Portapapeles)*.

## Fase 10 — Fluidez visual, estética Glass, limpieza del Launcher y QoL en barra de tareas

- **Animaciones ágiles ("Snappy") y apertura instantánea:** duraciones recortadas en `theme/Theme.qml` (`"smooth"`: `85/120/180 ms`, `"snappy"`: `60/90/130 ms`, `Easing.OutCubic`, `animSlideOffset: 6`). `Launcher.qml` y `ControlCenter.qml` difieren el refresco de procesos externos tras el primer frame, `IconImage` usa `asynchronous: true` + `backer.cache: true` en toda la shell y la lista del launcher usa `cacheBuffer`.
- **Acabado cristalino ("Glass") sin hacks:** Quickshell `0.2.1` (`0.2.1^git20260209.dacfa9d-6.fc45`) no expone `org_kde_kwin_blur` ni `ext_background_effect_v1` sobre `PanelWindow` / `WlrLayershell`, por lo que se pulió el acabado en `theme/Theme.qml` (bordes translúcidos más definidos y línea superior de brillo interior `glassInnerHighlight` en popups/overlays) para mejor contraste tanto sobre fondos claros como oscuros.
- **Launcher enfocado:** se eliminó `services/CalcService.qml`, la tarjeta/lógica de calculadora en `modules/launcher/Launcher.qml` y el glifo `calc` en `LauncherGlyph.qml`.
- **Volumen con rueda y clic medio en la barra:** girar la rueda sobre el indicador de volumen ajusta en pasos limpios de `5%` (`0%`–`100%`) y dispara el OSD propio; el clic izquierdo o clic del medio alterna silenciar/activar audio (`mute`) mostrando también el OSD.
- **Clic del medio en barra de tareas y Dock:** nueva preferencia persistida `Config.taskbarMiddleClickAction` (`"new-instance"` por defecto / `"close"`, `user-config.json` v6, configurable en **Configuración → BARRA**). Lanza una nueva instancia vía `AppsService.launch` o cierra la ventana activa de la app vía `WindowService`.
- **Reordenar apps ancladas desde la UI:** `Config.movePinnedApp(fromIndex, toIndex)` con validación de límites y guardado atómico. Disponible tanto desde `TaskContextMenu.qml` (**Mover a la izquierda** / **Mover a la derecha**, deshabilitadas en los extremos) como mediante arrastre horizontal directo en la barra (umbral de movimiento de `8 px` escalados para no interferir con clics normales).

## Fase 11A — Telemetría de hardware en Rust y Hub Central unificado

- **Telemetría nativa en Rust (`native/kwin-window-bridge/src/telemetry.rs`):** el mismo binario `mi-shell-kde-window-bridge` lee directo del kernel cada 2 s (sin subprocesos externos ni crates adicionales) y emite eventos JSON `"type": "telemetry"`:
  - **CPU:** uso real por delta de `/proc/stat` y temperatura desde `/sys/class/hwmon` (priorizando `k10temp` `Tdie`/`Tctl`, con fallback a `coretemp` y `thermal_zone`).
  - **RAM:** usada, total (MiB/GiB) y porcentaje desde `/proc/meminfo` (`MemTotal`, `MemAvailable`).
  - **GPU y VRAM:** escaneo de `/sys/class/drm/card*/device` (soporte nativo `amdgpu`): `gpu_busy_percent`, `mem_info_vram_used`, `mem_info_vram_total`, temperaturas (`edge`/`junction`) y RPM de ventilador si está expuesto.
- **Popup de rendimiento (`modules/bar/HardwarePopup.qml` + `services/SystemService.qml`):** `SystemService` consume la telemetría emitida por el bridge (sin polling redundante en QML) y mantiene las últimas 30 muestras. Clic en la píldora `CPU | RAM | GPU` despliega tarjetas Glass con gráficos de historial en `Canvas` liviano que pausan su redibujado cuando el popup está cerrado.
- **Eventos iCal RFC 5545 (`services/icalParser.js` + `services/CalendarEventsService.qml`):** descarga `.ics` vía `XMLHttpRequest` cada 30 min (sin inflar el binario Rust), con refresco manual, manejo silencioso sin URL/red y soporte para `VEVENT`, líneas plegadas, día completo (`VALUE=DATE`), timestamps UTC (`Z`) convertidos a hora local y recurrencias `RRULE` (`WEEKLY`, `MONTHLY`, `YEARLY`). Preferencias persistidas en `user-config.json` v7 (`Config.enableCalendarEvents` y `Config.icalUrl`, editables con botón **Probar** en **Configuración**).
- **Hub Central unificado (`modules/bar/CalendarPopup.qml`):** dos columnas limpias:
  - **Izquierda:** reloj, calendario mensual interactivo (punto de acento en días con eventos; clic para filtrar o ver próximos), franja de clima Open-Meteo y bloque compacto de **Eventos**.
  - **Derecha:** **Centro de Notificaciones** integrado (historial, *No molestar* y *Limpiar*). El botón de campana en la barra (y `notifications toggleHistory`) abre este mismo Hub enfocado en notificaciones sin duplicar ventanas.

## Fase 11B — Control directo de OBS Studio, Reproductor Ondas y Menú de Sesión a pantalla completa

- **Cliente OBS WebSocket v5 en Rust (`native/kwin-window-bridge/src/obs.rs` + `services/ObsService.qml`):**
  - Implementación pura en Rust sin dependencias externas ni TLS (handshake RFC 6455, SHA-1, SHA-256, Base64, `Hello` op 0 → `Identify` op 1 → `Identified` op 2, `GetRecordStatus` y eventos `RecordStateChanged`).
  - Reconexión automática silenciosa cada 6 s cuando OBS está cerrado y detección de contraseña inválida (código de cierre `4009`).
  - Binario final de **1.8 MB** y `VmRSS` en vivo de **3 988 kB (~3.9 MB)**.
  - Comandos por `stdin`: `obs_config`, `obs_toggle_record`, `obs_toggle_pause` y `obs_stop_record`. Eventos JSON `"type": "obs"`.
  - **UI limpia:** píldora con punto rojo/ámbar y cronómetro `MM:SS` en `Bar.qml` visible solo cuando OBS graba o está en pausa (clic izquierdo pausa/reanuda, clic derecho detiene); franja compacta **Grabar / Pausar / Detener** en el Hub Central (`CalendarPopup.qml`) visible solo cuando OBS está conectado; sección **OBS STUDIO (WEBSOCKET)** en `Settings.qml` con interruptor, puerto, contraseña oculta e indicador de estado.
- **Reproductor de música con 2 modos (`modules/media/MusicPopup.qml`):**
  - Preferencia `Config.musicPopupMode` (`"classic"` por defecto / `"waves"`, persistida en `user-config.json` v8).
  - Botón discreto en la cabecera del propio popup para alternar al vuelo entre **Clásico** (intacto) y **Ondas** (carátula grande + metadatos centrados + visualizador fluido reactivo al audio de `cava` con tokens Glass/acento, 0 CPU cuando el popup está cerrado o la música en pausa).
- **Menú de sesión con 2 estilos (`modules/bar/SessionPopup.qml` + `shell.qml`):**
  - Preferencia `Config.sessionMenuStyle` (`"compact"` por defecto / `"fullscreen"`, persistida en `user-config.json` v8 y selectable en **Configuración → APARIENCIA**).
  - **Compacto:** tarjeta original junto a la barra.
  - **Pantalla completa:** overlay cristalino a pantalla completa (`PanelWindow`) con 4 tarjetas grandes centradas (**Bloquear**, **Cerrar sesión**, **Reiniciar**, **Apagar**), confirmación inline para reinicio/apagado, navegación por teclado (`Tab` / flechas / `Enter`) y cierre con `Esc` o clic afuera.
  - Comando IPC: `quickshell ipc -c mi-shell-KDE call session toggle`.

## Uso diario en KDE Plasma

### 1. Habilitar o deshabilitar el arranque automático (systemd de usuario)
El script `scripts/autostart.sh` gestiona el servicio `~/.config/systemd/user/mi-shell-kde.service` enlazado a `graphical-session.target` (ordenado `After=graphical-session.target plasma-workspace-wayland.target` con `Restart=on-failure`):

```bash
# Ver el estado actual sin modificar nada
./scripts/autostart.sh --status

# Habilitar y arrancar automáticamente en cada inicio de sesión
./scripts/autostart.sh --enable

# Deshabilitar, detener y quitar el servicio de usuario
./scripts/autostart.sh --disable
```

### 2. Asignar atajos de teclado en KDE Plasma
En **Preferencias del sistema → Teclado → Atajos → Añadir nuevo → Comando o guion**, podés vincular los comandos IPC de la shell:

| Acción sugerida | Atajo recomendado | Comando |
|---|---|---|
| Abrir/cerrar Hub Central | `Meta+H` | `quickshell ipc -c mi-shell-KDE call hub toggle` |
| Abrir/cerrar Launcher | `Meta+Espacio` o `Alt+Espacio` | `quickshell ipc -c mi-shell-KDE call launcher toggle` |
| Historial del portapapeles | `Meta+V` | `quickshell ipc -c mi-shell-KDE call launcher openClipboard` |
| Selector de emojis | `Meta+.` | `quickshell ipc -c mi-shell-KDE call launcher openEmojis` |
| Selector rápido de fondos | `Meta+W` | `quickshell ipc -c mi-shell-KDE call launcher openWallpapers` (o `wallpaper toggle`) |
| Centro de Ajustes Rápidos | `Meta+A` | `quickshell ipc -c mi-shell-KDE call controlcenter toggle` |
| Panel de Configuración | `Meta+,` | `quickshell ipc -c mi-shell-KDE call settings toggle` |
| Historial de notificaciones | `Meta+N` | `quickshell ipc -c mi-shell-KDE call notifications toggleHistory` |
| No molestar | `Meta+Shift+D` | `quickshell ipc -c mi-shell-KDE call notifications toggleDnd` |
| Isla Dinámica (activar/ocultar) | `Meta+I` | `quickshell ipc -c mi-shell-KDE call island toggle` |

> Si `Meta+V` ya estaba asignado a Klipper nativo, KDE te preguntará si deseás reasignarlo al nuevo comando.

### 3. Ocultar, quitar o restaurar el panel nativo de KDE sin riesgo
`mi-shell-KDE` nunca modifica `plasmashell`. Cuando quieras dejar solo la barra propia:

- **Opción reversible recomendada (Ocultar automáticamente):** clic derecho en el panel nativo → *Entrar en modo de edición* → *Visibilidad* → *Ocultamiento inteligente* o *Ocultar automáticamente*. El panel sigue disponible si alguna vez lo necesitás.
- **Quitar el panel nativo:** clic derecho en el panel nativo → *Entrar en modo de edición* → *Eliminar panel*.
- **Restaurarlo en cualquier momento:** clic derecho en el escritorio → *Entrar en modo de edición* → *Añadir panel* → *Panel predeterminado*. Si además usás el dock opcional (`enableDock: true`), recordá bajar `dockBottomOffset` a `8` cuando no tengas panel inferior de KDE.

## Personalización rápida
- La forma más cómoda es usar el panel visual (**Configuración** desde el engranaje en Ajustes Rápidos o `quickshell ipc -c mi-shell-KDE call settings toggle`), que guarda las preferencias en `~/.config/mi-shell-KDE/user-config.json`.
- Para editar valores avanzados o interruptores de módulos (`enableBar`, `enableLauncher`, `enableControlCenter`, `enableSettings`, `clipboardMaxItems`), editá [`config/Config.qml`](config/Config.qml).
- Para cambiar colores base, fuentes, radios o espaciados, editá [`theme/Theme.qml`](theme/Theme.qml).
- Los cambios en QML se recargan automáticamente al guardar mientras corre `dev.sh`.
