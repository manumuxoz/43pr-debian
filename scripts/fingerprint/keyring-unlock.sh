#!/bin/bash -p
# 43pr-debian: hook de sesión de greetd que desbloquea el llavero "login" de
# GNOME antes de que arranque Hyprland.
#
# El llavero se cifra con la contraseña del usuario. pam_gnome_keyring solo
# puede pasársela cuando el usuario la escribe (pam_unix); con huella no hay
# contraseña. Este helper la recupera de un credencial systemd sellado al TPM2
# y se la envía al daemon de gnome-keyring por su socket de control.
#
# Se instala en /usr/local/libexec/43pr-keyring-unlock y se invoca desde
# /etc/pam.d/greetd con:
#   -session optional pam_exec.so quiet type=open_session /usr/local/libexec/43pr-keyring-unlock
#
# Si el TPM no puede descifrar (Secure Boot/TPM cambiados, credencial borrada)
# o la contraseña ya no es válida, sale 0 y deja el prompt normal del llavero.
set -u -o pipefail

PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export PATH

# pam_exec pasa el entorno PAM al comando root. No necesitamos nada de él:
# limpiamos lo que el loader o bash podrían usar para cargar código ajeno.
unset BASH_ENV ENV CDPATH GLOBIGNORE LD_AUDIT LD_LIBRARY_PATH LD_PRELOAD

CRED_DIR=/var/lib/43pr/keyring
TOOL=/usr/local/libexec/43pr-keyring-unlock.py
TAG=43pr-keyring

log() {
    local level=$1
    shift
    /usr/bin/logger -t "$TAG" -p "user.$level" -- "$*" 2>/dev/null || true
}

# Solo la apertura de una sesión de usuario de greetd. El cierre de sesión y
# los servicios que no son greetd (sudo, login, sshd…) no deben pasar por aquí.
[ "${PAM_TYPE:-}" = "open_session" ] || exit 0
[ "${PAM_SERVICE:-}" = "greetd" ] || exit 0

user=${PAM_USER:-}
[ -n "$user" ] || exit 0
case "$user" in
    root|_greetd|greeter) exit 0 ;;
esac

# Un helper escribible por el usuario sería ejecución de código como root en
# cada login. Exigimos root como dueño y sin bits de escritura de grupo/otros.
root_owned() {
    local path=$1 mode
    [ -f "$path" ] && [ ! -L "$path" ] || return 1
    [ "$(/usr/bin/stat -c '%U' "$path" 2>/dev/null)" = "root" ] || return 1
    mode=$(/usr/bin/stat -c '%a' "$path" 2>/dev/null) || return 1
    (( (8#$mode & 8#022) == 0 )) || return 1
    return 0
}

root_owned "$0" || {
    log warning "helper no root-only: $0"
    exit 0
}
root_owned "$TOOL" || {
    log warning "herramienta no root-only: $TOOL"
    exit 0
}

uid=$(/usr/bin/id -u "$user" 2>/dev/null) || exit 0
home=$(/usr/bin/getent passwd "$user" 2>/dev/null | /usr/bin/cut -d: -f6)
[ -n "$home" ] || exit 0

cred="$CRED_DIR/$uid.cred"
[ -f "$cred" ] && [ ! -L "$cred" ] || exit 0
[ "$(/usr/bin/stat -c '%U' "$cred" 2>/dev/null)" = "root" ] || {
    log warning "credencial no root: $cred"
    exit 0
}
mode=$(/usr/bin/stat -c '%a' "$cred" 2>/dev/null) || exit 0
(( (8#$mode & 8#077) == 0 )) || {
    log warning "credencial accesible por grupo/otros: $cred"
    exit 0
}

# El hook solo tiene sentido como root y con TPM/systemd-creds/gdbus.
[ "$(/usr/bin/id -u)" -eq 0 ] || exit 0
[ -c /dev/tpmrm0 ] || exit 0
[ -x /usr/bin/systemd-creds ] || {
    log warning "systemd-creds no disponible; se deja el prompt normal"
    exit 0
}
[ -x /usr/bin/gdbus ] && [ -x /usr/bin/timeout ] || {
    log warning "faltan gdbus/timeout; se deja el prompt normal"
    exit 0
}

[ "$(/usr/bin/stat -c '%U:%G %a' "$CRED_DIR" 2>/dev/null)" = "root:root 700" ] || {
    log warning "directorio de credenciales no root:root 700: $CRED_DIR"
    exit 0
}

runtime="/run/user/$uid"
bus="$runtime/bus"
control="$runtime/keyring/control"

gdbus_as_user() {
    /usr/sbin/runuser -u "$user" -- /usr/bin/env -i \
        HOME="$home" USER="$user" LOGNAME="$user" \
        XDG_RUNTIME_DIR="$runtime" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=$bus" \
        "$@"
}

# Si el login fue con contraseña, pam_gnome_keyring ya lo abrió: no hace falta
# descifrar el TPM. Se comprueba antes de esperar el socket.
if [ -S "$bus" ] && [ -x /usr/bin/gdbus ] && [ -x /usr/bin/timeout ]; then
    state=$(gdbus_as_user /usr/bin/timeout 2 /usr/bin/gdbus call --session \
        --dest org.freedesktop.secrets \
        --object-path /org/freedesktop/secrets/collection/login \
        --method org.freedesktop.DBus.Properties.Get \
        org.freedesktop.Secret.Collection Locked 2>/dev/null || true)
    case "$state" in
        *"false"*) exit 0 ;;
    esac
fi

# Espera corta al bus de sesión. Después inicializa el daemon con --start:
# si ya hay uno (systemd o el --login de PAM), lo engancha a la sesión; si no,
# arranca uno. Es lo mismo que hace el escritorio, pero antes de que el
# usuario pueda pedir un secreto.
i=0
while [ "$i" -lt 15 ] && [ ! -S "$bus" ]; do
    /usr/bin/sleep 0.2
    i=$((i + 1))
done
if [ ! -S "$bus" ]; then
    log warning "sin bus de sesión para $user; se deja el prompt normal"
    exit 0
fi
if [ -x /usr/bin/gnome-keyring-daemon ]; then
    /usr/sbin/runuser -u "$user" -- /usr/bin/env -i \
        HOME="$home" USER="$user" LOGNAME="$user" \
        XDG_RUNTIME_DIR="$runtime" \
        DBUS_SESSION_BUS_ADDRESS="unix:path=$bus" \
        /usr/bin/timeout 5 /usr/bin/gnome-keyring-daemon --start \
        --components=secrets --control-directory="$runtime/keyring" \
        >/dev/null 2>&1 || true
fi
i=0
while [ "$i" -lt 10 ] && [ ! -S "$control" ]; do
    /usr/bin/sleep 0.2
    i=$((i + 1))
done
if [ ! -S "$control" ]; then
    log warning "sin socket de gnome-keyring para $user; se deja el prompt normal"
    exit 0
fi

# Tras inicializar el daemon, repite la comprobación: en un login con
# contraseña, pam_gnome_keyring puede haberlo abierto mientras esperábamos.
state=$(gdbus_as_user /usr/bin/timeout 2 /usr/bin/gdbus call --session \
    --dest org.freedesktop.secrets \
    --object-path /org/freedesktop/secrets/collection/login \
    --method org.freedesktop.DBus.Properties.Get \
    org.freedesktop.Secret.Collection Locked 2>/dev/null || true)
case "$state" in
    *"false"*) exit 0 ;;
esac

# No enviamos nada si no existe la colección login: gkd_login_unlock() crea
# un llavero nuevo si no lo encuentra, y no queremos crearlo con una
# contraseña equivocada. Con D-Bus caído preferimos el prompt normal.
login_alias=""
for _ in 1 2 3 4 5; do
    login_alias=$(gdbus_as_user /usr/bin/timeout 2 /usr/bin/gdbus call --session \
        --dest org.freedesktop.secrets \
        --object-path /org/freedesktop/secrets \
        --method org.freedesktop.Secret.Service.ReadAlias login 2>/dev/null || true)
    case "$login_alias" in
        *"objectpath '/'"*)
            log warning "no existe el llavero login de $user; se deja el prompt normal"
            exit 0 ;;
        *"objectpath '"*)
            break ;;
    esac
    /usr/bin/sleep 0.2
done
case "$login_alias" in
    *"objectpath '"*) : ;;
    *)
        log warning "no pude consultar el llavero de $user; se deja el prompt normal"
        exit 0 ;;
esac

# Descifra primero a una variable de vida corta; así un fallo del TPM no
# lanza un UNLOCK con contraseña vacía (que podría crear un llavero vacío).
if ! secret=$(/usr/bin/timeout 5 /usr/bin/systemd-creds decrypt \
    --name="43pr-keyring-$uid" --newline=no "$cred" - 2>/dev/null); then
    log warning "el TPM no descifró el credencial de $user; prompt normal"
    exit 0
fi
if [ -z "$secret" ]; then
    log warning "el TPM devolvió una contraseña vacía para $user; prompt normal"
    unset secret
    exit 0
fi

if err=$(
    {
        printf '%s' "$secret" |
            /usr/sbin/runuser -u "$user" -- /usr/bin/env -i \
                HOME="$home" USER="$user" LOGNAME="$user" \
                XDG_RUNTIME_DIR="$runtime" \
                GNOME_KEYRING_CONTROL="$runtime/keyring" \
                /usr/bin/timeout 6 /usr/bin/python3 -I "$TOOL" --attempts 2
    } 2>&1
); then
    log info "llavero desbloqueado para $user"
else
    log warning "no pude desbloquear el llavero de $user: ${err:-sin detalle}"
fi
unset secret

exit 0
