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
3. **The consumers** must use the right path: hyprlock talks to fprintd
   natively as your user; the greetd greeter cannot (it runs as `_greetd`), so
   it uses `pam_fprintd` in greetd's root PAM stack.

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
hyprlock's `VerifyStart` fails and it reports "Fingerprint auth disabled", even
though the fork's own tests can recognize the finger (they enroll/verify
directly, bypassing fprintd's per-user storage).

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
greeter-side fingerprint would verify `_greetd`, not `manu` — and the greeter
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
- installs `/etc/pam.d/greetd` (fingerprint first, `pam_nologin` preserved);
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

# whole diagnostic (read-only, no root)
bash scripts/fingerprint/doctor.sh
```

Functional acceptance test:

1. `fprintd-verify` twice in a row. Both must match.
2. `sudo systemctl restart fprintd`, then `fprintd-verify` again. It must match
   (the daemon reloads the cached SDCP claim; the reconnect fix is what makes
   this work).
3. Suspend/resume, then verify again.
4. Lock with `hyprlock` (`SUPER+SHIFT+Tab`), unlock with the fingerprint.
5. Log out and use the sensor at the greeter.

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

## hyprlock (screen unlock)

`config/hypr/hyprlock.conf` enables the native backend:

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

Do **not** add `pam_fprintd` to `/etc/pam.d/hyprlock` as well: hyprlock already
claims the device over D-Bus and the PAM module would start a second, competing
verification. `/etc/pam.d/hyprlock` stays `@include common-auth`.

Known upstream limitations in **hyprlock 0.9.6** (the version in
trixie-backports):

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

If the sensor stops after suspend/resume, unlock with the password and lock
again (or restart fprintd). These are hyprlock/claim issues, not the SDCP
session.

## Greetd / hyprlogin (boot login)

`etc/pam.d/greetd` (installed by the script):

```
#%PAM-1.0
auth        requisite       pam_nologin.so
auth        sufficient      pam_fprintd.so max-tries=1 timeout=10
@include login
...
```

- `pam_nologin` stays first so a fingerprint cannot bypass `/etc/nologin`.
- `sufficient` ends the stack on a match (PAM-native; never write
  `success=end` in `/etc/pam.d`).
- On no match/timeout/no enrolled prints it falls through to `@include login`
  (password). `max-tries` and `timeout` are tunable; a longer timeout delays the
  password prompt by the same amount.
- Fingerprint success skips `pam_unix`, so the GNOME Keyring/KWallet is not
  unlocked by the password. This is a known PAM limitation.
- Keeping `/etc/pam.d/greetd` modified makes dpkg prompt on a `greetd` package
  upgrade; choose "keep current". The original is backed up in
  `/var/backups/43pr-fingerprint/<stamp>/greetd.pam`.

Set the real user in `/etc/hyprlogin/hyprlogin.conf` so the PAM conversation
(and therefore `pam_fprintd`) starts at boot without typing the username:

```ini
sessions {
    default_user = manu
    default_session = hyprland.desktop
}
```

The greeter then shows "Place your finger..." and waits up to `timeout`. If you
type the password during that window, hyprlogin queues it and sends it when
`pam_unix` asks; pressing Enter does not shortcut the scan. The local hyprlogin
fork also answers PAM `info` messages with `response:null` (greetd's protocol);
an empty string makes greetd return `PAM_CONV_ERR` to the module.

## Troubleshooting

```bash
fprintd-list "$USER"
fprintd-verify
sudo journalctl -u fprintd -b --no-pager
hyprlock --verbose
bash scripts/fingerprint/doctor.sh
```

| Symptom | Cause / fix |
|---|---|
| `verify-unknown-error`, `SDCP AuthorizedIdentity verification failed` | Old library loaded (check `ldd`/`readlink`) or fork without the reconnect fix. |
| `Fingerprint auth disabled` in hyprlock | No enrolled finger, or `VerifyStart` failed after a disconnect. Enroll/retry. |
| `This device has been removed from the system` during enroll | USB reset/re-enumeration. Keep `power/control=on` (udev rule), wait, retry. |
| `Device disabled to prevent overheating` | `temp_hot_seconds` bug; the local fork sets `-1`. |
| `fprintd.service: Start request repeated too quickly` | `sudo systemctl reset-failed fprintd`; the drop-in removes the start limit. |
| Greeter rejects the correct password | Check for `success=end` in `/etc/pam.d/greetd` (invalid) or a bad `sessions:default_user`. |
| Greeter hangs after a successful scan | hyprlogin without the unlock-race patch; rebuild with `scripts/fingerprint/instalar.sh`. |
| `Device was already claimed` | Another client (hyprlock/sudo/greeter) holds the claim. Close it, wait, or `sudo systemctl restart fprintd`. |
| Fingerprint dead after suspend | Restart fprintd or unlock with the password and re-lock; hyprlock 0.9.6 does not re-claim around suspend. |

Do not run `fprintd` manually with `-t` while debugging the system daemon: the
manual daemon uses `/tmp/.libfprint` for the SDCP claim, so it silently
invalidates the system daemon's cached claim. Delete both
`/var/lib/fprint/egismoc/*/sdcp-claim` and `/tmp/.libfprint/egismoc/*/sdcp-claim`
before going back to the system service.

## Revert

```bash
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
