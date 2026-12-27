#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_NAME="mi-shell-KDE"
CONFIG_BASE="${XDG_CONFIG_HOME:-$HOME/.config}"
CACHE_BASE="${XDG_CACHE_HOME:-$HOME/.cache}"
QUICKSHELL_LINK="$CONFIG_BASE/quickshell/$CONFIG_NAME"
BRIDGE_BIN="${HOME}/.local/bin/mi-shell-kde-window-bridge"
USER_CONFIG_DIR="$CONFIG_BASE/$CONFIG_NAME"
USER_CACHE_DIR="$CACHE_BASE/$CONFIG_NAME"

PURGE=0
for arg in "$@"; do
    case "$arg" in
        --purge)
            PURGE=1
            ;;
        -h|--help)
            cat <<EOF
Uso: $(basename "$0") [--purge]

Detiene y deshabilita mi-shell-kde.service, elimina la unidad systemd,
el enlace simbólico en ~/.config/quickshell/$CONFIG_NAME y el binario
~/.local/bin/mi-shell-kde-window-bridge.

Por defecto CONSERVA tu configuración en $USER_CONFIG_DIR/user-config.json.
Opciones:
  --purge  Elimina también $USER_CONFIG_DIR y $USER_CACHE_DIR
EOF
            exit 0
            ;;
        *)
            echo "Opción no válida: $arg (usá --purge o --help)" >&2
            exit 1
            ;;
    esac
done

echo "==> Desinstalando $CONFIG_NAME..."

# 1. Detener, deshabilitar y quitar servicio systemd de usuario
"$REPO_DIR/scripts/autostart.sh" --disable

# 2. Eliminar symlink de Quickshell (sin borrar directorios reales)
if [[ -L "$QUICKSHELL_LINK" ]]; then
    rm -f "$QUICKSHELL_LINK"
    echo "OK: Symlink eliminado ($QUICKSHELL_LINK)"
elif [[ -e "$QUICKSHELL_LINK" ]]; then
    echo "AVISO: '$QUICKSHELL_LINK' existe y no es un enlace simbólico; se conservó por seguridad."
else
    echo "OK: Symlink no estaba presente ($QUICKSHELL_LINK)"
fi

# 3. Eliminar binario nativo Rust
if [[ -f "$BRIDGE_BIN" || -L "$BRIDGE_BIN" ]]; then
    rm -f "$BRIDGE_BIN"
    echo "OK: Binario nativo eliminado ($BRIDGE_BIN)"
else
    echo "OK: Binario nativo no estaba presente ($BRIDGE_BIN)"
fi

# 4. Configuración y caché de usuario
if [[ "$PURGE" -eq 1 ]]; then
    if [[ -d "$USER_CONFIG_DIR" ]]; then
        rm -rf "$USER_CONFIG_DIR"
        echo "OK: Configuración eliminada ($USER_CONFIG_DIR)"
    fi
    if [[ -d "$USER_CACHE_DIR" ]]; then
        rm -rf "$USER_CACHE_DIR"
        echo "OK: Caché eliminada ($USER_CACHE_DIR)"
    fi
else
    if [[ -f "$USER_CONFIG_DIR/user-config.json" ]]; then
        echo "OK: Configuración conservada en $USER_CONFIG_DIR/user-config.json"
        echo "    (pasá --purge si querés borrarla también)"
    fi
fi

echo "==> Desinstalación completa."
