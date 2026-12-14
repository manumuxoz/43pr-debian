#!/usr/bin/env bash
# 43pr-debian: instala la pila completa de huella dactilar (EgisTec egismoc).
#
#   - compila el fork libfprint-egismoc-sdcp y lo instala en /usr/local para
#     que `apt upgrade` no vuelva a sustituirlo por el libfprint de Debian;
#   - retira los backups libfprint-2.so.*.bak* de los directorios de librerías
#     (ldconfig los interpreta como versión más nueva y los carga en vez del
#     fork: es la causa de que la huella "se desactive");
#   - instala el drop-in de fprintd (sin StartLimit, reinicio tras fallo);
#   - instala la regla udev que mantiene el sensor alimentado;
#   - instala /etc/pam.d/greetd con pam_fprintd delante del password;
#   - instala el hook que desbloquea el llavero de GNOME con una contraseña
#     sellada en el TPM2 (el login por huella no produce PAM_AUTHTOK);
#   - compila/instala o conserva hyprlogin con el ABI de hyprutils correcto;
#
# Uso:
#   sudo bash scripts/fingerprint/instalar.sh
#   pkexec bash scripts/fingerprint/instalar.sh
#   sudo bash scripts/fingerprint/instalar.sh --libfprint-src ~/src/libfprint-sdcp
#
# Opciones:
#   --libfprint-src DIR   checkout del fork (defecto: ../libfprint-sdcp)
#   --hyprlogin-src DIR   checkout de hyprlogin (defecto: ../hyprlogin-pr)
#   --skip-libfprint      no recompilar/instalar libfprint
#   --skip-hyprlogin      no recompilar/instalar el greeter
#   --no-apt              no instalar dependencias con apt-get
#   --help
#
# Tras ejecutarlo, enrola la huella como tu usuario (NO con sudo):
#   fprintd-enroll -f right-index-finger
set -Eeuo pipefail

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export DEBIAN_FRONTEND=noninteractive

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
LIBFPRINT_SRC="$REPO/../libfprint-sdcp"
HYPRLOGIN_SRC="$REPO/../hyprlogin-pr"
DO_LIBFPRINT=1
DO_HYPRLOGIN=1
DO_APT=1
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="/var/backups/43pr-fingerprint/$STAMP"
BUILD="${KEEP_BUILD_DIR:-/var/tmp/43pr-fingerprint-build.$$}"
LOADED=""

say()  { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
    awk 'NR == 1 { next } /^set -Eeuo pipefail/ { exit } { sub(/^# ?/, ""); print }' "${BASH_SOURCE[0]}"
}

while (($#)); do
    case "$1" in
        --libfprint-src) LIBFPRINT_SRC="${2:?falta DIR}"; shift 2 ;;
        --hyprlogin-src) HYPRLOGIN_SRC="${2:?falta DIR}"; shift 2 ;;
        --skip-libfprint) DO_LIBFPRINT=0; shift ;;
        --skip-hyprlogin) DO_HYPRLOGIN=0; shift ;;
        --no-apt) DO_APT=0; shift ;;
        -h|--help) usage; exit 0 ;;
        *) die "opción desconocida: $1 (usa --help)" ;;
    esac
done

[ "$(id -u)" -eq 0 ] || die "ejecútalo con root: sudo bash $0 (o pkexec bash $0)"

# Usuario real aunque el script se lance con sudo o pkexec; sirve para enrolar
# y para compilar hyprlogin como ese usuario (git rechaza repos de otro dueño).
TARGET_USER="${SUDO_USER:-}"
if [ -z "$TARGET_USER" ] && [ -n "${PKEXEC_UID:-}" ]; then
    TARGET_USER="$(getent passwd "$PKEXEC_UID" | cut -d: -f1)"
fi
if [ -z "$TARGET_USER" ]; then
    TARGET_USER="$(stat -c '%U' "$REPO" 2>/dev/null || true)"
fi
[ -n "$TARGET_USER" ] && id "$TARGET_USER" >/dev/null 2>&1 || TARGET_USER=root
TARGET_UID=$(id -u "$TARGET_USER" 2>/dev/null || true)

SUCCESS=0
cleanup() {
    if [ "$SUCCESS" -eq 1 ] && [ "${KEEP_BUILD:-0}" != "1" ]; then
        rm -rf "$BUILD"
    else
        printf '\nDirectorio de compilación conservado: %s\n' "$BUILD"
    fi
}
trap cleanup EXIT

mkdir -p "$BACKUP"

# ---------------------------------------------------------------------------
# Dependencias de compilación
# ---------------------------------------------------------------------------
say "Comprobando dependencias de compilación"
need=()
have_cmd() { command -v "$1" >/dev/null 2>&1; }
have_pc()  { pkg-config --exists "$1" 2>/dev/null; }

have_cmd gcc     || need+=(build-essential)
have_cmd g++     || need+=(build-essential)
have_cmd meson   || need+=(meson)
have_cmd ninja   || need+=(ninja-build)
have_cmd pkg-config || need+=(pkg-config)
have_cmd cmake   || need+=(cmake)
have_pc glib-2.0     || need+=(libglib2.0-dev)
have_pc gusb         || need+=(libgusb-dev)
have_pc libusb-1.0   || need+=(libusb-1.0-0-dev)
have_pc libudev      || need+=(libudev-dev)
have_pc gudev-1.0    || need+=(libgudev-1.0-dev)
have_pc openssl      || need+=(libssl-dev)
have_pc pixman-1     || need+=(libpixman-1-dev)
have_pc cairo        || need+=(libcairo2-dev)

# Hook del llavero (se instala más abajo; systemd-creds necesita +TPM2).
have_cmd python3       || need+=(python3)
have_cmd gdbus         || need+=(libglib2.0-bin)
have_cmd systemd-creds || need+=(systemd)
have_cmd runuser       || need+=(util-linux)
ls /usr/lib/*/security/pam_exec.so >/dev/null 2>&1 || need+=(libpam-modules)
ls /usr/lib/*/security/pam_gnome_keyring.so >/dev/null 2>&1 || need+=(libpam-gnome-keyring)
dpkg -s gnome-keyring >/dev/null 2>&1 || need+=(gnome-keyring)

if ((${#need[@]})); then
    if [ "$DO_APT" -eq 0 ]; then
        die "faltan dependencias: ${need[*]}; instálalas o quita --no-apt"
    fi
    info "Instalando: ${need[*]}"
    apt-get install -y "${need[@]}" || die "apt-get install falló; ejecuta 'sudo apt-get update' y reinténtalo"
else
    info "dependencias presentes"
fi

# ---------------------------------------------------------------------------
# libfprint egismoc
# ---------------------------------------------------------------------------
if [ "$DO_LIBFPRINT" -eq 1 ]; then
    say "Compilando libfprint (fork egismoc-sdcp)"
    [ -d "$LIBFPRINT_SRC/libfprint/drivers/egismoc" ] \
        || die "no encuentro el fork en $LIBFPRINT_SRC (usa --libfprint-src DIR)"
    grep -q 'egismoc_sdcp_force_reconnect' "$LIBFPRINT_SRC/libfprint/drivers/egismoc/egismoc.c" \
        || die "el checkout no contiene el fix SDCP (egismoc_sdcp_force_reconnect); actualiza el fork"

    LIBFPRINT_BUILD="$BUILD/libfprint"
    MESON_OPTS=(
        --prefix=/usr/local
        --libdir=lib/x86_64-linux-gnu
        --buildtype=release
        -Dintrospection=false
        -Ddoc=false
        -Dgtk-examples=false
        -Dinstalled-tests=false
        -Dudev_rules=disabled
        -Dudev_hwdb=disabled
    )

    rm -rf "$LIBFPRINT_BUILD"
    if ! meson setup "$LIBFPRINT_BUILD" "$LIBFPRINT_SRC" "${MESON_OPTS[@]}" -Ddrivers=default; then
        warn "el build completo falló; reintentando solo con el driver egismoc"
        rm -rf "$LIBFPRINT_BUILD"
        meson setup "$LIBFPRINT_BUILD" "$LIBFPRINT_SRC" "${MESON_OPTS[@]}" -Ddrivers=egismoc
    fi
    ninja -C "$LIBFPRINT_BUILD"

    LIB_SO="$LIBFPRINT_BUILD/libfprint/libfprint-2.so.2.0.0"
    [ -f "$LIB_SO" ] || die "no se generó $LIB_SO"
    # En builds optimizados el símbolo estático del fix puede quedar inlineado;
    # BN_bn2binpad sí queda como referencia y delata el fix de ancho de clave.
    if strings "$LIB_SO" | grep 'BN_bn2binpad' >/dev/null; then
        info "la librería incluye el fix de ancho de clave (BN_bn2binpad)"
    else
        warn "no veo BN_bn2binpad; el fix SDCP puede seguir presente (símbolo inlineado)"
    fi

    say "Retirando backups de libfprint que ldconfig podría cargar"
    # ldconfig ordena por la versión que sigue a ".so.": "2.0.0.bak-fork" es
    # mayor que "2.0.0", así que un backup en el mismo directorio gana y
    # fprintd acaba cargando la build vieja. Nunca dejarlos ahí.
    for dir in /usr/lib/x86_64-linux-gnu /lib/x86_64-linux-gnu \
               /usr/local/lib/x86_64-linux-gnu; do
        [ -d "$dir" ] || continue
        while IFS= read -r -d '' f; do
            mv -v "$f" "$BACKUP/"
        done < <(find "$dir" -maxdepth 1 -type f -name 'libfprint-2.so.*.bak*' -print0 2>/dev/null || true)
    done

    say "Instalando la librería en /usr/local"
    install -Dm755 "$LIB_SO" /usr/local/lib/x86_64-linux-gnu/libfprint-2.so.2.0.0
    ldconfig
    BUILT_SUM="$(sha256sum "$LIB_SO" | awk '{print $1}')"
    INST_SUM="$(sha256sum /usr/local/lib/x86_64-linux-gnu/libfprint-2.so.2.0.0 | awk '{print $1}')"
    [ "$BUILT_SUM" = "$INST_SUM" ] || die "la librería instalada no coincide con la compilada"
    info "sha256 instalado: $INST_SUM"

    LOADED="$(ldd /usr/libexec/fprintd 2>/dev/null | awk '/libfprint-2\.so\.2 =>/ {print $3; exit}')"
    case "$LOADED" in
        /usr/local/lib/*)
            info "fprintd carga: $LOADED" ;;
        "")
            warn "no pude resolver libfprint con ldd; revisa: ldd /usr/libexec/fprintd" ;;
        *)
            die "fprintd sigue cargando $LOADED; revisa /etc/ld.so.conf.d y 'ldconfig -p | grep fprint'" ;;
    esac
else
    say "libfprint: omitido (--skip-libfprint)"
fi

# ---------------------------------------------------------------------------
# fprintd: sin StartLimit, reinicio tras fallo
# ---------------------------------------------------------------------------
say "Configurando fprintd"
install -Dm644 "$REPO/etc/systemd/system/fprintd.service.d/10-43pr.conf" \
    /etc/systemd/system/fprintd.service.d/10-43pr.conf
systemctl daemon-reload
systemctl reset-failed fprintd >/dev/null 2>&1 || true
systemctl restart fprintd >/dev/null 2>&1 || warn "no pude reiniciar fprintd; revisa: systemctl status fprintd"
for _ in 1 2 3 4 5 6 7 8 9 10; do
    if busctl --system call net.reactivated.Fprint /net/reactivated/Fprint/Manager \
        net.reactivated.Fprint.Manager GetDefaultDevice >/dev/null 2>&1; then
        break
    fi
    sleep 0.5
done
info "$(systemctl show fprintd -p ActiveState,Result --value 2>/dev/null | paste -sd' ' -)"

# ---------------------------------------------------------------------------
# Hook del llavero: la huella no produce PAM_AUTHTOK y pam_gnome_keyring no
# puede abrir el llavero. El hook lo desbloquea con una contraseña sellada al
# TPM2; sin credencial simplemente no hace nada y queda el prompt normal.
# ---------------------------------------------------------------------------
say "Instalando hook del llavero de GNOME (TPM2)"
install -Dm755 "$REPO/scripts/fingerprint/keyring-unlock.sh" \
    /usr/local/libexec/43pr-keyring-unlock
install -Dm755 "$REPO/scripts/fingerprint/keyring-unlock.py" \
    /usr/local/libexec/43pr-keyring-unlock.py
install -Dm755 "$REPO/scripts/fingerprint/keyring-tpm.sh" \
    /usr/local/bin/43pr-keyring-tpm
if command -v systemd-creds >/dev/null 2>&1 && systemd-creds --version | grep -q '+TPM2'; then
    info "systemd-creds con soporte TPM2"
else
    warn "systemd-creds sin TPM2: el hook no podrá descifrar el llavero"
fi
if [ -c /dev/tpmrm0 ]; then
    info "TPM2 disponible en /dev/tpmrm0"
else
    warn "no hay /dev/tpmrm0: podrás instalar el hook, pero no enrolar el llavero"
fi
if dpkg -s gnome-keyring >/dev/null 2>&1; then
    info "gnome-keyring presente"
else
    warn "gnome-keyring no instalado: el hook no tiene llavero que abrir"
fi

# ---------------------------------------------------------------------------
# PAM del greeter
# ---------------------------------------------------------------------------
say "Instalando /etc/pam.d/greetd (huella + password)"
if [ -f /etc/pam.d/greetd ]; then
    cp -a /etc/pam.d/greetd "$BACKUP/greetd.pam"
    info "backup: $BACKUP/greetd.pam"
fi
install -Dm644 "$REPO/etc/pam.d/greetd" /etc/pam.d/greetd
grep -q 'pam_fprintd' /etc/pam.d/greetd || die "la PAM instalada no contiene pam_fprintd"
grep -q '43pr-keyring-unlock' /etc/pam.d/greetd \
    || warn "la PAM instalada no contiene el hook del llavero"

# ---------------------------------------------------------------------------
# udev: sensor siempre alimentado (evita reset -> re-enumeración a mitad de
# un enroll/verify cuando el dispositivo está en autosuspend)
# ---------------------------------------------------------------------------
say "Instalando regla udev del sensor"
install -Dm644 "$REPO/etc/udev/rules.d/71-43pr-fingerprint.rules" \
    /etc/udev/rules.d/71-43pr-fingerprint.rules
udevadm control --reload-rules || warn "udevadm control --reload-rules falló"
udevadm trigger --subsystem-match=usb --attr-match=idVendor=1c7a 2>/dev/null || true
for d in /sys/bus/usb/devices/*; do
    [ -f "$d/idVendor" ] || continue
    [ "$(cat "$d/idVendor" 2>/dev/null)" = "1c7a" ] || continue
    if [ -w "$d/power/control" ]; then
        echo on >"$d/power/control" || true
        info "$d/power/control = $(cat "$d/power/control" 2>/dev/null)"
    fi
done

# ---------------------------------------------------------------------------
# hyprlogin: ABI de hyprutils + parches de desbloqueo/INFO
# ---------------------------------------------------------------------------
# El Hyprland de trixie-backports puede enlazar una versión antigua de
# libhyprutils (p. ej. .12) mientras el libhyprutils-dev actual compila contra
# .13. Un hyprlogin compilado contra .13 muere al arrancar el greeter. El
# script scripts/greeter/build-hyprlogin12.sh detecta el ABI del compositor,
# compila contra él y aplica los parches. Si ya hay un binario parcheado que
# enlaza el mismo ABI, se conserva.
HYPR_SONAME="$(readelf -d /usr/bin/Hyprland 2>/dev/null | grep -o 'libhyprutils\.so\.[0-9]*' | head -n1 || true)"
if [ -x /usr/bin/hyprlogin ] && [ -n "$HYPR_SONAME" ]; then
    BIN_SONAME="$(readelf -d /usr/bin/hyprlogin 2>/dev/null | grep -o 'libhyprutils\.so\.[0-9]*' | head -n1 || true)"
    if strings /usr/bin/hyprlogin | grep 'Queuing unlock' >/dev/null \
        && strings /usr/bin/hyprlogin | grep 'response":null' >/dev/null \
        && [ "$BIN_SONAME" = "$HYPR_SONAME" ]; then
        say "hyprlogin ya está parcheado y enlaza $HYPR_SONAME; se conserva"
        DO_HYPRLOGIN=0
    fi
fi
if [ "$DO_HYPRLOGIN" -eq 1 ]; then
    say "Compilando/instalando hyprlogin con el ABI del compositor"
    bash "$REPO/scripts/greeter/build-hyprlogin12.sh" --src "$HYPRLOGIN_SRC" \
        || die "falló la compilación de hyprlogin"
else
    say "hyprlogin: se conserva el binario instalado o se omitió (--skip-hyprlogin)"
fi

# ---------------------------------------------------------------------------
# Resumen
# ---------------------------------------------------------------------------
SUCCESS=1
say "Listo"
info "usuario de la sesión: $TARGET_USER"
info "backup de ficheros previos: $BACKUP"
info "librería cargada por fprintd: ${LOADED:-<desconocida>}"
info "PAM greetd: $(grep -c 'pam_fprintd' /etc/pam.d/greetd) línea(s) pam_fprintd"
if [ -f "/var/lib/43pr/keyring/$TARGET_UID.cred" ]; then
    info "llavero: credencial TPM presente"
else
    info "llavero: sin credencial TPM (se pedirá la contraseña tras la huella)"
fi
if command -v hyprlogin >/dev/null 2>&1; then
    if strings /usr/bin/hyprlogin | grep 'Queuing unlock' >/dev/null; then
        info "hyprlogin: con parche de desbloqueo"
    else
        warn "hyprlogin: SIN parche de desbloqueo"
    fi
fi

echo
echo "SIGUIENTE PASO (como $TARGET_USER, sin sudo):"
echo "  fprintd-enroll -f right-index-finger   # ~20 toques en el sensor"
echo "  fprintd-list \"$TARGET_USER\""
echo "  fprintd-verify"
echo
echo "Llavero de GNOME tras la huella (desde una terminal de tu sesión):"
echo "  sudo 43pr-keyring-tpm enroll --user \"$TARGET_USER\""
echo "  sudo 43pr-keyring-tpm verify --user \"$TARGET_USER\""
echo "  (enroll pide la contraseña del llavero Login; mejor si es distinta de login/sudo)"
echo
echo "Después: bloquea con el lock de Quickshell (SUPER+SHIFT+Tab) y desbloquea con la huella."
echo "hyprlock queda solo como recuperación manual si el shell nuevo falla."
echo "El login por huella se aplica al siguiente cierre de sesión o reinicio."
