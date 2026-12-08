#!/usr/bin/python3
# 43pr-debian: desbloquea el llavero "login" de GNOME Keyring hablando con el
# socket de control del daemon. La contraseña se lee de stdin en crudo; nunca
# se pasa por argv, entorno, ficheros temporales ni logs.
#
# Lo usa /usr/local/libexec/43pr-keyring-unlock (hook de sesión de greetd)
# después de descifrar la contraseña sellada en el TPM2 con systemd-creds.
import ctypes
import os
import socket
import stat
import struct
import sys
import time

OP_UNLOCK = 1
RESULT_OK = 0
RESULT_DENIED = 1
RESULT_FAILED = 2

MAX_ATTEMPTS = 2
RETRY_DELAY = 0.3
SOCKET_TIMEOUT = 2.0


def disable_dumpable():
    """Evita que otro proceso del mismo usuario lea nuestra stdin/memoria."""
    try:
        libc = ctypes.CDLL(None, use_errno=True)
        # PR_SET_DUMPABLE = 4
        libc.prctl(4, 0, 0, 0, 0)
    except Exception:
        pass


def find_control_socket():
    candidates = []
    control = os.environ.get("GNOME_KEYRING_CONTROL")
    if control:
        candidates.append(os.path.join(control, "control"))
    runtime = os.environ.get("XDG_RUNTIME_DIR")
    if runtime:
        candidates.append(os.path.join(runtime, "keyring", "control"))
    for path in candidates:
        try:
            st = os.lstat(path)
        except OSError:
            continue
        # Sin symlinks y propiedad del propio usuario: el daemon corre como él.
        if stat.S_ISLNK(st.st_mode):
            continue
        if not stat.S_ISSOCK(st.st_mode):
            continue
        if st.st_uid != os.getuid():
            continue
        return path
    return None


def trusted_binary(path):
    try:
        real = os.path.realpath(path)
        st = os.stat(real)
    except OSError:
        return False
    name = os.path.basename(real)
    if name != "systemd" and not name.startswith("gnome-keyring-daemon"):
        return False
    return st.st_uid == 0 and (st.st_mode & 0o022) == 0


def check_peer(sock):
    """Comprueba que al otro lado está systemd o gnome-keyring-daemon.

    El socket de gnome-keyring suele estar activado por
    gnome-keyring-daemon.socket, así que el peer de la conexión es el
    systemd --user que lo activa, no el daemon. Si el daemon se arranca
    directamente, el peer es gnome-keyring-daemon. En ambos casos el
    binario debe ser root-owned y no escribible por grupo/otros.
    """
    try:
        raw = sock.getsockopt(
            socket.SOL_SOCKET, socket.SO_PEERCRED, struct.calcsize("3i")
        )
        pid, uid, _gid = struct.unpack("3i", raw)
    except OSError:
        return False
    if uid != os.getuid() or pid <= 0:
        return False

    try:
        with open(f"/proc/{pid}/comm", encoding="ascii", errors="replace") as f:
            comm = f.read().strip()
    except OSError:
        return False
    if comm != "systemd" and not comm.startswith("gnome-keyring"):
        return False

    # /proc/<pid>/exe puede dar EACCES si el proceso es no-dumpable
    # (systemd lo es); en ese caso miramos el ejecutable de cmdline.
    try:
        exe = os.path.realpath(f"/proc/{pid}/exe")
        if trusted_binary(exe):
            return True
    except OSError:
        pass
    try:
        with open(f"/proc/{pid}/cmdline", "rb") as f:
            first = f.read().split(b"\0", 1)[0]
        if first and trusted_binary(first.decode("utf-8", "surrogateescape")):
            return True
    except OSError:
        pass
    return False


def recv_exact(sock, length):
    chunks = []
    remaining = length
    while remaining:
        chunk = sock.recv(remaining)
        if not chunk:
            raise OSError("EOF del daemon de gnome-keyring")
        chunks.append(chunk)
        remaining -= len(chunk)
    return b"".join(chunks)


def try_unlock(socket_path, password):
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
        sock.settimeout(SOCKET_TIMEOUT)
        sock.connect(socket_path)
        if not check_peer(sock):
            raise OSError("el socket no parece el gnome-keyring-daemon real")

        # Primer byte: el servidor lee SO_PEERCRED y exige uid == daemon.
        sock.sendall(b"\0")

        # Paquete: [tamaño total][op][longitud][contraseña]. El tamaño incluye
        # los 4 bytes del propio tamaño, igual que gkd-control-client.c.
        packet = struct.pack(">II", OP_UNLOCK, len(password)) + password
        sock.sendall(struct.pack(">I", 4 + len(packet)) + packet)

        # El tamaño de la respuesta incluye sus propios 4 bytes de cabecera
        # (gkd-control-server.c pone buffer.len, no buffer.len - 4).
        size = struct.unpack(">I", recv_exact(sock, 4))[0]
        if size < 4 or size > 64 * 1024:
            raise OSError(f"respuesta inválida del daemon ({size} bytes)")
        body = recv_exact(sock, size - 4)
        if len(body) < 4:
            raise OSError("respuesta del daemon demasiado corta")
        return struct.unpack(">I", body[:4])[0]


def main():
    attempts = MAX_ATTEMPTS
    args = sys.argv[1:]
    if args:
        if len(args) == 2 and args[0] == "--attempts":
            try:
                attempts = int(args[1])
            except ValueError:
                attempts = 0
            if not 1 <= attempts <= 10:
                print("43pr-keyring: --attempts debe ser 1..10", file=sys.stderr)
                return 2
        else:
            print("43pr-keyring: uso: keyring-unlock.py [--attempts N]", file=sys.stderr)
            return 2

    # Antes de tocar stdin: que otro proceso del mismo uid no pueda leerlo.
    disable_dumpable()

    password = sys.stdin.buffer.read()
    if not password:
        print(
            "43pr-keyring: contraseña vacía; no se envía un UNLOCK vacío",
            file=sys.stderr,
        )
        return 2

    socket_path = find_control_socket()
    if not socket_path:
        print(
            "43pr-keyring: no encuentro el socket de control de gnome-keyring",
            file=sys.stderr,
        )
        return 2

    last_error = "sin intentos"
    for attempt in range(1, attempts + 1):
        try:
            result = try_unlock(socket_path, password)
        except (OSError, socket.timeout) as exc:
            last_error = f"{type(exc).__name__}: {exc}"
        else:
            if result == RESULT_OK:
                return 0
            if result == RESULT_DENIED:
                # Contraseña incorrecta: reintentar no arregla nada y suma
                # intentos fallidos en el daemon.
                print("43pr-keyring: contraseña del llavero rechazada", file=sys.stderr)
                return 1
            if result == RESULT_FAILED:
                last_error = "el daemon no pudo desbloquear el llavero"
            else:
                print(
                    f"43pr-keyring: resultado desconocido del daemon ({result})",
                    file=sys.stderr,
                )
                return 1
        if attempt < attempts:
            time.sleep(RETRY_DELAY)

    print(f"43pr-keyring: {last_error}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
