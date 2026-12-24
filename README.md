# mi-shell-KDE

Desktop shell propia, minimalista oscura y 100% modular para **Fedora Linux + KDE Plasma 6 (Wayland)** construida con **Quickshell (QML / Qt6)**.

> No reemplaza ni modifica el panel nativo de KDE Plasma: convive en paralelo para probar e iterar de forma segura.

## Requisitos verificados
- Fedora Linux 45 (KDE Plasma Desktop Edition)
- KDE Plasma 6.8.4 / KWin 6.8.4 (Wayland)
- Qt 6.12.1
- Quickshell `0.2.1` (`sudo dnf install -y quickshell`)
- PipeWire (`wpctl` / `Quickshell.Services.Pipewire`)
- Fuentes usadas por el tema: `Noto Sans` y `Fira Code`

## Estructura del proyecto
```text
mi-shell-KDE/
├── shell.qml                 # Punto de entrada mínimo (solo carga módulos activos)
├── config/
│   ├── qmldir
│   └── Config.qml            # Interruptores, posición, escala y parámetros
├── theme/
│   ├── qmldir
│   └── Theme.qml             # Colores, fuentes, radios, opacidad y espaciados
├── services/
│   ├── qmldir
│   ├── TimeService.qml       # Reloj, fechas y calendario mensual en español
│   └── SystemService.qml     # CPU, RAM, volumen PipeWire, ventana activa y sesión
├── modules/
│   └── bar/
│       ├── qmldir
│       ├── Bar.qml           # Barra superior minimalista
│       ├── BarPill.qml       # Contenedor interactivo reutilizable
│       ├── IconGlyph.qml     # Iconos vectoriales monocromos (sin depender de Nerd Fonts)
│       ├── CalendarPopup.qml # Popup de calendario mensual
│       └── SessionPopup.qml  # Popup de sesión con confirmación
├── scripts/
│   ├── install.sh            # Crea symlink en ~/.config/quickshell/mi-shell-KDE
│   └── dev.sh                # Lanza quickshell con logs en la terminal
├── AGENTS.md                 # Reglas permanentes para futuras sesiones
└── ROADMAP.md                # Plan de fases futuras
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
  - Botón/logo de inicio: abre **KRunner**.
  - Título de ventana activa: se actualiza vía Wayland (`ToplevelManager`). Si KWin no expone ese protocolo, muestra el texto alternativo configurado en `Config.fallbackWindowTitle` (`"Escritorio"`) sin errores.
- **Centro:**
  - Fecha y hora: clic para abrir/cerrar el calendario mensual (flechas `‹` / `›` y botón `Hoy`).
- **Derecha:**
  - Indicadores `CPU` y `RAM` (con tooltip mostrando GB usados/totales).
  - Control de volumen (PipeWire): **clic** para silenciar/activar, **rueda del ratón** para subir/bajar.
  - Botón de sesión: **Bloquear**, **Reiniciar** y **Apagar** (con confirmación antes de reiniciar o apagar).

## Personalización rápida
- Para activar/desactivar módulos, cambiar posición (`"top"` o `"bottom"`) o escala (`uiScale`), editá [`config/Config.qml`](config/Config.qml).
- Para cambiar colores, fuentes, radios o opacidad, editá [`theme/Theme.qml`](theme/Theme.qml).
- Los cambios en QML se recargan automáticamente al guardar mientras corre `dev.sh`.
