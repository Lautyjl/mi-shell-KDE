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
- `modules/dock/`: dock flotante minimalista configurable (`bottom` / `left` / `right`, `autoHide`, `dockBottomOffset` para no pisar el panel nativo de KDE y `dockPinnedApps` con IDs `.desktop` reales).
- `services/MediaService.qml` usando `Quickshell.Services.Mpris` (detección de reproductores activos, selector, metadatos, carátula, progreso y controles).
- Cápsula compacta de música integrada al dock y popup completo (`MusicPopup.qml`) en capa `Overlay` con cierre por `Esc` y clic afuera.

## Fase 4 — Panel de ajustes rápidos (Control Center)
- `modules/controlcenter/`: panel desplegable unificado para:
  - Audio (dispositivos de salida/entrada y volumen por app con PipeWire).
  - Wi-Fi / Red (`Quickshell.Networking`).
  - Bluetooth (`Quickshell.Bluetooth`).
  - Luz nocturna (integración con KDE / KWin Night Light vía DBus).

## Fase 5 — Panel de configuración visual + sincronización con KDE
- Interfaz gráfica para editar opciones de `config/Config.qml` en vivo y guardarlas de forma persistente.
- Sincronización automática de paleta de colores con el esquema activo de KDE Plasma (`kdeglobals` / `Theme.qml`).
- Perfiles de tema (oscuro puro, grafito, claro minimalista).
