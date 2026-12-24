#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_NAME="mi-shell-KDE"
SERVICE_NAME="mi-shell-kde.service"
CONFIG_BASE="${XDG_CONFIG_HOME:-$HOME/.config}"
QUICKSHELL_LINK="$CONFIG_BASE/quickshell/$CONFIG_NAME"
SERVICE_DIR="$CONFIG_BASE/systemd/user"
SERVICE_PATH="$SERVICE_DIR/$SERVICE_NAME"
QUICKSHELL_BIN="$(command -v quickshell || true)"

usage() {
    cat <<EOF
Uso: $(basename "$0") [--enable | --disable | --status]

Administra el arranque automático de $CONFIG_NAME mediante systemd de usuario
($SERVICE_PATH).

Opciones:
  --enable   Crea/actualiza el servicio de usuario y lo habilita en graphical-session.target
  --disable  Deshabilita y detiene el servicio de usuario (conserva el repositorio)
  --status   Muestra si el servicio existe, si está habilitado y su estado actual
  -h, --help Muestra esta ayuda
EOF
}

write_service_file() {
    if [[ -z "$QUICKSHELL_BIN" ]]; then
        echo "ERROR: 'quickshell' no está instalado en el sistema." >&2
        echo "En Fedora 45 instalalo con: sudo dnf install -y quickshell" >&2
        exit 1
    fi

    if [[ ! -L "$QUICKSHELL_LINK" ]]; then
        echo "Creando enlace simbólico en Quickshell..."
        "$SCRIPT_DIR/install.sh"
    fi

    mkdir -p "$SERVICE_DIR"
    cat >"$SERVICE_PATH" <<EOF
[Unit]
Description=mi-shell-KDE (Quickshell desktop shell)
PartOf=graphical-session.target
After=graphical-session.target plasma-workspace-wayland.target

[Service]
Type=simple
ExecStart=$QUICKSHELL_BIN -c $CONFIG_NAME
Restart=on-failure
RestartSec=2s
Slice=session.slice

[Install]
WantedBy=graphical-session.target
EOF
}

enable_autostart() {
    write_service_file
    systemctl --user daemon-reload
    systemctl --user enable --now "$SERVICE_NAME"
    echo "OK: Arranque automático habilitado."
    echo "  Servicio: $SERVICE_PATH"
    echo "  Target:   graphical-session.target (compatible con plasma-workspace-wayland.target)"
}

disable_autostart() {
    if command -v systemctl >/dev/null 2>&1; then
        systemctl --user disable --now "$SERVICE_NAME" 2>/dev/null || true
    fi
    if [[ -f "$SERVICE_PATH" ]]; then
        rm -f "$SERVICE_PATH"
        if command -v systemctl >/dev/null 2>&1; then
            systemctl --user daemon-reload 2>/dev/null || true
        fi
        echo "OK: Arranque automático deshabilitado y servicio eliminado."
    else
        echo "OK: El servicio no estaba instalado."
    fi
}

show_status() {
    echo "Servicio: $SERVICE_PATH"
    if [[ -f "$SERVICE_PATH" ]]; then
        echo "Archivo:  presente"
    else
        echo "Archivo:  no creado (autostart no habilitado)"
    fi

    if [[ -L "$QUICKSHELL_LINK" ]]; then
        echo "Symlink:  $QUICKSHELL_LINK -> $(readlink -f "$QUICKSHELL_LINK")"
    else
        echo "Symlink:  faltante (ejecutá ./scripts/install.sh)"
    fi

    if ! command -v systemctl >/dev/null 2>&1; then
        echo "systemd:  systemctl no disponible"
        return 0
    fi

    local enabled_state active_state
    enabled_state="$(systemctl --user is-enabled "$SERVICE_NAME" 2>&1 || true)"
    active_state="$(systemctl --user is-active "$SERVICE_NAME" 2>&1 || true)"
    echo "Enabled:  ${enabled_state:-desconocido}"
    echo "Active:   ${active_state:-desconocido}"
}

if [[ $# -ne 1 ]]; then
    usage >&2
    exit 1
fi

case "$1" in
    --enable)
        enable_autostart
        ;;
    --disable)
        disable_autostart
        ;;
    --status)
        show_status
        ;;
    -h|--help)
        usage
        ;;
    *)
        echo "Opción no válida: $1" >&2
        usage >&2
        exit 1
        ;;
esac
