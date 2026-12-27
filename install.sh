#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_NAME="mi-shell-KDE"
CONFIG_BASE="${XDG_CONFIG_HOME:-$HOME/.config}"
QUICKSHELL_DIR="$CONFIG_BASE/quickshell"
TARGET_PATH="$QUICKSHELL_DIR/$CONFIG_NAME"

echo "==> Instalando $CONFIG_NAME..."

# 1. Chequeo de dependencias obligatorias y opcionales (Fedora / KDE Plasma 6 Wayland)
declare -A REQ_CMDS=(
    [quickshell]="quickshell"
    [cargo]="cargo"
    [rustc]="rust"
    [ffmpeg]="ffmpeg-free"
    [kdialog]="kdialog"
    [wl-paste]="wl-clipboard"
    [python3]="python3"
    [qdbus-qt6]="qt6-qttools"
    [systemctl]="systemd"
)

declare -A OPT_CMDS=(
    [cava]="cava"
    [spectacle]="spectacle"
    [cliphist]="cliphist"
)

MISSING_PKGS=()
MISSING_CMDS=()
for cmd in quickshell cargo rustc ffmpeg kdialog wl-paste python3 qdbus-qt6 systemctl; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        MISSING_CMDS+=("$cmd")
        pkg="${REQ_CMDS[$cmd]}"
        if [[ " ${MISSING_PKGS[*]-} " != *" $pkg "* ]]; then
            MISSING_PKGS+=("$pkg")
        fi
    fi
done

if [[ ${#MISSING_CMDS[@]} -gt 0 ]]; then
    echo "ERROR: Faltan dependencias obligatorias: ${MISSING_CMDS[*]}" >&2
    echo "Instalá los paquetes necesarios en Fedora con:" >&2
    echo "  sudo dnf install -y ${MISSING_PKGS[*]}" >&2
    exit 1
fi

MISSING_OPT=()
for cmd in cava spectacle cliphist; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        MISSING_OPT+=("${OPT_CMDS[$cmd]}")
    fi
done
if [[ ${#MISSING_OPT[@]} -gt 0 ]]; then
    echo "AVISO: Dependencias opcionales no encontradas (funciones extra): ${MISSING_OPT[*]}"
    echo "  Podés instalarlas con: sudo dnf install -y ${MISSING_OPT[*]}"
fi

# 2. Compilación e instalación del puente nativo en Rust
"$REPO_DIR/scripts/build-native.sh"

# 3. Enlace simbólico idempotente en ~/.config/quickshell/mi-shell-KDE
mkdir -p "$QUICKSHELL_DIR"
if [[ -L "$TARGET_PATH" ]]; then
    CURRENT_TARGET="$(readlink -f "$TARGET_PATH")"
    if [[ "$CURRENT_TARGET" == "$REPO_DIR" ]]; then
        echo "OK: Symlink ya apunta a este proyecto ($TARGET_PATH -> $REPO_DIR)"
    else
        ln -sfn "$REPO_DIR" "$TARGET_PATH"
        echo "OK: Symlink actualizado ($TARGET_PATH -> $REPO_DIR)"
    fi
elif [[ -e "$TARGET_PATH" ]]; then
    BACKUP_PATH="${TARGET_PATH}.bak.$(date +%Y%m%d-%H%M%S)"
    echo "AVISO: '$TARGET_PATH' existe y no es un symlink. Respaldando en:"
    echo "  $BACKUP_PATH"
    mv "$TARGET_PATH" "$BACKUP_PATH"
    ln -s "$REPO_DIR" "$TARGET_PATH"
    echo "OK: Symlink creado ($TARGET_PATH -> $REPO_DIR)"
else
    ln -s "$REPO_DIR" "$TARGET_PATH"
    echo "OK: Symlink creado ($TARGET_PATH -> $REPO_DIR)"
fi

# 4. Instalación/actualización y arranque del servicio systemd de usuario
"$REPO_DIR/scripts/autostart.sh" --enable

cat <<EOF

==> Instalación completa.

Siguientes pasos recomendados:
  - Diagnóstico rápido:   ./scripts/doctor.sh
  - Atajo para Launcher:  Preferencias del sistema → Teclado → Atajos → Añadir nuevo → Comando o guion
      Comando: quickshell ipc -c mi-shell-KDE call launcher toggle
      Tecla:   Meta+Espacio (o Alt+Espacio)
  - Para abrir el Hub:    quickshell ipc -c mi-shell-KDE call hub toggle
  - Para desinstalar:     ./uninstall.sh (agregá --purge para borrar también tu config)
EOF
