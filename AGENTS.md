# AGENTS.md — Reglas permanentes para `mi-shell-KDE`

Este archivo define las reglas obligatorias para cualquier agente o sesión futura que trabaje sobre este repositorio.

## Entorno del proyecto
- **SO:** Fedora Linux 45 (KDE Plasma Desktop Edition)
- **Sesión:** Wayland (`KDE Plasma 6.8.4` / `KWin 6.8.4`)
- **Framework:** Quickshell `0.2.1` (paquete oficial de Fedora) sobre `Qt 6.12.1`
- **Pantalla principal:** `1920x1080 @ 60 Hz`, escala `1`

## Reglas obligatorias
1. **No tocar el panel nativo de KDE Plasma:** nunca borrar, ocultar, deshabilitar ni modificar la configuración de `plasmashell` o sus paneles sin pedido explícito del usuario.
2. **Arquitectura 100% modular:**
   - `shell.qml` es solo un punto de entrada mínimo que carga módulos habilitados desde `config/Config.qml`.
   - La lógica del sistema (reloj, CPU, RAM, audio, red, MPRIS, procesos, DBus) va siempre en `services/`, nunca mezclada dentro de componentes visuales.
   - Cada funcionalidad visual vive en su propia carpeta dentro de `modules/<nombre>/` con su `qmldir`.
3. **Tema centralizado (`theme/Theme.qml`):**
   - Prohibido escribir colores (`#hex`, `Qt.rgba`, nombres de color), familias de fuentes, radios o espaciados de diseño a mano dentro de `modules/`.
   - Usar siempre las propiedades de `Theme` y escalar dimensiones con `Config.uiScale`.
   - Para mantener máxima nitidez en `1920x1080` a escala `1`, usar `renderType: Text.NativeRendering` en todos los textos nuevos y redondear medidas/posiciones calculadas con `Math.round(...)`.
4. **Configuración centralizada (`config/Config.qml`):**
   - Todo módulo nuevo debe tener un interruptor `enable<Modulo>` en `Config.qml` (apagado por defecto hasta estar validado si corresponde).
5. **No romper módulos existentes:** antes de cambiar un servicio compartido o un singleton, revisar todos sus usos en `modules/`.
6. **Compatibilidad con KWin Wayland:**
   - No depender de protocolos exclusivos de Hyprland (`Quickshell.Hyprland`).
   - Cuando un protocolo estándar de Wayland no esté expuesto por KWin (ej. `wlr-foreign-toplevel-management` para título de ventana activa), proveer siempre un fallback limpio sin errores en logs.
7. **Verificación obligatoria antes de confirmar:**
   - Asegurarse de que `./scripts/install.sh` mantenga el symlink en `~/.config/quickshell/mi-shell-KDE`.
   - Probar la shell con logs reales (ej. `timeout 5 quickshell -c mi-shell-KDE`) y confirmar que no hay errores ni warnings de QML, imports o Qt6.
8. **Idioma y Git:**
   - Mantener documentación, comentarios y mensajes de usuario en español claro.
   - Usar commits limpios y descriptivos en la rama `main`.
