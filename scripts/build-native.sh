#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CRATE_DIR="$REPO_DIR/native/kwin-window-bridge"
BIN_NAME="mi-shell-kde-window-bridge"
INSTALL_DIR="${HOME}/.local/bin"
INSTALL_PATH="$INSTALL_DIR/$BIN_NAME"
BUILT_BIN="$CRATE_DIR/target/release/$BIN_NAME"

if ! command -v cargo >/dev/null 2>&1; then
    echo "ERROR: 'cargo' no está instalado en el sistema." >&2
    echo "En Fedora instalá Rust con: sudo dnf install -y rust cargo" >&2
    exit 1
fi

echo "Compilando $BIN_NAME (release)..."
cargo build --release --manifest-path "$CRATE_DIR/Cargo.toml"

mkdir -p "$INSTALL_DIR"
install -m 755 "$BUILT_BIN" "$INSTALL_PATH.tmp"
mv -f "$INSTALL_PATH.tmp" "$INSTALL_PATH"

SIZE="$(du -h "$INSTALL_PATH" | cut -f1)"
echo "OK: Binario nativo instalado en $INSTALL_PATH ($SIZE)"
