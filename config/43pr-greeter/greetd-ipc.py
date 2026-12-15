#!/usr/bin/env python3
"""Minimal greetd IPC bridge for the Quickshell greeter.

Reads JSON lines from stdin and writes JSON events to stdout. It speaks the
greetd IPC protocol (native-endian u32 length prefix + JSON) and mirrors the
conversation handling that hyprlogin uses, including PAM info messages from
pam_fprintd.

Commands:
  {"cmd":"start","username":"manu"}
  {"cmd":"respond","value":"secret"}
  {"cmd":"cancel"}
  {"cmd":"fallback"}

Events:
  {"event":"ready","user":"manu","session":"Hyprland"}
  {"event":"prompt","kind":"secret","text":"Contraseña"}
  {"event":"info","text":"Coloca el dedo en el lector"}
  {"event":"validating"}
  {"event":"error","message":"..."}
  {"event":"started","message":"Iniciando sesión"}
  {"event":"fallback","message":"Abriendo login clásico"}

The fallback command is how the QML shell requests the classic hyprlogin
greeter: Quickshell 0.3.2 ignores Qt.exit/Qt.quit (the signals have no
receivers), so this helper, a direct child of qs, terminates its parent and
start.sh execs hyprlogin after qs exits.
"""

import json
import os
import queue
import signal
import socket
import struct
import sys
import threading
import time

CONFIG_PATH = "/etc/43pr-greeter/config.json"
SESSION_MARKER = "/var/lib/greetd/session-started"
DEFAULT_CONFIG = {
    "default_user": "manu",
    "session": ["/usr/bin/start-hyprland"],
    "env": [
        "XDG_SESSION_TYPE=wayland",
        "XDG_SESSION_DESKTOP=Hyprland",
        "DESKTOP_SESSION=hyprland",
        "XDG_CURRENT_DESKTOP=Hyprland",
    ],
}

_print_lock = threading.Lock()


def emit(event, **fields):
    payload = {"event": event}
    payload.update(fields)
    with _print_lock:
        print(json.dumps(payload, ensure_ascii=False), flush=True)


def load_config():
    cfg = dict(DEFAULT_CONFIG)
    try:
        with open(CONFIG_PATH, encoding="utf-8") as fh:
            data = json.load(fh)
        if isinstance(data, dict):
            if isinstance(data.get("default_user"), str):
                cfg["default_user"] = data["default_user"]
            session = data.get("session")
            if isinstance(session, str) and session:
                cfg["session"] = [session]
            elif isinstance(session, list) and session and all(isinstance(x, str) for x in session):
                cfg["session"] = session
            env = data.get("env")
            if isinstance(env, list) and all(isinstance(x, str) for x in env):
                cfg["env"] = env
    except (OSError, ValueError):
        pass
    return cfg


def read_exact(sock, size):
    chunks = []
    remaining = size
    while remaining > 0:
        chunk = sock.recv(remaining)
        if not chunk:
            raise RuntimeError("greetd closed the connection")
        chunks.append(chunk)
        remaining -= len(chunk)
    return b"".join(chunks)


def recv_message(sock):
    length = struct.unpack("=I", read_exact(sock, 4))[0]
    if length > 1024 * 1024:
        raise RuntimeError("greetd response is too large")
    return json.loads(read_exact(sock, length))


def send_message(sock, payload):
    data = json.dumps(payload, ensure_ascii=False).encode()
    sock.sendall(struct.pack("=I", len(data)) + data)


class Conversation:
    def __init__(self, username, config):
        self.username = username
        self.config = config
        self.sock = None
        self.responses = queue.Queue()
        self.cancelled = threading.Event()
        self.done = threading.Event()

    def close(self):
        self.cancelled.set()
        sock, self.sock = self.sock, None
        if sock is not None:
            try:
                sock.close()
            except OSError:
                pass

    def connect(self):
        path = os.environ.get("GREETD_SOCK", "")
        if not path:
            raise RuntimeError("GREETD_SOCK no está definido: lanza el greeter desde greetd")
        sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        sock.settimeout(15)
        sock.connect(path)
        self.sock = sock

    def send(self, payload):
        if self.sock is None:
            raise RuntimeError("sin conexión con greetd")
        send_message(self.sock, payload)

    def recv(self):
        if self.sock is None:
            raise RuntimeError("sin conexión con greetd")
        return recv_message(self.sock)

    def wait_response(self):
        while not self.cancelled.is_set():
            try:
                return self.responses.get(timeout=0.2)
            except queue.Empty:
                continue
        return None

    def start(self):
        try:
            self.connect()
            self.send({"type": "create_session", "username": self.username})
            while not self.cancelled.is_set():
                response = self.recv()
                kind = response.get("type")
                if kind == "success":
                    self.start_session()
                    return
                if kind == "error":
                    emit("error", message=response.get("description") or "No se pudo iniciar la sesión")
                    return
                if kind != "auth_message":
                    emit("error", message="Respuesta inesperada de greetd")
                    return

                auth_type = response.get("auth_message_type")
                text = response.get("auth_message") or ""
                if auth_type in ("secret", "visible"):
                    prompt = normalize_prompt(text, auth_type == "secret")
                    emit("prompt", kind=auth_type, text=prompt)
                    value = self.wait_response()
                    if value is None:
                        return
                    emit("validating")
                    self.send({"type": "post_auth_message_response", "response": value})
                elif auth_type == "info":
                    emit("info", text=text or "Autenticando…")
                    # greetd's PAM conversation expects null for info messages;
                    # an empty string makes pam_fprintd fail with PAM_CONV_ERR.
                    self.send({"type": "post_auth_message_response", "response": None})
                else:
                    emit("error", message=text or "La autenticación ha fallado")
                    return
        except Exception as exc:  # noqa: BLE001 - the greeter must report any failure
            if not self.cancelled.is_set():
                emit("error", message=str(exc) or "Error de autenticación")
        finally:
            self.close()
            self.done.set()

    def start_session(self):
        emit("validating")
        self.send({
            "type": "start_session",
            "cmd": self.config["session"],
            "env": self.config["env"],
        })
        response = self.recv()
        if response.get("type") == "success":
            try:
                with open(SESSION_MARKER, "w", encoding="ascii") as marker:
                    marker.write("1\n")
            except OSError:
                pass
            emit("started", message="Iniciando sesión")
        else:
            emit("error", message=response.get("description") or "No se pudo iniciar la sesión")
            try:
                self.send({"type": "cancel_session"})
            except Exception:  # noqa: BLE001
                pass


def request_fallback():
    """Stop qs so start.sh execs the classic hyprlogin greeter.

    The QML shell cannot end Quickshell on its own: Qt.exit/Qt.quit emit
    signals with no receivers in 0.3.2. This helper is a direct child of qs,
    so SIGTERM to the parent terminates the shell and start.sh continues with
    its hyprlogin fallback. The short delay lets the QML status update render.
    """
    time.sleep(0.15)
    parent = os.getppid()
    if parent <= 1:
        emit("error", message="No se pudo abrir el login clásico")
        return
    try:
        os.kill(parent, signal.SIGTERM)
    except OSError as exc:
        emit("error", message="No se pudo abrir el login clásico: %s" % exc)


def normalize_prompt(text, secret):
    raw = (text or "").strip()
    low = raw.lower().rstrip(":")
    if secret:
        if low in ("", "password", "contraseña", "contrasena"):
            return "Contraseña"
        if "fingerprint" in low or "huella" in low:
            return "Huella dactilar"
    if not secret and low in ("", "username", "usuario", "login"):
        return "Usuario"
    return raw or ("Contraseña" if secret else "Usuario")


def main():
    config = load_config()
    emit("ready", user=config["default_user"], session="Hyprland")

    current = None
    current_lock = threading.Lock()

    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        try:
            message = json.loads(line)
        except ValueError:
            continue
        action = message.get("cmd")

        if action == "start":
            username = str(message.get("username") or config["default_user"]).strip()
            if not username:
                emit("error", message="Escribe un usuario")
                continue
            with current_lock:
                if current is not None:
                    current.close()
                current = Conversation(username, config)
                threading.Thread(target=current.start, daemon=True).start()
        elif action == "respond":
            with current_lock:
                conv = current
            if conv is not None:
                conv.responses.put(str(message.get("value") or ""))
        elif action == "cancel":
            with current_lock:
                conv = current
            if conv is not None:
                conv.close()
        elif action == "fallback":
            with current_lock:
                conv = current
                current = None
            if conv is not None:
                conv.close()
            emit("fallback", message="Abriendo login clásico")
            threading.Thread(target=request_fallback, daemon=True).start()


if __name__ == "__main__":
    main()
