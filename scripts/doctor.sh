#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CONFIG_NAME="mi-shell-KDE"
SERVICE_NAME="mi-shell-kde.service"
CONFIG_BASE="${XDG_CONFIG_HOME:-$HOME/.config}"
QUICKSHELL_LINK="$CONFIG_BASE/quickshell/$CONFIG_NAME"
BRIDGE_BIN="${HOME}/.local/bin/mi-shell-kde-window-bridge"
USER_CONFIG="$CONFIG_BASE/$CONFIG_NAME/user-config.json"

echo "=== mi-shell-KDE doctor ==="
echo

# 1. Entorno
echo "[Entorno]"
if [[ -f /etc/os-release ]]; then
    PRETTY="$(grep '^PRETTY_NAME=' /etc/os-release | cut -d= -f2- | tr -d '"')"
    echo "  SO:         ${PRETTY:-desconocido}"
fi
if command -v quickshell >/dev/null 2>&1; then
    echo "  Quickshell: $(quickshell --version 2>&1 | head -n1)"
else
    echo "  Quickshell: FALTANTE"
fi
if command -v plasmashell >/dev/null 2>&1; then
    echo "  Plasma:     $(plasmashell --version 2>&1 | head -n1)"
fi
if command -v rustc >/dev/null 2>&1; then
    echo "  Rust:       $(rustc --version 2>&1 | head -n1)"
fi
echo

# 2. Symlink y configuración
echo "[Instalación]"
if [[ -L "$QUICKSHELL_LINK" ]]; then
    LINK_TARGET="$(readlink -f "$QUICKSHELL_LINK")"
    if [[ "$LINK_TARGET" == "$REPO_DIR" ]]; then
        echo "  Symlink:    OK ($QUICKSHELL_LINK -> $LINK_TARGET)"
    else
        echo "  Symlink:    AVISO apunta a otra ruta ($LINK_TARGET)"
    fi
elif [[ -e "$QUICKSHELL_LINK" ]]; then
    echo "  Symlink:    ERROR existe pero no es symlink ($QUICKSHELL_LINK)"
else
    echo "  Symlink:    FALTANTE (ejecutá ./install.sh)"
fi

if [[ -x "$BRIDGE_BIN" ]]; then
    BIN_SIZE="$(du -h "$BRIDGE_BIN" | cut -f1)"
    echo "  Bridge:     OK ($BRIDGE_BIN, $BIN_SIZE)"
else
    echo "  Bridge:     FALTANTE (ejecutá ./scripts/build-native.sh)"
fi

BRIDGE_PID="$(pgrep -f -o "$BRIDGE_BIN" || true)"
if [[ -n "$BRIDGE_PID" && -r "/proc/$BRIDGE_PID/status" ]]; then
    BRIDGE_RSS="$(awk '/^VmRSS:/ { print $2 " " $3 }' "/proc/$BRIDGE_PID/status")"
    echo "  Bridge RSS: PID $BRIDGE_PID · ${BRIDGE_RSS:-desconocido}"
else
    echo "  Bridge RSS: no está en ejecución"
fi

if [[ -f "$USER_CONFIG" ]]; then
    CFG_VER="$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d.get("version","?"))' "$USER_CONFIG" 2>/dev/null || echo "inválido")"
    echo "  Config:     OK ($USER_CONFIG, version=$CFG_VER)"
else
    echo "  Config:     aún no creado (usa valores por defecto)"
fi
echo

# 3. Servicio systemd y memoria cgroup
echo "[Servicio systemd]"
if command -v systemctl >/dev/null 2>&1; then
    ENABLED="$(systemctl --user is-enabled "$SERVICE_NAME" 2>&1 || true)"
    ACTIVE="$(systemctl --user is-active "$SERVICE_NAME" 2>&1 || true)"
    echo "  Enabled:    ${ENABLED:-desconocido}"
    echo "  Active:     ${ACTIVE:-desconocido}"

    MAIN_PID="$(systemctl --user show -p MainPID --value "$SERVICE_NAME" 2>/dev/null || true)"
    CGROUP_REL="$(systemctl --user show -p ControlGroup --value "$SERVICE_NAME" 2>/dev/null || true)"
    echo "  MainPID:    ${MAIN_PID:-0}"

    if [[ -n "$CGROUP_REL" && -d "/sys/fs/cgroup$CGROUP_REL" ]]; then
        CG_DIR="/sys/fs/cgroup$CGROUP_REL"
        CG_CUR="$(awk '{ printf "%.1f MB", $1/1048576 }' "$CG_DIR/memory.current" 2>/dev/null || echo "n/d")"
        CG_PEAK="$(awk '{ printf "%.1f MB", $1/1048576 }' "$CG_DIR/memory.peak" 2>/dev/null || echo "n/d")"
        CG_ANON="$(awk '/^anon / { printf "%.1f MB", $2/1048576 }' "$CG_DIR/memory.stat" 2>/dev/null || echo "n/d")"
        echo "  Cgroup mem: actual $CG_CUR · anon $CG_ANON · pico $CG_PEAK"
    fi
else
    echo "  systemctl no disponible"
fi
echo

# 4. Dependencias opcionales
echo "[Herramientas]"
for cmd in ffmpeg kdialog wl-paste cava spectacle cliphist; do
    if command -v "$cmd" >/dev/null 2>&1; then
        echo "  $cmd: OK"
    else
        echo "  $cmd: no instalado"
    fi
done
echo

# 5. Chequeo rápido qmllint-qt6
echo "[qmllint-qt6]"
if command -v qmllint-qt6 >/dev/null 2>&1; then
    LINT_OUT="$(qmllint-qt6 -I /usr/lib64/qt6/qml -I "$REPO_DIR" \
        "$REPO_DIR/shell.qml" \
        "$REPO_DIR/config/Config.qml" \
        "$REPO_DIR/services/ControlService.qml" \
        "$REPO_DIR/modules/hub/HubQuickSettingsView.qml" \
        "$REPO_DIR/modules/settings/Settings.qml" 2>&1 || true)"
    REAL_ISSUES="$(printf '%s\n' "$LINT_OUT" | grep -E '^(Warning|Error):.*\[(unqualified|unused-imports|missing-property|syntax|incompatible-type|deprecated|shadowed)\]' | grep -v -E '(unknown attached property|Member "instances" not found)' || true)"
    if [[ -z "$REAL_ISSUES" ]]; then
        echo "  OK: 0 warnings reales en archivos clave"
    else
        ISSUE_COUNT="$(printf '%s\n' "$REAL_ISSUES" | wc -l)"
        echo "  AVISO: $ISSUE_COUNT warnings/errores reales:"
        printf '%s\n' "$REAL_ISSUES" | head -n 15 | sed 's/^/    /'
    fi
else
    echo "  qmllint-qt6 no instalado"
fi
echo

# 6. Logs recientes
echo "[journalctl reciente ($SERVICE_NAME)]"
if command -v journalctl >/dev/null 2>&1; then
    J_ARGS=(--user -u "$SERVICE_NAME" -n 40 --no-pager)
    if [[ -n "${MAIN_PID:-}" && "${MAIN_PID:-0}" != "0" ]]; then
        J_ARGS+=(_PID="$MAIN_PID")
    fi
    RECENT_ERR="$(journalctl "${J_ARGS[@]}" 2>/dev/null | grep -iE '(error|warn|crit|qml:|referenceerror|typeerror|cannot|failed)' || true)"
    if [[ -z "$RECENT_ERR" ]]; then
        echo "  OK: sin errores ni warnings en la instancia actual (PID ${MAIN_PID:-n/d})"
    else
        printf '%s\n' "$RECENT_ERR" | tail -n 12 | sed 's/^/  /'
    fi
else
    echo "  journalctl no disponible"
fi
