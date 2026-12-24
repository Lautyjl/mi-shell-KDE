# Roadmap — `mi-shell-KDE`

Plan de evolución modular de la desktop shell sobre Fedora + KDE Plasma 6 (Wayland) + Quickshell.

## Fase 0 — Auditoría y entorno base (Completada)
- Verificación de Fedora 45, KDE Plasma 6.8.4, Qt 6.12.1, Wayland y monitor `1920x1080 @ 60 Hz`.
- Instalación de `quickshell 0.2.1` desde el repositorio oficial de Fedora 45.
- Verificación de PipeWire (`wpctl`) y herramientas del sistema.

## Fase 1 — Arquitectura modular + MVP funcional (Actual)
- Estructura desacoplada: `shell.qml`, `config/Config.qml`, `theme/Theme.qml`, `services/`, `modules/bar/`, `scripts/`.
- Barra superior minimalista oscura:
  - Izquierda: botón/logo de inicio (abre KRunner) + título de ventana activa con fallback limpio para KWin.
  - Centro: fecha y hora con popup de calendario mensual navegable.
  - Derecha: CPU y RAM, control de volumen PipeWire (clic para mutear, rueda para ajustar) y menú de sesión (bloquear, reiniciar, apagar con confirmación).
- Scripts `install.sh` (symlink) y `dev.sh` (ejecución con logs en terminal).

## Fase 2 — Launcher de apps + historial del portapapeles
- `modules/launcher/`: lanzador rápido de aplicaciones (`DesktopEntries`) con búsqueda difusa y navegación por teclado.
- `services/ClipboardService.qml` y popup de historial del portapapeles integrado con Wayland.
- Atajos de teclado globales y toggle desde `Config.qml` (`enableLauncher`).

## Fase 3 — Dock + widget de música MPRIS
- `modules/dock/`: dock inferior minimalista configurable (con opción de no interferir con el panel nativo de KDE).
- `services/MediaService.qml` usando `Quickshell.Services.Mpris`.
- Controles de reproducción (reproducir/pausar, anterior, siguiente, progreso y título).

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
