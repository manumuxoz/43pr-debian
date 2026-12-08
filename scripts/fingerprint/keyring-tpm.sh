#!/bin/bash -p
# 43pr-debian: sella en el TPM2 la contraseña del llavero "login" de GNOME y
# gestiona el hook que lo desbloquea tras el login por huella.
#
# La huella solo devuelve "coincide/no coincide": PAM no recibe la contraseña
# y pam_gnome_keyring no puede abrir el llavero. Este script cifra esa
# contraseña con systemd-creds y la deja en /var/lib/43pr/keyring/<uid>.cred
# (root:root 0600). El hook /usr/local/libexec/43pr-keyring-unlock la descifra
# en la sesión de greetd y la envía al daemon de gnome-keyring antes de que
# arranque Hyprland.
#
# Uso:
#   sudo 43pr-keyring-tpm enroll [--user USUARIO] [--pcrs 7]
#   sudo 43pr-keyring-tpm verify [--user USUARIO]
#   sudo 43pr-keyring-tpm status [--user USUARIO]
#   sudo 43pr-keyring-tpm remove [--user USUARIO]
#   sudo 43pr-keyring-tpm doctor [--user USUARIO]
#
# Después de cambiar la contraseña de login o la del llavero, vuelve a ejecutar
# `enroll` (o `verify` para comprobar el secreto guardado).
#
# Requisitos: TPM 2.0 (/dev/tpmrm0), Secure Boot estable, systemd con TPM2,
# gnome-keyring y el hook instalado por scripts/fingerprint/instalar.sh.
set -Eeuo pipefail

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
unset BASH_ENV ENV CDPATH GLOBIGNORE LD_AUDIT LD_LIBRARY_PATH LD_PRELOAD
set +x

CRED_DIR=/var/lib/43pr/keyring
INSTALLED_TOOL=/usr/local/libexec/43pr-keyring-unlock.py
HELPER=/usr/local/libexec/43pr-keyring-unlock
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TARGET_USER=""
PCRS=7

say()  { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
    awk 'NR == 1 { next } /^set -Eeuo pipefail/ { exit } { sub(/^# ?/, ""); print }' "${BASH_SOURCE[0]}"
}

action=""
while (($#)); do
    case "$1" in
        enroll|verify|status|remove|doctor)
            [ -z "$action" ] || die "sobra el comando '$1'"
            action=$1
            shift ;;
        --user)  TARGET_USER="${2:?falta USUARIO}"; shift 2 ;;
        --pcrs)  PCRS="${2:?falta lista de PCRs}"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) die "opción desconocida: $1 (usa --help)" ;;
    esac
done

[ -n "$action" ] || { usage; exit 1; }

[[ "$PCRS" =~ ^[0-9]+(\+[0-9]+)*$ ]] || die "PCRs inválidos: $PCRS"

[ "$(id -u)" -eq 0 ] || die "ejecútalo con root: sudo $0 $action"

if [ -z "$TARGET_USER" ]; then
    if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != root ]; then
        TARGET_USER=$SUDO_USER
    elif [ -n "${PKEXEC_UID:-}" ]; then
        TARGET_USER=$(getent passwd "$PKEXEC_UID" | cut -d: -f1)
    fi
fi
[ -n "$TARGET_USER" ] || die "indica el usuario: --user USUARIO (o ejecútalo con sudo desde tu usuario)"
[ "$TARGET_USER" != root ] || die "root no usa el llavero de usuario"
id "$TARGET_USER" >/dev/null 2>&1 || die "usuario desconocido: $TARGET_USER"

TARGET_UID=$(id -u "$TARGET_USER")
TARGET_HOME=$(getent passwd "$TARGET_USER" | cut -d: -f6)
RUNTIME="/run/user/$TARGET_UID"
CRED="$CRED_DIR/$TARGET_UID.cred"
CRED_NAME="43pr-keyring-$TARGET_UID"

# Usa la herramienta instalada; si aún no está, la del checkout (el instalador
# la copia a /usr/local/libexec).
if [ -x "$INSTALLED_TOOL" ]; then
    TOOL=$INSTALLED_TOOL
elif [ -x "$SCRIPT_DIR/keyring-unlock.py" ]; then
    TOOL="$SCRIPT_DIR/keyring-unlock.py"
else
    die "no encuentro keyring-unlock.py; ejecuta antes scripts/fingerprint/instalar.sh"
fi

run_as_user() {
    /usr/sbin/runuser -u "$TARGET_USER" -- /usr/bin/env -i \
        HOME="$TARGET_HOME" USER="$TARGET_USER" LOGNAME="$TARGET_USER" \
        XDG_RUNTIME_DIR="$RUNTIME" \
        GNOME_KEYRING_CONTROL="$RUNTIME/keyring" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=$RUNTIME/bus" \
        "$@"
}

check_tpm() {
    [ -c /dev/tpmrm0 ] || die "no existe /dev/tpmrm0 (¿TPM 2.0 desactivado en la BIOS?)"
    command -v systemd-creds >/dev/null 2>&1 || die "falta systemd-creds"
    systemd-creds --version 2>/dev/null | grep -q '+TPM2' \
        || die "systemd no se compiló con soporte TPM2"
}

check_secure_boot() {
    if [ -d /sys/firmware/efi ]; then
        if command -v mokutil >/dev/null 2>&1; then
            local sb
            sb=$(mokutil --sb-state 2>/dev/null || true)
            [ -n "$sb" ] && info "$sb"
        fi
    else
        warn "arranque BIOS/legacy: PCR 7 no representa Secure Boot; el sellado seguirá funcionando, pero cambiará si lo activas"
    fi
    info "sellado a PCR: $PCRS (por defecto 7, estado de Secure Boot)"
}

keyring_locked() {
    local out
    [ -S "$RUNTIME/bus" ] || return 2
    out=$(run_as_user /usr/bin/timeout 2 /usr/bin/gdbus call --session \
        --dest org.freedesktop.secrets \
        --object-path /org/freedesktop/secrets/collection/login \
        --method org.freedesktop.DBus.Properties.Get \
        org.freedesktop.Secret.Collection Locked 2>/dev/null) || return 2
    case "$out" in
        *"true"*)  return 0 ;;
        *"false"*) return 1 ;;
        *)         return 2 ;;
    esac
}

start_keyring() {
    [ -S "$RUNTIME/bus" ] || return 0
    [ -x /usr/bin/gnome-keyring-daemon ] || return 0
    run_as_user /usr/bin/timeout 5 /usr/bin/gnome-keyring-daemon --start \
        --components=secrets --control-directory="$RUNTIME/keyring" \
        >/dev/null 2>&1 || true
}

login_collection() {
    local out
    [ -S "$RUNTIME/bus" ] || return 2
    out=$(run_as_user /usr/bin/timeout 2 /usr/bin/gdbus call --session \
        --dest org.freedesktop.secrets \
        --object-path /org/freedesktop/secrets \
        --method org.freedesktop.Secret.Service.ReadAlias login 2>/dev/null) || return 2
    case "$out" in
        *"objectpath '/'"*)  return 1 ;;
        *"objectpath '"*)    return 0 ;;
        *)                   return 2 ;;
    esac
}

prompt_password() {
    local var=$1 prompt=$2 value=""
    [ -r /dev/tty ] || die "necesito una terminal interactiva para pedir la contraseña"
    printf '%s' "$prompt" >/dev/tty
    IFS= read -rsp '' value </dev/tty || die "no pude leer la contraseña"
    printf '\n' >/dev/tty
    printf -v "$var" '%s' "$value"
}

verify_password() {
    local password=$1
    [ -S "$RUNTIME/keyring/control" ] || return 2
    printf '%s' "$password" |
        run_as_user /usr/bin/timeout 8 /usr/bin/python3 -I "$TOOL" --attempts 1
}

enroll() {
    say "Comprobando TPM2"
    check_tpm
    check_secure_boot
    [ -x /usr/bin/python3 ] || die "falta python3"
    [ -x /usr/sbin/runuser ] || die "falta runuser (util-linux)"
    if [ ! -x "$HELPER" ]; then
        warn "el hook $HELPER no está instalado; ejecuta scripts/fingerprint/instalar.sh"
    fi
    if ! grep -q '43pr-keyring-unlock' /etc/pam.d/greetd 2>/dev/null; then
        warn "falta la línea del hook en /etc/pam.d/greetd; ejecuta scripts/fingerprint/instalar.sh"
    fi

    warn "recomendado: usa una contraseña de llavero distinta de la de login/sudo"
    local password password2 hash_in hash_out tmp login_rc out
    prompt_password password "Contraseña del llavero Login de $TARGET_USER: "
    [ -n "$password" ] || die "la contraseña no puede estar vacía"
    prompt_password password2 "Repite la contraseña: "
    [ "$password" = "$password2" ] || die "las contraseñas no coinciden"
    unset password2

    # Si hay sesión gráfica, comprobamos de verdad que la contraseña abre el
    # llavero. El control UNLOCK no lo bloquea si ya estaba abierto.
    if [ -S "$RUNTIME/keyring/control" ]; then
        start_keyring
        if login_collection; then
            login_rc=0
        else
            login_rc=$?
        fi
        if [ "$login_rc" -eq 1 ]; then
            die "no existe el llavero Login de $TARGET_USER. Créalo en Contraseñas y claves (Seahorse), desbloquéalo con la contraseña que quieras usar y repite"
        elif [ "$login_rc" -eq 2 ]; then
            warn "no pude comprobar/consultar el llavero; se sellará sin verificar la contraseña"
        elif out=$(verify_password "$password" 2>&1); then
            info "contraseña verificada contra el llavero"
        else
            case "$out" in
                *"rechazada"*)
                    die "esa contraseña no desbloquea el llavero; no se ha guardado nada. Desbloquéalo con la correcta y repite" ;;
                *)
                    die "no pude verificar la contraseña contra el llavero: ${out:-sin detalle}" ;;
            esac
        fi
    else
        warn "sin sesión gráfica para $TARGET_USER; no puedo verificar la contraseña ahora"
    fi

    [ ! -L "$CRED_DIR" ] || die "$CRED_DIR es un symlink; no lo uso"
    install -d -m 700 "$CRED_DIR"
    chown root:root "$CRED_DIR"
    chmod 700 "$CRED_DIR"
    tmp=$(mktemp "$CRED_DIR/.tmp.XXXXXX")
    TMP_CRED=$tmp
    # shellcheck disable=SC2064
    trap 'rm -f "${TMP_CRED:-}"; unset password 2>/dev/null || true' EXIT

    say "Sellando la contraseña en el TPM2"
    if ! printf '%s' "$password" |
        timeout 30 systemd-creds encrypt --name="$CRED_NAME" --with-key=tpm2 \
            --tpm2-pcrs="$PCRS" - "$tmp"; then
        die "systemd-creds no pudo sellar el secreto (revisa TPM/Secure Boot)"
    fi
    [ -s "$tmp" ] || die "systemd-creds generó un credencial vacío"

    hash_in=$(printf '%s' "$password" | sha256sum | cut -d' ' -f1)
    if ! hash_out=$(timeout 10 systemd-creds decrypt --name="$CRED_NAME" \
        --newline=no "$tmp" - 2>/dev/null | sha256sum | cut -d' ' -f1); then
        die "no pude descifrar el credencial recién creado"
    fi
    [ "$hash_in" = "$hash_out" ] || die "la verificación de ida y vuelta del TPM no coincide"

    chown root:root "$tmp"
    chmod 600 "$tmp"
    mv -f "$tmp" "$CRED"
    trap - EXIT
    unset password

    say "Listo"
    info "credencial: $CRED (root:root 0600)"
    info "el hook lo usará en el próximo login con huella"
    info "si cambias la contraseña de login o del llavero: sudo $0 enroll --user $TARGET_USER"
}

verify_saved() {
    check_tpm
    [ -f "$CRED" ] || die "no hay credencial para $TARGET_USER; ejecuta: sudo $0 enroll --user $TARGET_USER"
    [ -S "$RUNTIME/keyring/control" ] || die "no hay socket de gnome-keyring; inicia sesión gráfica como $TARGET_USER"
    start_keyring
    local login_rc
    if login_collection; then
        login_rc=0
    else
        login_rc=$?
    fi
    case "$login_rc" in
        0) : ;;
        1) die "no existe el llavero Login de $TARGET_USER" ;;
        *) die "no puedo consultar el bus/llavero de $TARGET_USER; inicia sesión gráfica" ;;
    esac
    say "Verificando el secreto guardado contra el llavero"
    if timeout 10 systemd-creds decrypt --name="$CRED_NAME" --newline=no "$CRED" - 2>/dev/null |
        run_as_user /usr/bin/timeout 8 /usr/bin/python3 -I "$TOOL" --attempts 1; then
        info "OK: el TPM descifra y el llavero acepta la contraseña"
    else
        die "el secreto guardado ya no desbloquea el llavero (¿contraseña o PCR cambiados?). Vuelve a ejecutar enroll"
    fi
}

status() {
    say "Llavero de $TARGET_USER (uid $TARGET_UID)"
    info "credencial: $CRED"
    if [ -f "$CRED" ]; then
        info "permisos: $(stat -c '%U:%G %a' "$CRED" 2>/dev/null)"
        if timeout 10 systemd-creds decrypt --name="$CRED_NAME" \
            --newline=no "$CRED" - >/dev/null 2>&1; then
            info "TPM: descifra correctamente (usa 'verify' para probar el llavero)"
        else
            warn "TPM: NO puede descifrar (¿Secure Boot/TPM cambiados?)"
        fi
    else
        warn "no existe; el llavero pedirá la contraseña tras la huella"
    fi
    if [ -x "$HELPER" ]; then info "hook: $HELPER"; else warn "hook no instalado"; fi
    if grep -q '43pr-keyring-unlock' /etc/pam.d/greetd 2>/dev/null; then
        info "PAM greetd: hook presente"
    else
        warn "PAM greetd: falta el hook"
    fi
    local lock_rc
    if keyring_locked; then
        lock_rc=0
    else
        lock_rc=$?
    fi
    case "$lock_rc" in
        0) warn "llavero: bloqueado ahora mismo" ;;
        1) info "llavero: desbloqueado ahora mismo" ;;
        *) warn "llavero: no pude consultar el estado (¿sin sesión gráfica?)" ;;
    esac
}

remove_cred() {
    if [ -f "$CRED" ]; then
        rm -f "$CRED"
        say "Credencial eliminada: $CRED"
        info "el hook seguirá instalado pero no hará nada; el llavero volverá a pedir la contraseña tras la huella"
    else
        info "no había credencial para $TARGET_USER"
    fi
}

doctor() {
    say "TPM2"
    if [ -c /dev/tpmrm0 ]; then info "/dev/tpmrm0 presente"; else warn "falta /dev/tpmrm0"; fi
    if command -v systemd-creds >/dev/null 2>&1; then
        info "systemd-creds $(systemd-creds --version | head -n1)"
        systemd-creds --version | grep -q '+TPM2' && info "soporte TPM2 sí" || warn "systemd sin TPM2"
    else
        warn "systemd-creds no instalado"
    fi
    check_secure_boot
    if ls /usr/lib/*/security/pam_gnome_keyring.so >/dev/null 2>&1; then
        info "pam_gnome_keyring.so presente"
    else
        warn "falta libpam-gnome-keyring (pam_gnome_keyring.so)"
    fi
    if ls /usr/lib/*/security/pam_exec.so >/dev/null 2>&1; then
        info "pam_exec.so presente"
    else
        warn "falta libpam-modules (pam_exec.so)"
    fi
    if [ -x /usr/local/libexec/43pr-keyring-unlock.py ]; then
        info "herramienta Python del hook presente"
    else
        warn "falta /usr/local/libexec/43pr-keyring-unlock.py"
    fi
    say "Prueba de sellado TPM2"
    if [ -c /dev/tpmrm0 ] && command -v systemd-creds >/dev/null 2>&1; then
        local probe
        probe=$(mktemp)
        if printf '43pr-preflight' |
            timeout 30 systemd-creds encrypt --name=43pr-preflight \
                --with-key=tpm2 --tpm2-pcrs="$PCRS" - "$probe" 2>/dev/null &&
            [ "$(timeout 10 systemd-creds decrypt --name=43pr-preflight \
                --newline=no "$probe" - 2>/dev/null)" = "43pr-preflight" ]; then
            info "OK: systemd-creds sella y descifra con el TPM"
        else
            warn "falló el sellado/descifrado TPM; enroll no funcionará"
        fi
        rm -f "$probe"
    else
        warn "no puedo probar el TPM (falta /dev/tpmrm0 o systemd-creds)"
    fi
    status
    if command -v journalctl >/dev/null 2>&1; then
        say "Últimos mensajes del hook"
        journalctl -t 43pr-keyring -b -n 10 --no-pager 2>/dev/null || true
    fi
}

case "$action" in
    enroll)  enroll ;;
    verify)  verify_saved ;;
    status)  status ;;
    remove)  remove_cred ;;
    doctor)  doctor ;;
esac
