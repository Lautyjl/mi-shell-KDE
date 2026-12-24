# mi-shell-KDE

Desktop shell propia, minimalista oscura y 100% modular para **Fedora Linux + KDE Plasma 6 (Wayland)** construida con **Quickshell (QML / Qt6)**.

> No reemplaza ni modifica el panel nativo de KDE Plasma: convive en paralelo para probar e iterar de forma segura.

## Requisitos verificados
- Fedora Linux 45 (KDE Plasma Desktop Edition)
- KDE Plasma 6.8.4 / KWin 6.8.4 (Wayland)
- Qt 6.12.1
- Quickshell `0.2.1` (`sudo dnf install -y quickshell`)
- PipeWire (`wpctl` / `Quickshell.Services.Pipewire`)
- Herramientas de KDE / sistema usadas vía D-Bus: `qdbus-qt6`, `busctl`, `dbus-monitor`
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
│   ├── SystemService.qml       # CPU, RAM, volumen PipeWire, ventana activa y sesión
│   ├── KWinService.qml         # Escritorios virtuales y Vista General (Overview) vía D-Bus
│   ├── AppsService.qml         # Aplicaciones reales (.desktop sistema, usuario y Flatpak)
│   └── ClipboardService.qml    # Historial del portapapeles integrado con KDE Klipper
├── modules/
│   ├── bar/
│   │   ├── qmldir
│   │   ├── Bar.qml             # Barra superior/inferior minimalista
│   │   ├── BarPill.qml         # Contenedor interactivo reutilizable
│   │   ├── IconGlyph.qml       # Iconos vectoriales monocromos (sin depender de Nerd Fonts)
│   │   ├── CalendarPopup.qml   # Popup de calendario mensual (Esc + clic afuera)
│   │   └── SessionPopup.qml    # Popup de sesión con confirmación (Esc + clic afuera)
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

## Controles de la barra (Fase 1)
- **Izquierda:**
  - Botón/logo de inicio: abre/cierra el **launcher propio** (si `Config.enableLauncher` es `false`, usa KRunner como respaldo).
  - Indicador interactivo de **escritorios virtuales reales de KDE Plasma 6** (vía KWin D-Bus): **clic** para cambiar de escritorio, **rueda del ratón** para recorrerlos.
  - Botón discreto de **Vista General (`Overview`)**: muestra todas las ventanas abiertas con un clic.
- **Centro:**
  - Fecha y hora: clic para abrir/cerrar el calendario mensual (flechas `‹` / `›`, botón `Hoy`, cierre con `Esc` o clic afuera).
- **Derecha:**
  - Indicadores `CPU` y `RAM` (con tooltip mostrando GB usados/totales).
  - Control de volumen (PipeWire): **clic** para silenciar/activar, **rueda del ratón** para subir/bajar.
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

## Personalización rápida
- Para activar/desactivar módulos, cambiar posición (`"top"` o `"bottom"`), escala (`uiScale`) o límite del historial del portapapeles (`clipboardMaxItems`), editá [`config/Config.qml`](config/Config.qml).
- Para cambiar colores, fuentes, radios o opacidad, editá [`theme/Theme.qml`](theme/Theme.qml).
- Los cambios en QML se recargan automáticamente al guardar mientras corre `dev.sh`.
