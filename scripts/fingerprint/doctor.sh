#!/usr/bin/env bash
# 43pr-debian: diagnóstico de solo lectura de la pila de huella dactilar.
#
# Uso: bash scripts/fingerprint/doctor.sh
# No modifica nada. Sale 1 si encuentra un fallo.
#
# Distingue los cuatro motivos habituales de que la huella "se desactive":
#   1. ldconfig carga un libfprint-2.so.*.bak* viejo en vez del fork;
#   2. la librería cargada no tiene el fix SDCP;
#   3. fprintd no tiene ninguna huella enrolada para tu usuario;
#   4. el greeter no tiene pam_fprintd o hyprlogin no lleva el parche.
set -u

okc=0 warnc=0 failc=0
if [[ -t 1 ]]; then
    B=$'\033[1m'; G=$'\033[1;32m'; Y=$'\033[1;33m'
    R=$'\033[1;31m'; N=$'\033[0m'
else
    B=''; G=''; Y=''; R=''; N=''
fi
section() { printf '\n%s== %s ==%s\n' "$B" "$*" "$N"; }
pass()    { printf '  %sOK%s   %s\n' "$G" "$N" "$*"; okc=$((okc + 1)); }
warn()    { printf '  %sWARN%s %s\n' "$Y" "$N" "$*"; warnc=$((warnc + 1)); }
fail()    { printf '  %sFAIL%s %s\n' "$R" "$N" "$*"; failc=$((failc + 1)); }

if [ "$(id -u)" -eq 0 ]; then
    warn "ejecútalo como tu usuario, no con sudo: las huellas son por usuario"
fi

section "Dispositivo USB"
if lsusb -d 1c7a: 2>/dev/null | grep -q .; then
    pass "detectado: $(lsusb -d 1c7a: | sed 's/^.*ID /ID /')"
else
    fail "no aparece ningún 1c7a:xxxx (¿sensor desconectado o en suspensión?)"
fi

section "fprintd"
if ! command -v fprintd-list >/dev/null 2>&1; then
    fail "fprintd-list no instalado (sudo apt install fprintd libpam-fprintd)"
else
    pass "fprintd-list disponible"
fi
if systemctl is-failed fprintd >/dev/null 2>&1; then
    fail "fprintd en estado failed; ejecuta: sudo systemctl reset-failed fprintd"
else
    pass "fprintd no está en estado failed ($(systemctl show fprintd -p ActiveState,Result --value 2>/dev/null | paste -sd' ' -))"
fi
if [ -f /etc/systemd/system/fprintd.service.d/10-43pr.conf ]; then
    pass "drop-in de 43pr instalado (sin StartLimit, reinicio tras fallo)"
else
    warn "falta el drop-in de fprintd; ejecuta scripts/fingerprint/instalar.sh"
fi

section "libfprint cargada por fprintd"
if [ ! -x /usr/libexec/fprintd ]; then
    fail "no existe /usr/libexec/fprintd"
else
    loaded="$(ldd /usr/libexec/fprintd 2>/dev/null | awk '/libfprint-2\.so\.2 =>/ {print $3; exit}')"
    if [ -z "$loaded" ]; then
        fail "no pude resolver libfprint-2.so.2 con ldd"
    else
        case "$loaded" in
            *'.bak'*)
                fail "fprintd carga un backup: $loaded"
                printf '       ldconfig ordena "2.0.0.bak-fork" por encima de "2.0.0".\n'
                printf '       Solución: scripts/fingerprint/instalar.sh (mueve los .bak y reinstala en /usr/local).\n' ;;
            /usr/local/lib/*)
                pass "fprintd carga el fork de /usr/local: $loaded" ;;
            *)
                warn "fprintd carga $loaded (no es /usr/local; comprueba que tenga el fix SDCP)" ;;
        esac
        if [ -f "$loaded" ] && strings "$loaded" 2>/dev/null | grep -q 'BN_bn2binpad'; then
            pass "la librería cargada incluye el fix de ancho de clave y el reconnect SDCP"
        elif [ -f "$loaded" ] && strings "$loaded" 2>/dev/null | grep -q 'egismoc_sdcp_force_reconnect'; then
            pass "la librería cargada contiene el fix SDCP (build con símbolos)"
            warn "no veo BN_bn2binpad: falta el fix de ancho de clave (1/256 abortos al regenerar claves)"
        elif [[ "$loaded" == /usr/local/* ]]; then
            warn "build optimizado de /usr/local: no puedo confirmar los fixes por símbolos; usa la prueba funcional"
        else
            fail "la librería cargada NO muestra los fixes SDCP; la huella fallará tras un reset/suspensión"
        fi
    fi
fi
stale="$(find /usr/lib/x86_64-linux-gnu /lib/x86_64-linux-gnu /usr/local/lib/x86_64-linux-gnu \
    -maxdepth 1 -type f -name 'libfprint-2.so.*.bak*' -print0 2>/dev/null \
    | xargs -0 -r -n1 readlink -f 2>/dev/null | sort -u || true)"
if [ -n "$stale" ]; then
    fail "hay backups de libfprint en un directorio de librerías:"
    printf '       %s\n' $stale
    printf '       Muévelos fuera (scripts/fingerprint/instalar.sh lo hace).\n'
else
    pass "sin libfprint-2.so.*.bak* en los directorios de librerías"
fi

section "Huellas enroladas"
if command -v fprintd-list >/dev/null 2>&1; then
    out="$(fprintd-list "$USER" 2>&1 || true)"
    if grep -q 'no fingers enrolled' <<<"$out"; then
        warn "no hay huellas para $USER; enrola con: fprintd-enroll -f right-index-finger"
    elif grep -q 'Failed to discover' <<<"$out"; then
        fail "fprintd no puede leer su almacén: $out"
    else
        pass "huellas de $USER:"
        printf '%s\n' "$out" | sed 's/^/       /'
    fi
fi

section "Login (greetd + hyprlogin)"
if grep -q 'pam_fprintd' /etc/pam.d/greetd 2>/dev/null; then
    pass "/etc/pam.d/greetd incluye pam_fprintd"
else
    warn "login por huella desactivado: /etc/pam.d/greetd no tiene pam_fprintd"
fi
if [ -x /usr/bin/hyprlogin ]; then
    if strings /usr/bin/hyprlogin 2>/dev/null | grep -q 'Queuing unlock'; then
        pass "hyprlogin incluye el parche de carrera de desbloqueo"
    else
        fail "hyprlogin NO incluye el parche; la huella puede autenticar y dejar el greeter colgado"
        printf '       Recompílalo con: scripts/greeter/build-hyprlogin12.sh\n'
    fi
    if strings /usr/bin/hyprlogin 2>/dev/null | grep -q 'response":null'; then
        pass "hyprlogin responde null a los mensajes INFO de PAM"
    else
        warn "hyprlogin no responde null a INFO (pam_fprintd lo ignora, pero es incorrecto)"
    fi
    if command -v readelf >/dev/null 2>&1 && [ -x /usr/bin/Hyprland ]; then
        HYPR_SONAME="$(readelf -d /usr/bin/Hyprland 2>/dev/null | grep -o 'libhyprutils\.so\.[0-9]*' | head -n1 || true)"
        BIN_SONAME="$(readelf -d /usr/bin/hyprlogin 2>/dev/null | grep -o 'libhyprutils\.so\.[0-9]*' | head -n1 || true)"
        if [ -n "$HYPR_SONAME" ] && [ "$HYPR_SONAME" = "$BIN_SONAME" ]; then
            pass "hyprlogin enlaza $BIN_SONAME, el mismo ABI que Hyprland"
        else
            fail "hyprlogin enlaza '${BIN_SONAME:-?}' pero Hyprland usa '${HYPR_SONAME:-?}'; el greeter puede morir al arrancar"
            printf '       Recompílalo con: scripts/greeter/build-hyprlogin12.sh\n'
        fi
    fi
else
    warn "hyprlogin no está instalado; login por huella no aplicable"
fi

section "Lock de Quickshell (huella)"
pam_qs="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/pam/43pr-lock-fingerprint"
if [ -f "$pam_qs" ]; then
    pass "servicio PAM de Quickshell: $pam_qs"
    if grep -q 'pam_fprintd' "$pam_qs"; then
        pass "el servicio usa pam_fprintd"
    else
        fail "el servicio no contiene pam_fprintd"
    fi
else
    warn "falta $pam_qs; el lock de Quickshell no ofrecerá huella"
fi
if command -v qs >/dev/null 2>&1; then
    if qs ipc show 2>/dev/null | grep -q '^target lock'; then
        pass "IPC lock disponible en Quickshell"
    else
        warn "Quickshell no expone el target lock (¿shell legacy?)"
    fi
fi

section "hyprlock (recuperación manual)"
if command -v hyprlock >/dev/null 2>&1; then
    pass "hyprlock: $(hyprlock --version 2>/dev/null | head -n1)"
    conf="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/hyprlock.conf"
    if [ -f "$conf" ] && grep -A4 'fingerprint[[:space:]]*{' "$conf" | grep -q 'enabled[[:space:]]*=[[:space:]]*true'; then
        pass "auth:fingerprint:enabled = true en $conf"
    else
        warn "no veo auth:fingerprint:enabled = true en $conf"
    fi
    if grep -q 'pam_fprintd' /etc/pam.d/hyprlock 2>/dev/null; then
        fail "/etc/pam.d/hyprlock tiene pam_fprintd; hyprlock ya usa fprintd nativamente (doble verificación)"
    else
        pass "/etc/pam.d/hyprlock no duplica la verificación"
    fi
else
    warn "hyprlock no instalado"
fi

section "Llavero de GNOME tras la huella"
helper=/usr/local/libexec/43pr-keyring-unlock
if [ -x "$helper" ]; then
    howner="$(stat -c '%U' "$helper" 2>/dev/null || true)"
    hmode="$(stat -c '%a' "$helper" 2>/dev/null || true)"
    if [ "$howner" = "root" ] && [ -n "$hmode" ] && (( (8#$hmode & 8#022) == 0 )); then
        pass "hook instalado y root-only: $helper"
    else
        fail "hook no es root-only: $helper"
    fi
else
    warn "falta el hook $helper; ejecuta scripts/fingerprint/instalar.sh"
fi
if grep -q '43pr-keyring-unlock' /etc/pam.d/greetd 2>/dev/null; then
    pass "/etc/pam.d/greetd llama al hook del llavero"
else
    warn "el hook no está en /etc/pam.d/greetd; ejecuta scripts/fingerprint/instalar.sh"
fi
if ls /usr/lib/*/security/pam_gnome_keyring.so >/dev/null 2>&1; then
    pass "pam_gnome_keyring.so presente"
else
    fail "falta libpam-gnome-keyring (pam_gnome_keyring.so)"
fi
if ls /usr/lib/*/security/pam_exec.so >/dev/null 2>&1; then
    pass "pam_exec.so presente"
else
    fail "falta libpam-modules (pam_exec.so)"
fi
tool=/usr/local/libexec/43pr-keyring-unlock.py
if [ -x "$tool" ]; then
    towner="$(stat -c '%U' "$tool" 2>/dev/null || true)"
    tmode="$(stat -c '%a' "$tool" 2>/dev/null || true)"
    if [ "$towner" = "root" ] && [ -n "$tmode" ] && (( (8#$tmode & 8#022) == 0 )); then
        pass "herramienta Python del hook presente y root-only"
    else
        fail "herramienta Python no root-only: $tool"
    fi
else
    warn "falta /usr/local/libexec/43pr-keyring-unlock.py; ejecuta scripts/fingerprint/instalar.sh"
fi
if [ -c /dev/tpmrm0 ]; then
    pass "TPM2 presente (/dev/tpmrm0)"
else
    warn "no hay /dev/tpmrm0; el llavero no se podrá desbloquear con TPM"
fi
if command -v systemd-creds >/dev/null 2>&1 && systemd-creds --version 2>/dev/null | grep -q '+TPM2'; then
    pass "systemd-creds con soporte TPM2"
else
    warn "systemd-creds sin TPM2"
fi
if command -v 43pr-keyring-tpm >/dev/null 2>&1; then
    pass "43pr-keyring-tpm instalado (sudo 43pr-keyring-tpm status)"
else
    warn "43pr-keyring-tpm no instalado; no podrás enrolar el llavero desde el comando"
fi
if command -v gdbus >/dev/null 2>&1; then
    locked="$(timeout 2 gdbus call --session --dest org.freedesktop.secrets \
        --object-path /org/freedesktop/secrets/collection/login \
        --method org.freedesktop.DBus.Properties.Get \
        org.freedesktop.Secret.Collection Locked 2>/dev/null || true)"
    case "$locked" in
        *"true"*)  warn "el llavero login está bloqueado ahora; tras un login con huella revisa: sudo journalctl -t 43pr-keyring -b" ;;
        *"false"*) pass "el llavero login está desbloqueado" ;;
        *)         warn "no pude consultar el estado del llavero (¿sesión gráfica?)" ;;
    esac
else
    warn "gdbus no disponible; no puedo consultar el estado del llavero"
fi

section "Autosuspend del sensor"
if grep -q '1C7Ap0587\|1C7Ap0584' /usr/lib/udev/hwdb.d/*.hwdb 2>/dev/null; then
    pass "el sensor está en la lista de autosuspend de libfprint/udev"
else
    warn "el sensor no aparece en el hwdb de autosuspend"
fi
if [ -f /etc/udev/rules.d/71-43pr-fingerprint.rules ]; then
    pass "regla udev de 43pr instalada (sensor siempre alimentado)"
else
    warn "falta /etc/udev/rules.d/71-43pr-fingerprint.rules; el reset puede desconectar el sensor"
fi
for d in /sys/bus/usb/devices/*; do
    [ -f "$d/idVendor" ] || continue
    [ "$(cat "$d/idVendor" 2>/dev/null)" = "1c7a" ] || continue
    ctl="$(cat "$d/power/control" 2>/dev/null || true)"
    if [ "$ctl" = on ]; then
        pass "$d: power/control=on"
    else
        warn "$d: power/control=$ctl (se esperaba on)"
    fi
done

printf '\nResultado: %d OK, %d avisos, %d fallos\n' "$okc" "$warnc" "$failc"
[ "$failc" -eq 0 ]
