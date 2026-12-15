#!/usr/bin/env python3
# .config/43pr/bin/wallpaper-fit.py
"""Compone el wallpaper dentro de los márgenes de Hyprland.

awww siempre llena la salida completa, así que `general:gaps_out` no se ve
nunca. Este helper genera un lienzo del tamaño lógico del monitor, estira la
imagen al rectángulo interior (sin conservar la proporción: la deformación es
intencionada) y la pega en (left, top) sobre fondo negro. Después awww aplica
ese lienzo con `--resize stretch`; al tener ya el tamaño de la salida, no lo
vuelve a escalar.

Uso:
    wallpaper-fit.py IMAGEN [fill|fit|stretch|center]
    wallpaper-fit.py --prepare IMAGEN [modo]      # solo genera, no aplica

El modo de ajuste se mantiene por compatibilidad con el selector: sólo se usa
si hay que volver a la imagen original (fallback). El lienzo compuesto siempre
estira la imagen para llenar los márgenes.
"""
import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

HOME = Path.home()
CACHE = Path(os.environ.get("XDG_CACHE_HOME", HOME / ".cache")) / "43pr" / "wallpaper-fitted"
DEFAULT_GAPS = (3, 8, 8, 8)          # top, right, bottom, left (look.lua)
IMAGE_EXT = {".jpg", ".jpeg", ".png", ".webp", ".gif"}
RESIZE_MAP = {
    "fill": "crop", "crop": "crop",
    "fit": "fit",
    "stretch": "stretch",
    "center": "no", "none": "no",
}
TRANSITIONS = {
    "none", "simple", "fade", "left", "right", "top", "bottom",
    "wipe", "wave", "grow", "center", "any", "outer", "random",
}
CACHE_AGE = 30 * 24 * 60 * 60       # poda oportunista; no hace falta más


def warn(msg):
    print(f"wallpaper-fit: {msg}", file=sys.stderr)


def run(cmd, timeout=10, quiet=False):
    """Ejecuta sin stdin y devuelve CompletedProcess, o None si no arranca."""
    try:
        return subprocess.run(cmd, stdin=subprocess.DEVNULL, capture_output=True,
                              text=True, errors="replace", timeout=timeout)
    except (OSError, subprocess.SubprocessError) as e:
        if not quiet:
            warn(f"{cmd[0]}: {e}")
        return None


def hyprctl(*args):
    p = run(["hyprctl", *args], timeout=5, quiet=True)
    return p.stdout if p and p.returncode == 0 else None


def awww_bin():
    """Binario real, shim de Debian o override para pruebas."""
    return os.environ.get("AWWW") or shutil.which("awww") or str(HOME / ".local/bin/awww")


def read_monitors():
    raw = hyprctl("monitors", "-j")
    try:
        data = json.loads(raw)
    except (TypeError, ValueError):
        return []
    if not isinstance(data, list):
        return []
    return [m for m in data
            if isinstance(m, dict) and m.get("name") and not m.get("disabled")]


def parse_gaps_css(css):
    """CSS de Hyprland: 1 valor, 2 (v h), 3 (t h b) o 4 (t r b l)."""
    if css is None:
        return DEFAULT_GAPS
    if isinstance(css, (int, float)):
        vals = [int(css)]
    elif isinstance(css, (list, tuple)):
        try:
            vals = [int(v) for v in css]
        except (TypeError, ValueError):
            return DEFAULT_GAPS
    else:
        vals = []
        for tok in re.split(r"[\s,]+", str(css).strip()):
            if not tok:
                continue
            try:
                vals.append(int(float(tok)))
            except ValueError:
                return DEFAULT_GAPS
    if len(vals) == 1:
        return (vals[0],) * 4
    if len(vals) == 2:
        return (vals[0], vals[1], vals[0], vals[1])
    if len(vals) == 3:
        return (vals[0], vals[1], vals[2], vals[1])
    if len(vals) == 4:
        return tuple(vals)
    return DEFAULT_GAPS


def read_gaps():
    raw = hyprctl("getoption", "general:gaps_out", "-j")
    try:
        data = json.loads(raw)
    except (TypeError, ValueError):
        return DEFAULT_GAPS
    if isinstance(data, dict):
        if data.get("css") not in (None, ""):
            return parse_gaps_css(data["css"])
        if "int" in data:
            return parse_gaps_css(data["int"])
    return DEFAULT_GAPS


def query_outputs():
    """Tamaño lógico por salida, preferentemente desde `awww query -j`."""
    exe = awww_bin()
    p = run([exe, "query", "-j"], timeout=5, quiet=True)
    if p and p.returncode == 0:
        try:
            data = json.loads(p.stdout)
            groups = data.values() if isinstance(data, dict) else [data]
            found = {}
            for items in groups:
                for item in items if isinstance(items, list) else []:
                    if not isinstance(item, dict):
                        continue
                    try:
                        w, h = int(item["width"]), int(item["height"])
                    except (KeyError, TypeError, ValueError):
                        continue
                    name = item.get("name")
                    if name and w > 0 and h > 0:
                        found[name] = (w, h)
            if found:
                return found
        except (TypeError, ValueError):
            pass
    # Texto: ": eDP-1: 1646x1029, scale: 1.75, currently displaying: ..."
    p = run([exe, "query"], timeout=5, quiet=True)
    found = {}
    if p and p.returncode == 0:
        for m in re.finditer(r"([^\s:]+):\s*(\d+)x(\d+),\s*scale:\s*[\d.]+", p.stdout or ""):
            w, h = int(m.group(2)), int(m.group(3))
            if w > 0 and h > 0:
                found[m.group(1)] = (w, h)
    return found


def logical_size(name, mon, outputs):
    """Prioriza awww; si no, width/height de hyprctl entre scale."""
    if name in outputs:
        return outputs[name]
    if not mon:
        return None
    try:
        w, h = int(mon["width"]), int(mon["height"])
        scale = float(mon.get("scale") or 1)
        transform = int(mon.get("transform") or 0)
    except (KeyError, TypeError, ValueError):
        return None
    if w <= 0 or h <= 0 or scale <= 0:
        return None
    if transform % 2:                # 90/270: ancho y alto se intercambian
        w, h = h, w
    return (max(1, int(w / scale + 0.5)), max(1, int(h / scale + 0.5)))


def slug(text):
    text = re.sub(r"[^A-Za-z0-9._-]+", "-", str(text)).strip("-.")
    return text[:48] or "wallpaper"


def cache_file(src, output, size, gaps, cache_dir):
    key = hashlib.sha256()
    try:
        st = src.stat()
        stamp = f"{st.st_mtime_ns}:{st.st_size}"
    except OSError:
        stamp = "nostat"
    try:
        path = str(src.resolve())
    except OSError:
        path = str(src.absolute())
    key.update("\0".join([
        path, stamp,
        f"{size[0]}x{size[1]}", ",".join(map(str, gaps)), output or "*",
    ]).encode("utf-8", "surrogateescape"))
    return cache_dir / f"{slug(src.stem)}-{slug(output or 'all')}-{key.hexdigest()[:16]}.png"


def cleanup(cache_dir):
    """Borra lienzos viejos y limita la caché a ~256 MB."""
    cutoff = time.time() - CACHE_AGE
    entries = []
    try:
        for p in cache_dir.iterdir():
            if p.suffix != ".png" and not p.name.endswith(".tmp"):
                continue
            try:
                st = p.stat()
            except OSError:
                continue
            entries.append((st.st_mtime, st.st_size, p))
    except OSError:
        return
    total = sum(size for _, size, _ in entries)
    for mtime, size, p in entries:
        if mtime >= cutoff:
            continue
        try:
            p.unlink()
            total -= size
        except OSError:
            pass
    # Newest first; keep pruning until the directory fits the cap.
    for mtime, size, p in sorted(entries, reverse=True):
        if total <= 256 * 1024 * 1024:
            break
        if not p.exists():
            continue
        try:
            p.unlink()
            total -= size
        except OSError:
            pass


def render(src, size, gaps, dest):
    """Lienzo negro + imagen estirada en el rectángulo interior."""
    top, right, bottom, left = gaps
    width, height = size
    inner_w, inner_h = width - left - right, height - top - bottom
    if inner_w < 1 or inner_h < 1:
        warn(f"{width}x{height}: los márgenes {gaps} no dejan área interior")
        return False
    try:
        from PIL import Image, ImageOps
    except ImportError:
        warn("falta Pillow (instala python3-pil)")
        return False

    tmp = dest.with_name(f".{dest.name}.{os.getpid()}.tmp")
    try:
        with Image.open(src) as im:
            frames = getattr(im, "n_frames", 1)
            if frames > 1:
                warn(f"{src.name}: imagen animada ({frames} fotogramas); "
                     "se usa a pantalla completa")
                return False
            # JPEG: decode at the largest useful reduced size; this avoids
            # expanding 24 MP just to shrink it to the screen.
            im.draft("RGB", (inner_w, inner_h))
            im = ImageOps.exif_transpose(im)
            if im.mode in ("RGBA", "LA") or "transparency" in im.info:
                rgba = im.convert("RGBA")
                base = Image.new("RGBA", rgba.size, (0, 0, 0, 255))
                base.alpha_composite(rgba)
                im = base.convert("RGB")
            else:
                im = im.convert("RGB")
            inner = im.resize((inner_w, inner_h), Image.LANCZOS, reducing_gap=2.0)
        canvas = Image.new("RGB", (width, height), (0, 0, 0))
        canvas.paste(inner, (left, top))
        canvas.save(tmp, "PNG")
        os.replace(tmp, dest)
        return True
    except Exception as e:
        warn(f"no se pudo componer {src.name}: {e}")
        try:
            tmp.unlink()
        except OSError:
            pass
        return False


def ensure_fitted(src, output, size, gaps, cache_dir):
    dest = cache_file(src, output, size, gaps, cache_dir)
    try:
        if dest.is_file() and dest.stat().st_size > 0:
            return dest
    except OSError:
        pass
    return dest if render(src, size, gaps, dest) else None


def awww_apply(path, output, mode, args):
    mode = mode or "fill"
    cmd = [awww_bin(), "img", str(path)]
    if output:
        cmd += ["--outputs", output]
    cmd += ["--resize", RESIZE_MAP.get(mode, mode), "-t", args.transition]
    if args.transition_duration is not None:
        cmd += ["--transition-duration", f"{args.transition_duration:g}"]
    p = run(cmd, timeout=5)
    if not p or p.returncode != 0:
        detail = ""
        if p is not None:
            detail = (p.stderr or p.stdout or "").strip()
        warn(f"awww img {path} ({output or 'todas'}): {detail or 'falló'}")
        return False
    return True


def main(argv=None):
    ap = argparse.ArgumentParser(
        description="Compone el wallpaper dentro de general:gaps_out y lo aplica con awww.")
    ap.add_argument("image")
    ap.add_argument("resize", nargs="?", default="fill",
                    help="fill|fit|stretch|center (sólo para el fallback)")
    ap.add_argument("--prepare", "--dry-run", action="store_true", dest="prepare",
                    help="genera los lienzos y lista sus rutas; no llama a awww img")
    ap.add_argument("--output", action="append", default=[],
                    help="limita a esta salida (repetible)")
    ap.add_argument("--cache-dir", default=None,
                    help=f"directorio de caché (por defecto {CACHE})")
    ap.add_argument("--transition", default="none", choices=sorted(TRANSITIONS))
    ap.add_argument("--transition-duration", type=float, default=None,
                    help="duración de la transición en segundos (awww)")
    args = ap.parse_args(argv)

    src = Path(args.image).expanduser()
    if not src.is_file():
        warn(f"no es un fichero: {src}")
        return 1
    if src.suffix.lower() not in IMAGE_EXT:
        warn(f"formato no soportado: {src.suffix or src.name}")
        return 1

    cache_dir = Path(args.cache_dir).expanduser() if args.cache_dir else CACHE
    try:
        cache_dir.mkdir(parents=True, exist_ok=True)
    except OSError as e:
        warn(f"no se pudo crear la caché {cache_dir}: {e}")
        return 1
    cleanup(cache_dir)

    monitors = read_monitors()
    by_name = {m["name"]: m for m in monitors}
    outputs = query_outputs()
    names = list(by_name)
    for name in outputs:
        if name not in by_name:
            names.append(name)
    if args.output:
        names = []
        for name in args.output:
            if name not in names:
                names.append(name)
    gaps = read_gaps()

    if not names:
        if args.prepare:
            warn("no hay salidas activas")
            return 1
        return 0 if awww_apply(src, None, args.resize, args) else 1

    ok = 0
    for name in names:
        size = logical_size(name, by_name.get(name), outputs)
        if not size:
            warn(f"{name}: no se pudo determinar el tamaño lógico")
            continue
        fitted = ensure_fitted(src, name, size, gaps, cache_dir)
        if args.prepare:
            if fitted:
                print(f"{name}\t{fitted}")
                ok += 1
            continue
        if fitted and awww_apply(fitted, name, "stretch", args):
            ok += 1
            continue
        if awww_apply(src, name, args.resize, args):
            ok += 1

    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
