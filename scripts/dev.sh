#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_NAME="mi-shell-KDE"
TARGET_PATH="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/$CONFIG_NAME"

if ! command -v quickshell >/dev/null 2>&1; then
    echo "ERROR: 'quickshell' no está instalado en el sistema." >&2
    echo "En Fedora 45 instalalo con: sudo dnf install -y quickshell" >&2
    exit 1
fi

if [[ ! -L "$TARGET_PATH" ]]; then
    echo "El enlace de Quickshell no existe todavía. Ejecutando install.sh..."
    "$SCRIPT_DIR/install.sh"
fi

echo "Iniciando $CONFIG_NAME con logs en consola (Ctrl+C para salir)..."
exec quickshell -c "$CONFIG_NAME"
