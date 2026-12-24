#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CONFIG_NAME="mi-shell-KDE"
CONFIG_BASE="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell"
TARGET_PATH="$CONFIG_BASE/$CONFIG_NAME"

mkdir -p "$CONFIG_BASE"

if [[ -L "$TARGET_PATH" ]]; then
    CURRENT_TARGET="$(readlink -f "$TARGET_PATH")"
    if [[ "$CURRENT_TARGET" == "$REPO_DIR" ]]; then
        echo "OK: El enlace simbólico ya apunta a este proyecto:"
        echo "  $TARGET_PATH -> $REPO_DIR"
    else
        echo "Actualizando enlace simbólico existente..."
        echo "  Anterior: $CURRENT_TARGET"
        ln -sfn "$REPO_DIR" "$TARGET_PATH"
        echo "OK: Enlace actualizado correctamente:"
        echo "  $TARGET_PATH -> $REPO_DIR"
    fi
elif [[ -e "$TARGET_PATH" ]]; then
    echo "ERROR: '$TARGET_PATH' ya existe y no es un enlace simbólico." >&2
    echo "Por seguridad no se modificó ni borró nada. Revisalo manualmente." >&2
    exit 1
else
    ln -s "$REPO_DIR" "$TARGET_PATH"
    echo "OK: Enlace creado correctamente:"
    echo "  $TARGET_PATH -> $REPO_DIR"
fi

"$SCRIPT_DIR/build-native.sh"

echo "Ahora podés iniciar la shell con: ./scripts/dev.sh"
