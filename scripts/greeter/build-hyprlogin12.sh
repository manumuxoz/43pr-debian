#!/usr/bin/env bash
# 43pr-debian: compila e instala hyprlogin enlazando el MISMO ABI de
# libhyprutils que el compositor del greeter (/usr/bin/Hyprland).
#
# En Debian 13 con los backports de Hyprland 0.55.2, /usr/bin/Hyprland enlaza
# libhyprutils.so.12 (0.13.1), mientras el libhyprutils-dev actual compila
# contra .13 (0.14.4). Un hyprlogin enlazado a .13 arranca el greeter y muere
# a los pocos segundos (greetd: "client loop failed: Broken pipe"), dejando la
# pantalla de login sin cliente.
#
# Este script:
#   1. detecta el soname de hyprutils que usa /usr/bin/Hyprland;
#   2. si hace falta, instala temporalmente libhyprutils-dev 0.13.1 para
#      compilar contra .12 (y lo restaura al terminar);
#   3. aplica los parches de desbloqueo e INFO null si faltan;
#   4. compila como tu usuario, verifica el ABI y los parches, e instala
#      /usr/bin/hyprlogin;
#   5. NO reinicia greetd: el binario se usa en el próximo login/reinicio.
#
# Uso:
#   sudo bash scripts/greeter/build-hyprlogin12.sh
#   sudo bash scripts/greeter/build-hyprlogin12.sh --src ~/src/hyprlogin
set -Eeuo pipefail
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export DEBIAN_FRONTEND=noninteractive

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SRC="$REPO/../hyprlogin-pr"
HYPRLAND_BIN=/usr/bin/Hyprland
TMPDIR="${TMPDIR:-/tmp/opencode}"
BUILD="$TMPDIR/hyprlogin-abi-build"
DEB_CACHE="$TMPDIR/libhyprutils-dev_0.13.1.deb"
DEB_URL='https://snapshot.debian.org/archive/debian/20260601T023511Z/pool/main/h/hyprutils/libhyprutils-dev_0.13.1-2~bpo13%2B1_amd64.deb'
TARGET_USER="${SUDO_USER:-}"
if [ -z "$TARGET_USER" ] && [ -n "${PKEXEC_UID:-}" ]; then
    TARGET_USER="$(getent passwd "$PKEXEC_UID" | cut -d: -f1)"
fi
[ -n "$TARGET_USER" ] || TARGET_USER=manu

say()  { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
    awk 'NR == 1 { next } /^set -Eeuo pipefail/ { exit } { sub(/^# ?/, ""); print }' "${BASH_SOURCE[0]}"
}
while (($#)); do
    case "$1" in
        --src) SRC="${2:?falta DIR}"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) die "opción desconocida: $1" ;;
    esac
done

[ "$(id -u)" -eq 0 ] || die "ejecútalo con: sudo bash $0"
[ -x "$HYPRLAND_BIN" ] || die "no existe $HYPRLAND_BIN"
[ -d "$SRC/src" ] || die "no encuentro el checkout de hyprlogin en $SRC (usa --src DIR)"
id "$TARGET_USER" >/dev/null 2>&1 || die "el usuario $TARGET_USER no existe"

run_as_user() {
    if [ "$TARGET_USER" != root ]; then
        sudo -u "$TARGET_USER" -- "$@"
    else
        "$@"
    fi
}

SONAME="$(readelf -d "$HYPRLAND_BIN" | grep -o 'libhyprutils\.so\.[0-9]*' | head -n1 || true)"
[ -n "$SONAME" ] || die "no pude detectar el soname de hyprutils de $HYPRLAND_BIN"
say "El Hyprland del greeter enlaza $SONAME"

NEED_OLD_DEV=0
case "$SONAME" in
    libhyprutils.so.12) NEED_OLD_DEV=1 ;;
    libhyprutils.so.13) NEED_OLD_DEV=0 ;;
    *)
        warn "Este script solo automatiza .12 (0.13.1) y .13 (0.14.4);"
        warn "para $SONAME instala el libhyprutils-dev que corresponda y recompila."
        die "ABI no soportado por el script" ;;
esac

# --- parches de la fuente (desbloqueo + INFO null) -------------------------
apply_patch() {
    local patch="$1" file="$2" needle="$3"
    if grep -q "$needle" "$SRC/$file"; then
        return 0
    fi
    [ -f "$patch" ] || die "falta $patch"
    say "Aplicando $(basename "$patch")"
    if [ -d "$SRC/.git" ] && run_as_user git -C "$SRC" apply --check "$patch" 2>/dev/null; then
        run_as_user git -C "$SRC" apply "$patch"
    elif command -v patch >/dev/null 2>&1; then
        patch -p1 -d "$SRC" <"$patch"
    else
        die "no pude aplicar $patch"
    fi
}
apply_patch "$REPO/patches/hyprlogin-0.3.0-unlock-race.patch" \
    "src/core/hyprlock.hpp" "m_bUnlockQueued"
apply_patch "$REPO/patches/hyprlogin-0.3.0-info-null.patch" \
    "src/auth/Greetd.hpp" "postInfoResponse"

# --- libhyprutils-dev temporal si el ABI no coincide -----------------------
CURRENT_PC="$(pkg-config --modversion hyprutils 2>/dev/null || true)"
RESTORE_DEV=0
restore_dev() {
    if [ "$RESTORE_DEV" -eq 1 ]; then
        say "Restaurando libhyprutils-dev actual"
        apt-get install --reinstall -y libhyprutils-dev \
            || warn "no pude restaurar libhyprutils-dev; ejecuta: sudo apt-get install --reinstall libhyprutils-dev"
    fi
}
trap restore_dev EXIT

if [ "$NEED_OLD_DEV" -eq 1 ] && [ "$CURRENT_PC" != "0.13.1" ]; then
    say "Compilando contra 0.13.1 ($SONAME); instalando libhyprutils-dev 0.13.1 temporalmente"
    mkdir -p "$TMPDIR"
    if [ ! -f "$DEB_CACHE" ]; then
        command -v curl >/dev/null 2>&1 || die "falta curl para descargar $DEB_URL"
        curl -fL -o "$DEB_CACHE" "$DEB_URL"
    fi
    dpkg --force-downgrade -i "$DEB_CACHE"
    RESTORE_DEV=1
    CURRENT_PC="$(pkg-config --modversion hyprutils 2>/dev/null || true)"
    [ "$CURRENT_PC" = "0.13.1" ] || die "libhyprutils-dev no quedó en 0.13.1 (es '$CURRENT_PC')"
fi
say "hyprutils-dev para compilar: ${CURRENT_PC:-?}"

# --- build ----------------------------------------------------------------
rm -rf "$BUILD"
install -d -o "$TARGET_USER" -g "$(id -gn "$TARGET_USER")" "$BUILD"
say "Compilando como $TARGET_USER"
run_as_user cmake --no-warn-unused-cli -DCMAKE_BUILD_TYPE:STRING=Release \
    -S "$SRC" -B "$BUILD"
run_as_user cmake --build "$BUILD" --config Release --target hyprlogin -j"$(nproc)"

BIN="$BUILD/hyprlogin"
[ -x "$BIN" ] || die "no se generó $BIN"
say "Verificando el binario"
readelf -d "$BIN" | grep NEEDED | grep -i hypr || true
readelf -d "$BIN" | grep "$SONAME" >/dev/null \
    || die "el binario no enlaza $SONAME"
strings "$BIN" | grep 'Queuing unlock' >/dev/null \
    || die "falta el parche de desbloqueo"
strings "$BIN" | grep 'response":null' >/dev/null \
    || die "falta la respuesta null de INFO"

say "Instalando /usr/bin/hyprlogin (sin tocar greetd)"
install -m755 "$BIN" /usr/bin/hyprlogin
hyprlogin --version || true
readelf -d /usr/bin/hyprlogin | grep NEEDED | grep -i hypr || true

say "Listo"
echo "No he reiniciado greetd; el binario se usará en el próximo login o reinicio."
echo "Rescate si el greeter fallara:"
echo "  sudo install -m755 /home/manu/Proyectos/hyprlogin-instalacion/hyprlogin /usr/bin/hyprlogin"
