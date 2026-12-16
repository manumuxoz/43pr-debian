# 43PR dotfiles para Debian 13 (trixie)

> **Estado (2026-12-15):** el escritorio activo es el shell Quickshell upstream;
> Waybar, wofi y el shell QML legacy quedan solo como fallback de emergencia
> (hyprlock se conserva solo para recuperación manual). La pantalla de login es
> el **greeter de Quickshell** —el bloqueo reutilizado en modo greeter— con
> hyprlogin como respaldo clásico. Ajustes es el panel upstream: las páginas
> Debian Power/Monitors/Configs y el selector CPU MODE no forman parte de él.
> Ver `docs/debian-adaptations.md` §22.

[![Licencia: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![Debian 13](https://img.shields.io/badge/Debian-13-A81D33?logo=debian&logoColor=white)](packages.txt)
[![Hyprland 0.55](https://img.shields.io/badge/Hyprland-0.55-58E1FF?logo=hyprland&logoColor=black)](#contenido)
[![Release](https://img.shields.io/badge/release-v1.2.0-blue.svg)](https://github.com/manumuxoz/43pr-debian/releases)

Adaptación a Debian 13 del rice [43PR dotfiles](https://github.com/43PR/dotfiles)
(*"Hyprland + Quickshell setup"*), funcionando con **Hyprland 0.55 (config en
Lua)** y el shell upstream **Quickshell 0.3**, con pantalla de login
**greetd/Quickshell** (el bloqueo reutilizado como greeter, hyprlogin como
respaldo) y **desbloqueo por huella**. Waybar 0.12 queda solo para el shell
legacy de emergencia.

> **Proyecto original:** [43PR dotfiles](https://github.com/43PR/dotfiles) —
> https://github.com/43PR/dotfiles — *"Hyprland + Quickshell setup"*, MIT, © 43PR.
> Esta es una adaptación independiente a Debian 13: todo el mérito del rice
> original (motor de temas, shell QML, diseño de keybinds) es de los autores de
> 43PR; solo el port a Debian y las adaptaciones de hardware/greeter son nuevos.

Probado en: ASUS Zenbook UX3402VA · Debian 13.7 · Hyprland 0.55.2 · Quickshell
0.3.0 · Waybar 0.12.0 (fallback legacy) · greetd 0.10.3.

> Es una configuración personal publicada como referencia para usuarios de
> Debian. No está afiliada al proyecto 43PR. Algunas partes son específicas del
> hardware y están documentadas en [`docs/hardware.md`](docs/hardware.md).
> El 43PR original apunta a distribuciones basadas en Arch; todo lo específico
> de Debian está en este repositorio.

## Capturas

Capturas del escritorio real del autor. Algunas muestran el shell legacy
(Waybar/wofi), que sigue disponible como fallback de emergencia; el shell
activo es el de Quickshell.

![Escritorio con la barra Waybar legacy y el tema 43PR](docs/screenshots/waybar.jpg)

| Lanzador wofi legacy | Ajustes de Quickshell (`SUPER+I`) |
|---|---|
| ![lanzador wofi](docs/screenshots/wofi.jpg) | ![ventana de ajustes de Quickshell](docs/screenshots/quickshell.jpg) |

| Selector de fondos (`SUPER+W`) |
|---|
| ![selector de fondos hyprquickpaper](docs/screenshots/wallpapers.jpg) |

| Cambiador de escritorios (wofi legacy) | fastfetch en kitty |
|---|---|
| ![cambiador de escritorios](docs/screenshots/escritorios.jpg) | ![fastfetch en kitty](docs/screenshots/fastfetch-kitty.jpg) |

## Contenido

| Componente | Notas |
|---|---|
| Config de Hyprland | Archivos Lua (`hyprland.lua`, `keybinds.lua`, `look.lua`, `monitors.lua`, `rules.lua`) |
| Barra | Barra de Quickshell 0.3 (upstream) en el shell activo; Waybar 0.12 + `waybar-ipc-shim.py` solo en el fallback legacy |
| Widgets | Quickshell: pantalla de bloqueo (también el greeter), OSD de medios (volumen + media, cualquier reproductor MPRIS), panel de notificaciones, OSDs de brillo/captura/grabación, lista de tareas, menú de energía, ventana de ajustes, lanzador, panel lateral, carrusel de fondos (`hyprquickpaper`) |
| Motor de temas | `~/.config/43pr/bin/theme.py` — paletas, fondos ajustados (`wallpaper-fit.py`), matugen (opcional), sincronización con el login |
| Lanzadores / UI | lanzador y panel lateral de Quickshell en el shell activo; wofi es solo legacy; kitty (dunst se mantiene solo como respaldo) |
| fastfetch | Cabecera Debian ASCII animada al abrir kitty; ver [`scripts/debian-ascii/`](scripts/debian-ascii/README.md) |
| Cámara | `scripts/camera.sh` — webcam por V4L2: vista previa flotante con mpv (`SUPER+C`), foto (`s`) y grabación (`r`) desde la propia ventana |
| Pantalla de login | **Greeter de Quickshell** (`config/43pr-greeter/`): la pantalla de bloqueo reutilizada en modo greeter, IPC de greetd + huella por PAM; hyprlogin queda como respaldo clásico |
| Parches | fix de carrera + PAM-info en hyprlogin, fixes de libfprint (`egismoc` + reconexión SDCP y robustez) |

`PowerAgent`, `SettingsCornerTrigger` y `NotepadWindow` se eliminaron de ambos
shells (también el atajo `SUPER+N` del bloc de notas). El panel de Ajustes nuevo
es el upstream, sin las páginas Debian Power/Monitors/Configs ni CPU MODE; la
página Power legacy es solo manual (sin reaplicación en segundo plano del límite
de carga ni Turbo Boost). Ver [`docs/debian-adaptations.md` §22](docs/debian-adaptations.md#22-new-quickshell-shell-pure-upstream-settings-and-removed-debian-widgets).

## Piezas específicas de Debian (por qué existe este repo)

- **Hyprland 0.55 + configuración Lua** desde trixie-backports (`start-hyprland`).
- **`graphical-session.target` nunca se activa** con `start-hyprland`: hypridle,
  hyprsunset y los portales se arrancan a mano — ver
  [`docs/debian-adaptations.md`](docs/debian-adaptations.md).
- **Los diálogos del portal siguen al workspace activo**: Hyprland 0.55 filtra
  su token de workspace por proceso al entorno de systemd, así que el primer
  selector de archivos de WhatsApp (y los prompts de polkit) se abrían en el
  workspace 1. La sesión limpia el token y fuerza los diálogos de
  `xdg-desktop-portal-*` al workspace activo — ver
  [`docs/debian-adaptations.md`](docs/debian-adaptations.md).
- **Waybar 0.12 vs dispatchers Lua (fallback legacy)**: el arreglo oficial aún
  no está en ninguna versión de Waybar, así que el repo incluye un shim IPC para
  el shell legacy — [`docs/waybar-hyprland-lua-shim.md`](docs/waybar-hyprland-lua-shim.md).
- **hyprpaper 0.8.4 falla al reaplicar fondo** → el fondo lo gestiona el
  `awww` real compilado en `~/.local`, con el shim `swaybg`/`awww` como
  respaldo.
- **Greeter de Quickshell** (`config/43pr-greeter/`): greetd arranca
  `qs -p shell.qml`, un envoltorio fino sobre el bloqueo real
  (`Lock { greeterMode: true }`) que autentica mediante `greetd-ipc.py`
  (contraseña por PAM + huella) y ofrece un enlace «Login clásico» tras un
  fallo de autenticación — ver
  [`config/43pr-greeter/README.md`](config/43pr-greeter/README.md).
- **hyprlogin** sigue instalado como respaldo clásico y recuperación manual
  (compilación Debian + parche de carrera) —
  [`docs/hyprlogin.es.md`](docs/hyprlogin.es.md) (versión
  [en inglés](docs/hyprlogin.md)).
- **Huella** (EgisTech `1c7a:0587`, también `0584`/`05a5`) con fprintd + PAM —
  [`docs/fingerprint.md`](docs/fingerprint.md) y `scripts/fingerprint/instalar.sh`
  (compila el fork de libfprint, lo instala en `/usr/local`, corrige PAM y el
  greeter, sella la contraseña del llavero de GNOME en el TPM2 para que se abra
  tras el login por huella, y diagnostica con
  `scripts/fingerprint/doctor.sh`).
- **Thunar** (gestor de archivos predeterminado, `SUPER+E`) abre kitty en
  «Abrir terminal aquí» y Ranger en «Abrir Ranger aquí»; ambas acciones están
  en `config/Thunar/uca.xml`. `thunar-archive-plugin` + File Roller añaden
  «Comprimir…», «Extraer aquí» y «Extraer en…» al menú contextual.
  **Ranger** (`SUPER+ALT+E`) es el complemento TUI; `gN`/`gF` abren Thunar
  desde Ranger — ver [`docs/debian-adaptations.md`](docs/debian-adaptations.md).
- GNOME no se toca: el theming global de GTK queda desactivado a propósito.

## Instalación

```bash
# 1. Añade trixie-backports e instala los paquetes (lista completa y
#    versiones en packages.txt):
sudo apt install -t trixie-backports \
  hyprland hyprland-guiutils hypridle hyprlock hyprpaper hyprpicker \
  hyprsunset xdg-desktop-portal-hyprland quickshell
#    waybar, dunst y wofi solo hacen falta para el fallback legacy.
sudo apt install \
  waybar dunst wofi kitty grim slurp wl-clipboard cliphist \
  brightnessctl playerctl network-manager-gnome polkit-kde-agent-1 \
  swaybg jq imagemagick python3 greetd

# 2. Clona e instala en tu HOME (hace copia de seguridad de lo existente):
git clone https://github.com/manumuxoz/43pr-debian.git
cd 43pr-debian
./install.sh

# 3. Opcional, solo fallback legacy: permite que la antigua página
#    Ajustes → Power cambie el perfil de CPU, Turbo Boost y el límite de carga
#    de la batería sin contraseña (regla sudoers estrecha; una sola vez):
sudo bash scripts/install-power-sudoers.sh

# 4. Opcional: instala el greeter de Quickshell como root. El instalador de
#    usuario no lo ejecuta; reescribe /etc/greetd/config.toml y se aplica en
#    el siguiente arranque. hyprlogin queda instalado como respaldo:
sudo config/43pr-greeter/install.sh
```

El panel de Ajustes upstream activo no tiene páginas Power, Monitors ni Configs,
ni selector CPU MODE. El fallback legacy
(`~/.local/bin/gui-switch.sh legacy`) conserva la antigua página Power, que
puede leer la batería y escribir el límite de carga y Turbo Boost, pero
`PowerAgent` ya no existe: el límite de carga y la elección de Turbo de
`~/.config/quickshell/state/power.json` ya no se reaplican al iniciar el shell,
y el selector CPU MODE solo existe en la página System legacy. El hardware
conserva sus valores actuales hasta que se cambien. La CLI de salud de la
batería y la auditoría de solo lectura siguen funcionando en el shell activo.

Consulta [`docs/power.es.md`](docs/power.es.md) para la herramienta de salud de
la batería, el instalador opcional de zram (`scripts/install-zram.sh`) y la
auditoría de energía de solo lectura (`tools/power-audit.sh`).

`install.sh` copia las configs a `~/.config/`, los scripts a `~/.local/bin/`,
instala Roboto Mono en `~/.local/share/fonts/43pr/` y ejecuta
`theme.py apply` para generar los archivos que no se versionan (colores, etc.).
La configuración anterior se respalda en `~/.config-backups/43pr-debian-<fecha>/`.
Con `./install.sh --dry-run` puedes previsualizar los cambios, y `./uninstall.sh`
restaura el último respaldo.

### Actualizar

Este port **copia** los archivos en tu HOME (no enlaza el repositorio con
symlinks), así que un `git pull` no cambia por sí solo la configuración viva:

```bash
git pull
./update.sh            # --dry-run para previsualizar, --diff para ver cambios
```

`update.sh` copia solo los archivos nuevos o modificados, respalda cada archivo
sobrescrito en `~/.config-backups/update-<fecha>/` (conserva los cinco últimos)
y vuelve a ejecutar `theme.py apply`. No borra archivos, no instala paquetes y
no hace `git pull`; solo informa de los paquetes que falten. Opciones útiles:
`--dry-run`, `--diff`, `--skip-theme`, `--skip-packages`, `--reload-hyprland`,
`--reload-waybar`, `--restart-shell`.

El estado de usuario (`~/.local/state/`, p. ej. la opacidad global de
`opacity.sh`) queda fuera del repositorio y no se sobrescribe al actualizar.

Para deshacer una instalación completa, `./uninstall.sh` restaura el respaldo
`~/.config-backups/43pr-debian-<fecha>/`. Los respaldos del updater son por
archivo y `uninstall.sh` no los usa.

### Después de instalar

1. Adapta `~/.config/hypr/monitors.lua` a tus pantallas (o usa
   `scripts/monitor-ctl.sh mode/scale/primary/reconcile`). El repo trae el
   layout original: `eDP-1 2880x1800@90 scale 1.75` + externo ASUS VW199
   (`HDMI-A-1` o `DP-3`) a `1440x900@74.98` scale 1.0. No fuerces
   `1920x1080@120`: no está en el EDID y deja el panel en negro.
2. Revisa `~/.config/quickshell/hyprquickpaper/config.json`: la carpeta de
   fondos es `$HOME/Imágenes/Wallpapers` (la crea el instalador). Ajustes →
   Temas incluye 26 presets; para que persistan al cambiar el fondo, pon
   `override = true` en el TOML del tema.
3. Cierra sesión y arranca Hyprland (`start-hyprland` desde una TTY funciona;
   el greeter es opcional).
4. Opcional: greeter de Quickshell (`sudo config/43pr-greeter/install.sh`, ver
   `config/43pr-greeter/README.md`), respaldo hyprlogin
   (`docs/hyprlogin.es.md`) y huella (`docs/fingerprint.md`).

### Atajos

Ver [`config/hypr/SHORTCUTS.md`](config/hypr/SHORTCUTS.md) (algunas entradas
todavía describen el shell legacy). Destacados: `SUPER+SHIFT+Tab` bloquea (el
mismo bloqueo que reutiliza el greeter), `SUPER+W` carrusel de fondos,
`SUPER+ALT+W` fondo aleatorio, `SUPER+I` ajustes de Quickshell,
`SUPER+SHIFT+T` lista de tareas, `SUPER+SHIFT+N` panel de notificaciones,
`SUPER+SHIFT+M` panel de medios, `SUPER+SHIFT+E` menú de energía, `SUPER+R`
grabación de pantalla, `SUPER+C` vista previa de la webcam, `SUPER+O` menú de
opacidad (ventana activa por defecto, o todas las ventanas), `SUPER+SHIFT+O`
ciclo de opacidad de la ventana activa, `SUPER+SHIFT+D` cambio de tema,
`SUPER+SHIFT+W` ocultar/mostrar la barra de Quickshell.
`SUPER+ALT+SHIFT+F12` cambia al shell legacy y `SUPER+ALT+SHIFT+F11` vuelve al
nuevo.
El resto es el 43PR original (enfoque estilo vim, scratchpad, capturas en
`~/Imágenes/Capturas de pantalla`, teclas multimedia…).

## Estructura del repositorio

```
config/      archivos que van a ~/.config/ (hypr, waybar, quickshell, 43pr, …)
local/bin/   helpers que van a ~/.local/bin/ (shim de awww, screen-record.sh, gui-switch.sh, lanzador de Waybar legacy)
assets/      fuentes (Roboto Mono)
etc/         archivos de sistema para el respaldo hyprlogin (greetd, hyprlogin, PAM)
patches/     fix de hyprlogin (carrera + PAM-info), parche de compilación de libfprint (obsoleto en el HEAD del fork)
scripts/     utilidades del greeter + constructor ABI de hyprlogin, instalador/diagnóstico de huella, install-power-sudoers.sh, install-zram.sh
docs/        notas de Debian, shim, greeter, huella, hardware y energía
tools/       upstream-diff.sh, doctor.sh, power-audit.sh (diagnóstico) y check-links.py (CI)
.github/     workflow de CI + plantilla de issue de hardware
packages.txt referencia de paquetes apt
install.sh   instalador a nivel de usuario (admite --dry-run)
update.sh    copia archivos nuevos/modificados sobre una instalación existente
uninstall.sh restaura la configuración previa
CHANGELOG.md notas de versión
```

Los archivos generados al instalar (`hypr/colors.lua`, `hyprlock-colors.conf`,
`waybar/colors.css`, `wofi/style.css`,
`kitty/matugen.conf`, `btop/themes/43pr.theme`) **no** se versionan;
`theme.py apply` los recrea. El target de cava queda desactivado hasta que
Debian incluya cava >= 0.10.5.

## Créditos y licencia

Este repositorio es una **adaptación a Debian 13 de los [43PR dotfiles](https://github.com/43PR/dotfiles)**
(https://github.com/43PR/dotfiles), MIT © 43PR — la mayoría de archivos bajo
`config/` provienen del proyecto original y conservan su licencia MIT. Consulta
[`NOTICE.md`](NOTICE.md) para la atribución completa y [`LICENSES/`](LICENSES/)
para los textos de licencia.

La adaptación se publica bajo licencia MIT (ver [`LICENSE`](LICENSE)). hyprlogin
es BSD-3-Clause (© 2024 Hypr Development); el shim IPC de Waybar da soporte a
dos PRs todavía sin fusionar en upstream; el parche de libfprint hace referencia
a un proyecto LGPL-2.1 (solo el parche — no se redistribuye código original). No
se incluye ningún fondo ni imagen personal del setup original; las capturas de
este README muestran el escritorio real del autor.
