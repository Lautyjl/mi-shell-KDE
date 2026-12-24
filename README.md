# mi-shell-KDE

Desktop shell propia, minimalista oscura y 100% modular para **Fedora Linux + KDE Plasma 6 (Wayland)** construida con **Quickshell (QML / Qt6)**.

> No reemplaza ni modifica el panel nativo de KDE Plasma: convive en paralelo para probar e iterar de forma segura.

## Requisitos verificados
- Fedora Linux 45 (KDE Plasma Desktop Edition)
- KDE Plasma 6.8.4 / KWin 6.8.4 (Wayland)
- Qt 6.12.1
- Quickshell `0.2.1` (`sudo dnf install -y quickshell`)
- PipeWire (`wpctl` / `Quickshell.Services.Pipewire`)
- Herramientas de red, Bluetooth y sistema: `nmcli`, `bluetoothctl`, `systemd-inhibit`, `kwriteconfig6`, `qdbus-qt6`, `busctl`, `dbus-monitor`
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
│   ├── SystemService.qml       # CPU, RAM, audio PipeWire (salidas/entradas/mic), sesión
│   ├── KWinService.qml         # Escritorios virtuales y Vista General (Overview) vía D-Bus
│   ├── AppsService.qml         # Aplicaciones reales (.desktop sistema, usuario y Flatpak)
│   ├── ClipboardService.qml    # Historial del portapapeles integrado con KDE Klipper
│   ├── MediaService.qml        # Control de reproductores MPRIS (metadatos, seek, selector)
│   ├── NetworkService.qml      # Red Wi-Fi/Ethernet vía nmcli (toggle + lista de redes)
│   ├── BluetoothService.qml    # Adaptador y dispositivos emparejados vía bluetoothctl
│   └── ControlService.qml      # Perfiles de energía (D-Bus), Luz nocturna (KWin) y Keep Awake
├── modules/
│   ├── bar/
│   │   ├── qmldir
│   │   ├── Bar.qml             # Barra única completa (apps ancladas + música + controles)
│   │   ├── BarPill.qml         # Contenedor interactivo reutilizable
│   │   ├── IconGlyph.qml       # Iconos vectoriales monocromos (sin depender de Nerd Fonts)
│   │   ├── CalendarPopup.qml   # Popup de calendario mensual (Esc + clic afuera)
│   │   └── SessionPopup.qml    # Popup de sesión con confirmación (Esc + clic afuera)
│   ├── media/
│   │   ├── qmldir
│   │   ├── MediaGlyph.qml      # Iconos vectoriales monocromos de música
│   │   ├── RoundedImage.qml    # Contenedor con esquinas redondeadas (carátula + respaldo)
│   │   └── MusicPopup.qml      # Popup MPRIS compartido (anclado en barra o dock)
│   ├── controlcenter/
│   │   ├── qmldir
│   │   ├── ControlCenter.qml   # Centro de Ajustes Rápidos (Overlay, Esc + clic afuera)
│   │   ├── ControlGlyph.qml    # Iconos vectoriales monocromos de ajustes rápidos
│   │   └── ControlSlider.qml   # Slider reutilizable con rueda del ratón
│   ├── dock/                   # Módulo opcional apagado por defecto (enableDock: false)
│   │   ├── qmldir
│   │   ├── Dock.qml            # Dock flotante configurable + cápsula compacta de música
│   │   └── DockGlyph.qml       # Iconos vectoriales monocromos de música
│   └── launcher/
│       ├── qmldir
│       ├── Launcher.qml        # Lanzador de apps + historial del portapapeles
│       └── LauncherGlyph.qml   # Iconos vectoriales monocromos del launcher
├── scripts/
│   ├── install.sh              # Crea symlink en ~/.config/quickshell/mi-shell-KDE
│   └── dev.sh                  # Lanza quickshell con logs en la terminal
├── AGENTS.md                   # Reglas permanentes para futuras sesiones
└── ROADMAP.md                  # Plan de fases futuras
```

## Cómo usarla

1. **Enlazar el proyecto en Quickshell** (sin copiar archivos):
   ```bash
   ./scripts/install.sh
   ```
2. **Probarla viendo logs en vivo en la terminal:**
   ```bash
   ./scripts/dev.sh
   ```
   Presioná `Ctrl+C` en la terminal para cerrarla.

## Controles de la barra única
- **Izquierda:**
  - Botón/logo de inicio: abre/cierra el **launcher propio** (si `Config.enableLauncher` es `false`, usa KRunner como respaldo).
  - Indicador interactivo de **escritorios virtuales reales de KDE Plasma 6** (vía KWin D-Bus): **clic** para cambiar de escritorio, **rueda del ratón** para recorrerlos.
  - Botón discreto de **Vista General (`Overview`)**: muestra todas las ventanas abiertas con un clic.
  - Separador sutil y fila compacta de **apps ancladas** (`Config.barShowPinnedApps`, iconos reales desde `Config.pinnedApps`, incluye `dev.zed.Zed.desktop`).
- **Centro:**
  - Fecha y hora: clic para abrir/cerrar el calendario mensual (flechas `‹` / `›`, botón `Hoy`, cierre con `Esc` o clic afuera).
  - Cápsula compacta de **música MPRIS** (`Config.barShowMedia`, visible solo cuando hay reproducción activa): mini carátula, título corto con elipsis, botón rápido play/pause y clic para abrir el `MusicPopup` compartido (funciona tanto con `barPosition: "top"` como `"bottom"`).
- **Derecha:**
  - Indicadores `CPU` y `RAM` (con tooltip mostrando GB usados/totales).
  - Control de volumen (PipeWire): **clic** para silenciar/activar, **rueda del ratón** para subir/bajar.
  - Botón de **Ajustes Rápidos** (`ControlCenter`): abre/cierra el centro de control.
  - Botón de sesión: **Bloquear**, **Reiniciar** y **Apagar** (con confirmación antes de reiniciar o apagar, cierre con `Esc` o clic afuera).

## Launcher y portapapeles (Fase 2)
El launcher (`modules/launcher/`) lee las aplicaciones reales instaladas en Fedora (`.desktop` de `/usr/share/applications`, `~/.local/share/applications` y Flatpak) y el historial del portapapeles desde **KDE Klipper**.

### Atajos dentro del launcher
- **Escribir:** filtra al instante (insensible a mayúsculas y tildes).
- **`↑` / `↓` (o `Re Pág` / `Av Pág`):** navega entre resultados.
- **`Enter`:** abre la aplicación seleccionada o vuelve a copiar el elemento del portapapeles.
- **`Tab`:** alterna entre las pestañas **Aplicaciones** y **Portapapeles**.
- **`Esc` o clic afuera:** cierra el launcher.

### Control por IPC (para atajos de teclado en KDE)
Con la shell en ejecución podés invocar el launcher desde terminal o desde **Preferencias del sistema → Teclado → Atajos → Añadir nuevo → Comando o guion**:

```bash
# Abrir/cerrar el launcher en la pestaña Aplicaciones
quickshell ipc -c mi-shell-KDE call launcher toggle

# Abrir directamente en Aplicaciones
quickshell ipc -c mi-shell-KDE call launcher open

# Abrir directamente en el historial del portapapeles
quickshell ipc -c mi-shell-KDE call launcher openClipboard

# Cerrar el launcher si está abierto
quickshell ipc -c mi-shell-KDE call launcher close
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

## Personalización rápida
- Para activar/desactivar módulos, cambiar posición (`"top"` o `"bottom"`), escala (`uiScale`) o límite del historial del portapapeles (`clipboardMaxItems`), editá [`config/Config.qml`](config/Config.qml).
- Para cambiar colores, fuentes, radios o opacidad, editá [`theme/Theme.qml`](theme/Theme.qml).
- Los cambios en QML se recargan automáticamente al guardar mientras corre `dev.sh`.
