# Fingerprint (EgisTec 1c7a:0584 / 1c7a:0587 / 1c7a:05a5) on Debian 13

The ASUS Zenbook UX3402VA uses an **EgisTec/LighTuning match-on-chip** reader.
On this unit it enumerates as `1c7a:0587` (`ETU905A88-E`); `1c7a:0584` is the
same family and `1c7a:05a5` is the 15-stage variant. Stock libfprint has no
driver for them. This setup uses the community fork
[TenSeventy7/libfprint-egismoc-sdcp](https://github.com/TenSeventy7/libfprint-egismoc-sdcp)
(LGPL-2.1), which adds the `egismoc` driver and the SDCP protocol.

Three independent layers must all be right:

1. **libfprint** must load the fork (not a stale backup or the Debian package)
   and the fork must carry the SDCP reconnect and reliability fixes.
2. **fprintd** must have an enrolled finger for your user
   (`/var/lib/fprint/<user>/egismoc/<serial>/`).
3. **The consumers** must use the right path: the active Quickshell lock runs
   password auth through `/etc/pam.d/login` and fingerprint through a separate,
   user-owned PAM service
   (`~/.config/quickshell/pam/43pr-lock-fingerprint`), both as your user. The
   greetd greeter cannot claim your fprintd device (it runs as `_greetd`), so
   it uses `pam_fprintd` in greetd's root PAM stack. `hyprlock` remains
   installed only for manual recovery and talks to fprintd natively.

Separate from those three: after a successful fingerprint login, the **GNOME
Keyring** can still ask for the account password because PAM never received
one. That is expected and not a libfprint failure; see
[El llavero de GNOME tras la huella](#el-llavero-de-gnome-tras-la-huella-tpm2).

## What "it turns itself off" actually is

Each of these produces the same user-visible symptom ("Fingerprint auth
disabled", the sensor stops answering, or login falls back to the password):

### 1. `ldconfig` loads a backup library

`ldconfig` parses the version after `.so.` when it builds the `libfprint-2.so.2`
symlink. A backup named `libfprint-2.so.2.0.0.bak-fork` parses as version
`2.0.0.bak-fork`, which sorts **higher** than `2.0.0`. It therefore wins the
symlink and fprintd loads the old build even though the fixed library is
installed. Never leave `libfprint-2.so.*.bak*` in `/usr/lib`,
`/usr/local/lib`, `/usr/local/lib/x86_64-linux-gnu` or any `ld.so.conf`
directory. The installer moves them to `/var/backups/43pr-fingerprint/`.

Check what fprintd really maps:

```bash
ldd /usr/libexec/fprintd | grep libfprint
readlink -f /usr/local/lib/x86_64-linux-gnu/libfprint-2.so.2
grep libfprint /proc/$(pidof fprintd)/maps
```

### 2. No enrolled finger for your user

`fprintd-list "$USER"` must show the finger. If it says *no fingers enrolled*,
the Quickshell lock's fingerprint PAM session fails and the lock shows
"Fingerprint did not match" or "Fingerprint reader unavailable" while still
accepting the password; the fork's own tests can recognize the finger because
they enroll/verify directly, bypassing fprintd's per-user storage.

Enroll **as your user, never with sudo**:

```bash
fprintd-enroll -f right-index-finger    # ~20 touches on this press sensor
fprintd-list "$USER"
fprintd-verify
```

### 3. The greeter cannot use the target user's fprintd device

hyprlogin runs as `_greetd`. fprintd's `Claim("")` means *the caller's uid*, and
claiming another user requires the polkit action
`net.reactivated.fprint.device.setusername` (`auth_admin_keep`, i.e. root). A
greeter-side fingerprint would verify `_greetd`, not the login user — and the greeter
deciding "authenticated" would also be the wrong trust boundary.

Boot login therefore goes through `pam_fprintd` **inside greetd's root PAM
stack**. That PAM module emits a `PAM_TEXT_INFO` ("Place your finger..."), which
greetd forwards as an `info` auth message; hyprlogin 0.3.0 acknowledges it and
continues. If the greeter ignores it, the PAM conversation blocks indefinitely,
not just for the fingerprint timeout.

### 4. `[success=end]` is not valid PAM syntax

`end` is a **pam-auth-update macro** that only exists in
`/usr/share/pam-configs/*`, where the tool rewrites it to a jump count. In
`/etc/pam.d/*` libpam 1.7 only accepts `ignore, ok, done, bad, die, reset`;
`success=end` makes it log `expecting jump number` and mark every control on
that line `bad`. A later `pam_unix` success can then return `PAM_PERM_DENIED`,
i.e. **the correct password is rejected**. The correct native form is
`sufficient` (equivalent to `success=done new_authtok_reqd=done
default=ignore`). This repository previously shipped `success=end`; it has been
fixed.

### 5. The greeter binary lacks the unlock-race fix

With fingerprint, `pam_fprintd` returns almost immediately. If the greeter
receives the successful auth before the compositor's `ext-session-lock`
`locked` event, `hyprlock::unlock()` runs with `m_bLocked == false`, the request
is dropped, and the greeter hangs after a successful scan. The local patch
`patches/hyprlogin-0.3.0-unlock-race.patch` queues the unlock until the lock is
active. The installed binary must contain it:

```bash
strings /usr/bin/hyprlogin | grep "Queuing unlock"
```

### 6. The fork's own reliability gaps

The local fork checkout (`../libfprint-sdcp`) additionally carries these fixes,
all of which matter for "always works":

- **Fresh SDCP `Connect` for every enroll/identify** (`e2d0f09`). These readers
  drop the secure session on every USB reset (each `open()`, suspend/resume and
  fprintd restart). libfprint caches the claim on disk for 24 h and would skip
  `Connect`; the device then rejects `Identify` with
  `SDCP AuthorizedIdentity verification failed` → `verify-unknown-error`.
- **Thermal timer** (`temp_hot_seconds = -1`). Setting `0` does not disable the
  guard: libfprint substitutes `DEFAULT_TEMP_HOT_SECONDS` (180 s), so a lock
  screen left open for three minutes logs *"Device disabled to prevent
  overheating"* and the sensor stops until the device is reopened. Other
  match-on-chip drivers (elanmoc, goodixmoc, synaptics, …) already use `-1`.
- **EC key width** (`BN_bn2binpad`). A random P-256 scalar has a leading zero
  byte about 1 time in 256; `BN_bn2bin()` then produced fewer than 32 bytes and
  the `g_assert(private_key_len == 32)` aborted fprintd. The SDCP reconnect fix
  regenerates keys on every action, so this matters.
- **Task SSM cleanup**. A cancelled verify used to leave `task_ssm` set; the
  next open hit `g_assert(self->task_ssm == NULL)` and the whole daemon
  aborted. The wait-finger error now fails the parent SSM, and `open()` discards
  a leftover SSM instead of asserting.
- **Periodic identify re-arm**. The sensor resets itself after ~15 s armed if
  nobody touches it, which made `verify` fail (and re-enumerate the USB device)
  when the user came back to a lock screen after a while. In identify/verify
  mode the wait-finger loop now resets the sensor and re-arms it every 15 s
  (with a 1.2 s cool-down) instead of failing; enrollment keeps the short 10 s
  window because the user is touching continuously.
- **Response length checks** before `memcmp`/suffix reads, so a short/corrupt
  USB reply cannot read out of bounds.

These overlap with the fork's open PRs
[#17](https://github.com/TenSeventy7/libfprint-egismoc-sdcp/pull/17),
[#19](https://github.com/TenSeventy7/libfprint-egismoc-sdcp/pull/19),
[#20](https://github.com/TenSeventy7/libfprint-egismoc-sdcp/pull/20) and
[#21](https://github.com/TenSeventy7/libfprint-egismoc-sdcp/pull/21), which are
not merged upstream. The local checkout is the source of truth; the old
`patches/libfprint-egismoc-sdcp-add-egismoc.patch` is obsolete (the OpenSSL
mapping is already in `meson.build`).
`patches/libfprint-egismoc-sdcp-local-fixes.patch` is the complete diff of the
local checkout against the fork's upstream `master` (reconnect + all the fixes
above), so a fresh clone can be reproduced with `git apply`.

### 7. USB reset vs autosuspend during enrollment

`egismoc_open()` calls `g_usb_device_reset()`. If the reader is
runtime-suspended, that reset can turn into a full **USB disconnect and
re-enumeration**; fprintd then reports `This device has been removed from the
system` / `device was disconnected` in the middle of an enroll. Keep the reader
powered:

```udev
# /etc/udev/rules.d/71-43pr-fingerprint.rules
ACTION=="add|change", SUBSYSTEM=="usb", ATTR{idVendor}=="1c7a", ATTR{idProduct}=="0587", ATTR{power/control}="on"
```

The installer installs the rule for `0584`, `0587` and `05a5`. If an enroll
still fails with `enroll-disconnected`, wait a few seconds (the device
re-enumerates), check `dmesg | tail`, and retry; the fprintd storage is only
written at `enroll-completed`, so a failed attempt leaves no partial finger.

## Install (recommended)

```bash
sudo bash scripts/fingerprint/instalar.sh
# or from the graphical session:
pkexec bash scripts/fingerprint/instalar.sh
```

Options: `--libfprint-src DIR`, `--hyprlogin-src DIR`, `--skip-libfprint`,
`--skip-hyprlogin`, `--no-apt`.

It:

- installs missing build dependencies (`libgudev-1.0-dev`, OpenSSL, meson,
  ninja, …);
- builds the fork with the default drivers and installs **only the shared
  library** to `/usr/local/lib/x86_64-linux-gnu/`, so `apt upgrade` of
  `libfprint-2-2` keeps owning `/usr/lib/x86_64-linux-gnu/` and cannot replace
  the fork;
- moves any `libfprint-2.so.*.bak*` out of the library directories;
- runs `ldconfig`, restarts fprintd and verifies with `ldd` that fprintd maps
  `/usr/local/...`;
- installs the fprintd drop-in (no systemd start-rate-limit, restart on crash);
- installs the udev rule that keeps the sensor powered;
- installs `/etc/pam.d/greetd` (fingerprint first, `pam_nologin` preserved)
  and the GNOME Keyring TPM2 hook (no credential until you run
  `43pr-keyring-tpm enroll`);
- builds or preserves hyprlogin with the correct hyprutils ABI
  (`scripts/greeter/build-hyprlogin12.sh` on trixie-backports);
- prints the enrollment command.

Then enroll as your user:

```bash
fprintd-enroll -f right-index-finger
fprintd-list "$USER"
fprintd-verify
```

## Verify the whole chain

```bash
# what fprintd loads, and the fork's fixes
ldd /usr/libexec/fprintd | grep libfprint
readlink -f /usr/local/lib/x86_64-linux-gnu/libfprint-2.so.2
strings /usr/local/lib/x86_64-linux-gnu/libfprint-2.so.2.0.0 | grep BN_bn2binpad

# greeter + PAM
strings /usr/bin/hyprlogin | grep "Queuing unlock"
grep -n 'pam_fprintd\|pam_nologin' /etc/pam.d/greetd
grep -n '43pr-keyring-unlock' /etc/pam.d/greetd

# llavero TPM (status no pide contraseña; verify sí prueba el secreto)
sudo 43pr-keyring-tpm status --user "$USER"
sudo 43pr-keyring-tpm verify --user "$USER"

# whole diagnostic (read-only, no root)
bash scripts/fingerprint/doctor.sh
```

Functional acceptance test:

1. `fprintd-verify` twice in a row. Both must match.
2. `sudo systemctl restart fprintd`, then `fprintd-verify` again. It must match
   (the daemon reloads the cached SDCP claim; the reconnect fix is what makes
   this work).
3. Suspend/resume, then verify again.
4. Lock with the Quickshell lock (`SUPER+SHIFT+Tab`), unlock with the
   fingerprint, then unlock once with the password to confirm both PAM paths.
5. Log out and use the sensor at the greeter.
6. Within that fingerprint session, open an app that reads a saved secret
   (NetworkManager/nm-applet, Nextcloud…): the GNOME Keyring prompt must not
   appear. If it does, check `sudo journalctl -t 43pr-keyring -b` and
   `sudo 43pr-keyring-tpm verify`.

## Manual install (without the script)

```bash
sudo apt install build-essential meson ninja-build libssl-dev libglib2.0-dev \
  libgudev-1.0-dev libusb-1.0-0-dev libpixman-1-dev libcairo2-dev \
  libgirepository1.0-dev libudev-dev

cd ../libfprint-sdcp
meson setup builddir --prefix=/usr/local --libdir=lib/x86_64-linux-gnu \
  --buildtype=release -Dintrospection=false -Ddoc=false \
  -Dgtk-examples=false -Dinstalled-tests=false \
  -Dudev_rules=disabled -Dudev_hwdb=disabled
ninja -C builddir
sudo install -Dm755 builddir/libfprint/libfprint-2.so.2.0.0 \
  /usr/local/lib/x86_64-linux-gnu/libfprint-2.so.2.0.0
sudo find /usr/lib/x86_64-linux-gnu /usr/local/lib/x86_64-linux-gnu \
  -maxdepth 1 -type f -name 'libfprint-2.so.*.bak*' \
  -exec mv -v {} /var/backups/ \;
sudo ldconfig
sudo systemctl restart fprintd
ldd /usr/libexec/fprintd | grep libfprint
```

To use a private prefix instead of `/usr/local`, install to `/opt/...` and add a
fprintd drop-in with `Environment=LD_LIBRARY_PATH=/opt/.../lib`; `/usr/local`
already comes before `/usr/lib` in Debian's `ld.so.conf`, so no drop-in is
needed there.

## Screen lock (Quickshell) and fingerprint

The active lock is Quickshell's `ext-session-lock` (`Lock.qml`), not hyprlock.
`SUPER+SHIFT+Tab` runs `qs ipc call lock lock`. It authenticates with two
independent PAM conversations:

- **Password** — `/etc/pam.d/login` (`pamConfig: "login"`), so it does not
  depend on hyprlock being installed or on `/etc/pam.d/hyprlock`.
- **Fingerprint** — a separate `PamContext` with `configDirectory:
  ~/.config/quickshell/pam` and `config: 43pr-lock-fingerprint`, running as
  your user with `user` set to the active account. Fingerprint is only offered
  for the current user; switching to another account in the lock disables it.

The service ships with the Quickshell config
(`config/quickshell/pam/43pr-lock-fingerprint` →
`~/.config/quickshell/pam/43pr-lock-fingerprint`) and contains only:

```ini
#%PAM-1.0
auth       required                    pam_fprintd.so max-tries=1 timeout=15
```

- **No password module.** The password is a separate PAM conversation because
  PAM stacks are serialized and `pam_fprintd`'s info messages must not be
  answered by the password field.
- **One touch per attempt.** `max-tries=1` makes the lock start a fresh PAM
  session for each touch; it re-arms after 1.2 s, enough for this press-type
  sensor to see the finger lift. `timeout=15` leaves time to reach the sensor
  without holding the claim indefinitely.
- **Retries.** A no-match retries after 1.2 s. A PAM/reader error backs off
  exponentially from 3 s to 60 s and shows "Fingerprint reader unavailable";
  if the reader does not answer within 5 s the attempt is aborted. Clicking
  the fingerprint status line pauses or retries manually.
- **Missing file.** The lock shows "Fingerprint service not installed" and
  still accepts the password.

The file lives under your home, so no root or `/etc/pam.d` edit is needed. Do
not copy it into `/etc/pam.d`, and do not add `pam_fprintd` to
`/etc/pam.d/login`: the lock expects the fingerprint module only in this
separate service.

`qs log` shows the shell's PAM messages if the lock cannot reach fprintd. Since
this is an `ext-session-lock`, a shell crash leaves the session locked; keep a
TTY ready (`Ctrl+Alt+F2`…) as the recovery path.

### hyprlock (manual recovery only)

`hyprlock` is still installed and `config/hypr/hyprlock.conf` keeps its native
fingerprint backend, but the active session does not bind or autostart it. Run
`hyprlock` from a terminal or TTY only if the Quickshell lock is broken; in
normal use `SUPER+SHIFT+Tab` always starts the Quickshell lock.

`config/hypr/hyprlock.conf` enables:

```ini
auth {
    fingerprint {
        enabled = true
        ready_message = Toca el sensor de huella
        present_message = Leyendo huella...
        retry_delay = 750
    }
}
```

Do **not** add `pam_fprintd` to `/etc/pam.d/hyprlock` as well: hyprlock
already claims the device over D-Bus and the PAM module would start a second,
competing verification. `/etc/pam.d/hyprlock` stays `@include common-auth`.

Known upstream limitations in **hyprlock 0.9.6** (the version in
trixie-backports), relevant only when it is used for manual recovery:

- After a successful fingerprint unlock, the parallel PAM thread logs
  `ERR auth: Authentication failed for hyprlock`. Harmless unless
  `pam_faillock` is enabled (it is not by default on Debian).
- The old instance may keep the fprintd claim for ~2–3 s after the match. A new
  lock within that window gets `net.reactivated.Fprint.Error.AlreadyInUse`;
  0.9.6 does not retry `Claim`, so fingerprint is dead for that lock session.
  Wait a few seconds after unlocking before locking again.
- The full fix is upstream PR
  [#1106](https://github.com/hyprwm/hyprlock/pull/1106) (claim retry + ordered
  teardown), merged after 0.9.7 and not packaged in Debian yet. 0.9.7 still has
  the race; backports only ships 0.9.6.

If the sensor stops after suspend/resume in a recovery lock, unlock with the
password and lock again (or restart fprintd). These are hyprlock/claim issues,
not the SDCP session.

## Greetd PAM stack (Quickshell greeter and hyprlogin fallback)

Since 2026-12-15 the default greetd greeter is the Quickshell lock wrapper in
`config/43pr-greeter/`, which authenticates through `greetd-ipc.py`; it uses the
same `/etc/pam.d/greetd` stack described here. The hyprlogin-specific notes
below apply to the "Login clásico" fallback and to manual recovery.

`etc/pam.d/greetd` (installed by the script):

```
#%PAM-1.0
auth        requisite       pam_nologin.so
auth        sufficient      pam_fprintd.so max-tries=1 timeout=10
@include login

-auth        optional        pam_gnome_keyring.so
-auth        optional        pam_kwallet5.so

-session     optional        pam_gnome_keyring.so auto_start
-session     optional        pam_kwallet5.so auto_start
-session     optional        pam_exec.so quiet type=open_session /usr/bin/timeout -k 2 10 /usr/local/libexec/43pr-keyring-unlock
```

- `pam_nologin` stays first so a fingerprint cannot bypass `/etc/nologin`.
- `sufficient` ends the stack on a match (PAM-native; never write
  `success=end` in `/etc/pam.d`).
- On no match/timeout/no enrolled prints it falls through to `@include login`
  (password). `max-tries` and `timeout` are tunable; a longer timeout delays the
  password prompt by the same amount.
- Fingerprint success skips `pam_unix`, so the GNOME Keyring/KWallet is not
  unlocked by the password. This is a known PAM limitation; the repo solves it
  for GNOME Keyring with the TPM2 hook described below.
- Keeping `/etc/pam.d/greetd` modified makes dpkg prompt on a `greetd` package
  upgrade; choose "keep current". The original is backed up in
  `/var/backups/43pr-fingerprint/<stamp>/greetd.pam`.

Set the real user in `/etc/hyprlogin/hyprlogin.conf` so the PAM conversation
(and therefore `pam_fprintd`) starts at boot without typing the username:

```ini
sessions {
    default_user = <usuario>
    default_session = hyprland.desktop
}
```

The greeter then shows "Place your finger..." and waits up to `timeout`. If you
type the password during that window, hyprlogin queues it and sends it when
`pam_unix` asks; pressing Enter does not shortcut the scan. The local hyprlogin
fork also answers PAM `info` messages with `response:null` (greetd's protocol);
an empty string makes greetd return `PAM_CONV_ERR` to the module.

## El llavero de GNOME tras la huella (TPM2)

Síntoma: entras con la huella y, al poco de aparecer Hyprland, la primera
aplicación que pide un secreto (Wi-Fi, Nextcloud, un navegador…) abre el
diálogo **"Desbloquear el llavero de inicio de sesión"**. Con contraseña no
aparece.

Causa: `pam_fprintd` autentica, pero no produce `PAM_AUTHTOK`.
`pam_gnome_keyring` solo puede abrir `login.keyring` con la contraseña; una
huella es un sí/no y no se puede convertir en la clave del llavero. No es un
fallo de libfprint ni de fprintd: pasa en cualquier distro y con cualquier
método sin contraseña (huella, cara, FIDO2, autologin).

La solución del repo tiene dos piezas:

1. `43pr-keyring-tpm enroll` sella la contraseña del llavero con
   `systemd-creds --with-key=tpm2 --tpm2-pcrs=7` en
   `/var/lib/43pr/keyring/<uid>.cred` (`root:root 0600`). El secreto no se
   guarda en claro; solo el TPM del equipo con el mismo estado de Secure Boot
   puede descifrarlo.
2. `/usr/local/libexec/43pr-keyring-unlock`, invocado desde
   `/etc/pam.d/greetd` con
   `pam_exec ... type=open_session /usr/bin/timeout -k 2 10 ...`, descifra el
   credencial y envía la contraseña al socket de control de gnome-keyring
   **como el usuario**. Corre después de `pam_gnome_keyring.so auto_start` y
   antes de que se ejecute Hyprland, así que cuando las aplicaciones piden
   secretos el llavero ya está abierto. El hook llama a
   `gnome-keyring-daemon --start` para enganchar el daemon que activa systemd
   (`gnome-keyring-daemon.socket`) o PAM.

Si el TPM no descifra (Secure Boot/TPM cambiados, credencial borrada) o la
contraseña del llavero ya no es válida, el hook registra el fallo, sale sin
bloquear la sesión y deja el prompt normal del llavero. Tiene timeouts propios
(5 s para el TPM, 6 s para el cliente) y la línea PAM lo envuelve en
`timeout -k 2 10`; el peor caso añade unos segundos, no cuelga el login.

Instalación (el hook se instala con el resto de la pila; el sellado se hace
aparte porque pide la contraseña):

```bash
sudo bash scripts/fingerprint/instalar.sh
# desde una terminal de tu sesión Hyprland, para que el llavero sea accesible:
sudo 43pr-keyring-tpm enroll --user "$USER"
sudo 43pr-keyring-tpm verify --user "$USER"
```

`enroll` pide dos veces la contraseña que abre el llavero **Login**; si hay
sesión gráfica, la verifica contra el llavero antes de guardar nada, y la
sella. Si no hay sesión, avisa y sella sin verificar (por eso conviene
ejecutarlo desde Hyprland). `verify` descifra el credencial guardado y
comprueba que el llavero lo acepta, sin volver a escribir la contraseña. Si no
existe el llavero Login, `enroll` no lo crea:
créalo primero en **Contraseñas y claves** (Seahorse) y desbloquéalo. Si no
sabes cuál es su contraseña, cámbiala ahí mismo y usa la nueva.

**Recomendado:** pon al llavero una contraseña **distinta** de la de login y
de `sudo` antes de ejecutar `enroll`. Así, si alguien con tu misma cuenta
captura el secreto del socket del llavero, no obtiene tu contraseña de
`sudo`/login. El hook funciona igual con una contraseña distinta (también en
el login con contraseña: `pam_gnome_keyring` falla y el hook abre el llavero
con la del TPM).

Comprobaciones:

```bash
sudo 43pr-keyring-tpm status --user "$USER"
sudo journalctl -t 43pr-keyring -b --no-pager
sudo 43pr-keyring-tpm doctor --user "$USER"
```

`scripts/fingerprint/doctor.sh` comprueba hook, PAM y TPM, pero no puede leer
el credencial como usuario normal; para eso está `43pr-keyring-tpm status`.

### Seguridad y limitaciones

- **PCR 7 es el estado de Secure Boot.** Actualizar el kernel no cambia el
  sellado; cambiar Secure Boot, la BIOS o las claves sí. En ese caso `enroll`
  otra vez (el prompt normal sigue funcionando mientras tanto).
- El secreto está cifrado en disco, pero **root puede descifrarlo**: el hook
  corre como root y el TPM no distingue "root legítimo" de "root atacante".
  Protege sobre todo ante un disco robado sin el TPM; si se roban el portátil
  entero, un sistema firmado con Secure Boot podría desellar. Si tu raíz no
  está cifrada, para esa amenaza hace falta cifrado de disco.
- El hook entrega la contraseña al daemon de **tu usuario**. Comprueba que el
  peer sea `systemd --user` (socket activation) o `gnome-keyring-daemon`, y
  oculta su stdin con `PR_SET_DUMPABLE=0`, pero si alguien ejecuta código como
  tu usuario y controla ese socket, puede intentar capturarla. Por eso lo
  importante es la contraseña distinta de login/sudo del apartado anterior; el
  TPM no puede proteger contra un usuario local comprometido.
- El daemon de gnome-keyring lo suele activar `gnome-keyring-daemon.socket`
  (systemd --user). El hook hace `--start` para inicializarlo; si no hay bus o
  socket, no envía nada y deja el prompt normal. No se enmascaran las unidades
  de systemd.
- `pam_exec` hereda el entorno PAM. El hook arranca con `bash -p`, limpia
  `BASH_ENV`/`LD_*` y usa rutas absolutas, pero `LD_PRELOAD` lo procesaría el
  loader antes de la primera línea del script. No añadas `user_readenv=1` a la
  PAM del greeter ni permitas que el entorno del greeter venga del usuario.
- Si cambias la contraseña de login **o** la del llavero, el secreto guardado
  queda obsoleto: `verify` fallará y volverá el prompt. Ejecuta `enroll` de
  nuevo.
- El hook solo se ejecuta en la sesión de `greetd`. En TTY, SSH o `sudo` el
  llavero no se desbloquea con TPM; sigue pidiendo la contraseña.
- Solo cubre GNOME Keyring. KWallet tiene el mismo problema y necesitaría su
  propio mecanismo.
- Si no quieres TPM: poner contraseña vacía al llavero evita el prompt, pero
  los secretos quedan sin cifrar en disco. En una raíz sin LUKS no es
  recomendable.

Revertir solo el llavero:

```bash
sudo 43pr-keyring-tpm remove --user "$USER"
sudo rm -f /usr/local/libexec/43pr-keyring-unlock \
             /usr/local/libexec/43pr-keyring-unlock.py \
             /usr/local/bin/43pr-keyring-tpm
# restaura /etc/pam.d/greetd desde /var/backups/43pr-fingerprint/<stamp>/
```

## Troubleshooting

```bash
fprintd-list "$USER"
fprintd-verify
sudo journalctl -u fprintd -b --no-pager
qs log -t 80
bash scripts/fingerprint/doctor.sh
```

| Symptom | Cause / fix |
|---|---|
| `verify-unknown-error`, `SDCP AuthorizedIdentity verification failed` | Old library loaded (check `ldd`/`readlink`) or fork without the reconnect fix. |
| `Fingerprint did not match` / `Fingerprint reader unavailable` on the Quickshell lock | No enrolled finger, a failed `pam_fprintd` session, or the reader is still claimed. Enroll/retry; the password still works. |
| `Fingerprint service not installed` on the Quickshell lock | `~/.config/quickshell/pam/43pr-lock-fingerprint` is missing; reinstall the Quickshell config. |
| `This device has been removed from the system` during enroll | USB reset/re-enumeration. Keep `power/control=on` (udev rule), wait, retry. |
| `Device disabled to prevent overheating` | `temp_hot_seconds` bug; the local fork sets `-1`. |
| `fprintd.service: Start request repeated too quickly` | `sudo systemctl reset-failed fprintd`; the drop-in removes the start limit. |
| Greeter rejects the correct password | Check for `success=end` in `/etc/pam.d/greetd` (invalid) or a bad `sessions:default_user`. |
| Greeter hangs after a successful scan | hyprlogin without the unlock-race patch; rebuild with `scripts/fingerprint/instalar.sh`. |
| `Device was already claimed` | Another client (Quickshell lock, hyprlock recovery, sudo, greeter) holds the claim. Close it, wait, or `sudo systemctl restart fprintd`. |
| Fingerprint dead after suspend | The Quickshell lock re-arms after each attempt; if it stays dead, restart fprintd or unlock with the password and re-lock. hyprlock 0.9.6 (manual recovery only) does not re-claim around suspend. |
| Tras entrar con huella, el llavero de GNOME pide la contraseña | PAM no recibe contraseña con la huella. Comprueba `sudo 43pr-keyring-tpm status`; si falta el credencial, `sudo 43pr-keyring-tpm enroll`; si cambió Secure Boot o la contraseña, vuelve a enrolar. Mira `sudo journalctl -t 43pr-keyring -b`. |

Do not run `fprintd` manually with `-t` while debugging the system daemon: the
manual daemon uses `/tmp/.libfprint` for the SDCP claim, so it silently
invalidates the system daemon's cached claim. Delete both
`/var/lib/fprint/egismoc/*/sdcp-claim` and `/tmp/.libfprint/egismoc/*/sdcp-claim`
before going back to the system service.

## Revert

```bash
sudo 43pr-keyring-tpm remove --user <usuario> 2>/dev/null || true
sudo rm -f /usr/local/libexec/43pr-keyring-unlock \
             /usr/local/libexec/43pr-keyring-unlock.py \
             /usr/local/bin/43pr-keyring-tpm
sudo rm -f /usr/local/lib/x86_64-linux-gnu/libfprint-2.so.2*
sudo ldconfig
sudo rm -f /etc/systemd/system/fprintd.service.d/10-43pr.conf
sudo rm -f /etc/udev/rules.d/71-43pr-fingerprint.rules
sudo udevadm control --reload-rules
sudo cp /var/backups/43pr-fingerprint/<stamp>/greetd.pam /etc/pam.d/greetd
sudo systemctl daemon-reload
sudo systemctl restart fprintd
```

Reinstalling `libfprint-2-2` (`sudo apt install --reinstall libfprint-2-2`)
restores the Debian library at `/usr/lib/x86_64-linux-gnu/`. The fork's backup
files are in `/var/backups/43pr-fingerprint/`.
