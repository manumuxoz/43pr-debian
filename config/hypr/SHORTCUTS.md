# Atajos de Hyprland (cheatsheet)

- **mainMod**: `SUPER` (tecla Windows/Cmd)
- **Config**: `~/.config/hypr/keybinds.lua`
- **Recargar tras editar**: `hyprctl reload`
- **Layout de teclado**: `es` (afecta a los binds de teclas especiales, ver **Notas**)
- **Shell activo**: Quickshell upstream (barra, launcher, sidepanel, Ajustes y bloqueo)

> Algunas filas agrupan varios binds (los rangos 1–9 / 0 de workspaces).

> **Barra y bloqueo:** `SUPER+SHIFT+W` muestra/oculta la barra de Quickshell y
> `SUPER+SHIFT+Tab` bloquea con el lock de Quickshell. Waybar, wofi y hyprlock
> ya no forman parte del escritorio activo: quedan como fallback/recovery
> (`~/.local/bin/gui-switch.sh legacy`, ver **Fallback legacy**). Wofi solo se
> sigue usando en el menú de opacidad de `SUPER+O`.

## Lanzadores / aplicaciones

| Atajo | Acción |
| --- | --- |
| `SUPER + T` | Terminal — kitty |
| `SUPER + D` | Launcher de Quickshell en modo aplicaciones (`qs ipc call launcher apps`; repetir el atajo lo cierra) |
| `SUPER + GRAVE` (tecla grave, junto al 1) | Sidepanel de Quickshell (`qs ipc call sidepanel toggle`) |
| `SUPER + E` | Gestor de archivos — Thunar |
| `SUPER + ALT + E` | Ranger (TUI) en kitty — complemento de Thunar |
| `SUPER + ALT + SHIFT + S` | Spote — reproductor de música TUI en kitty |
| `SUPER + ALT + M` | Spotify — cliente de escritorio (`scripts/spotify.sh`) |
| `SUPER + ALT + R` | REM 1.2.2 — editor de requisitos |
| `SUPER + B` | Navegador — firefox |

> Thunar usa kitty en «Abrir terminal aquí» y «Abrir Ranger aquí» (acciones
> UCA en `~/.config/Thunar/uca.xml`). `thunar-archive-plugin` + File Roller
> muestran «Comprimir…», «Extraer aquí» y «Extraer en…» al seleccionar archivos.
> Atajos útiles de Thunar: `F3` panel dividido, `Ctrl+L` barra de ruta,
> `Ctrl+H` ocultos, `Ctrl+T` pestaña, `Ctrl+Shift+N` carpeta nueva,
> `Ctrl+F` búsqueda y `Delete` papelera.
> En Ranger, `gN` abre el directorio actual en Thunar y `gF` abre Thunar
> seleccionando el archivo resaltado. `dT`/`F8` envían a la papelera;
> `dD` borra permanentemente.

## Ventanas

| Atajo | Acción |
| --- | --- |
| `SUPER + Q` | Cerrar la ventana activa |
| `SUPER + F` | Alternar pantalla completa |
| `SUPER + Espacio` | Alternar ventana flotante; al pasar de mosaico a flotante la centra y redimensiona al 70 % del monitor (en unidades lógicas, respetando la escala fraccional) |
| `SUPER + H` | Foco a la izquierda (estilo vim) |
| `SUPER + J` | Foco abajo |
| `SUPER + K` | Foco arriba |
| `SUPER + L` | Foco a la derecha (estilo vim) |
| `SUPER + SHIFT + H` | Mover la ventana activa a la izquierda |
| `SUPER + SHIFT + J` | Mover la ventana activa abajo |
| `SUPER + SHIFT + K` | Mover la ventana activa arriba |
| `SUPER + SHIFT + L` | Mover la ventana activa a la derecha |
| `SUPER + CTRL + H` | Redimensionar: −40 px en horizontal (repetible) |
| `SUPER + CTRL + L` | Redimensionar: +40 px en horizontal (repetible) |
| `SUPER + CTRL + K` | Redimensionar: −40 px en vertical (repetible) |
| `SUPER + CTRL + J` | Redimensionar: +40 px en vertical (repetible) |
| `SUPER + S` | Alternar el scratchpad — workspace especial `scratch` (toggle) |
| `SUPER + SHIFT + S` | Mover la ventana activa al scratchpad (`special:scratch`); la macro que emite `Fn+F11` se descarta y no mueve la ventana |

> **Snap de ventanas** activado (`look.lua`, `general.snap`): al mover una
> ventana se ajusta a las demás y a los bordes del monitor (window_gap 4,
> monitor_gap 8, respeta los gaps).

## Workspaces

| Atajo | Acción |
| --- | --- |
| `SUPER + 1 … 9` | Cambiar al workspace 1–9 |
| `SUPER + 0` | Cambiar al workspace 10 |
| `SUPER + SHIFT + 1 … 9` | Mover la ventana activa al workspace 1–9 |
| `SUPER + SHIFT + 0` | Mover la ventana activa al workspace 10 |
| `SUPER + ALT + 1 … 9` | Enviar **todas** las ventanas del escritorio actual al workspace 1–9 |
| `SUPER + ALT + 0` | Enviar todas las ventanas del escritorio actual al workspace 10 |
| `SUPER + ALT + S` | Enviar todas las ventanas del escritorio actual al scratchpad (`special:scratch`) |

> `SUPER + ALT + 1…0` mueve todas las ventanas del escritorio en el que estás
> (incluidas las que están en segundo plano o en otro monitor) al escritorio
> elegido y cambia el foco a ese destino; con `S` se muestra el scratchpad.
> Si el destino está vacío se conserva la distribución de origen (árbol de
> splits y proporciones); si ya tiene ventanas, todas se reparten en un árbol
> equilibrado por áreas, sin ventanas desproporcionadas. La lógica está en
> `move-all.lua`.

## Ratón

| Atajo | Acción |
| --- | --- |
| `SUPER + arrastrar botón izquierdo` | Mover la ventana |
| `SUPER + arrastrar botón derecho` | Redimensionar la ventana |
| `SUPER + rueda arriba` | Zoom del cursor +0.5 (rango 1.0–1.5, repetible) |
| `SUPER + rueda abajo` | Zoom del cursor −0.5 (rango 1.0–1.5, repetible) |

## Gestos táctiles

| Gesto | Acción |
| --- | --- |
| 3 dedos, deslizar en horizontal | Cambiar de workspace |

> El gesto se define en `hyprland.lua` (`hl.gesture`: 3 dedos, dirección
> horizontal, acción `workspace`). No cuenta como bind.

## Multimedia

Funcionan también con la pantalla bloqueada (`locked`).

| Atajo | Acción |
| --- | --- |
| `Volumen +` | Subir volumen del sink por defecto (+5 %; **tope 100 %**, sin sobre-amplificación) |
| `Volumen −` | Bajar volumen (−5 %; si hubiera quedado por encima del 100 %, lo devuelve al 100 %) |
| `Mute` | Silenciar/desilenciar |
| `Mic mute` (`XF86AudioMicMute`) | Silenciar/desilenciar el micrófono por defecto (`wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle`) |
| `Play/Pausa` | playerctl play-pause |
| `Siguiente` | playerctl next |
| `Anterior` | playerctl previous |
| `Brillo −` | Bajar brillo de pantalla un 5 % (Fn+F4 → `XF86MonBrightnessDown`) |
| `Brillo +` | Subir brillo de pantalla un 5 % (Fn+F5 → `XF86MonBrightnessUp`) |
| `Fn+F1 en Logitech` | Mismo que F1 del portátil: Mute (`XF86HomePage`) |
| `Fn+F2 en Logitech` | Mismo que F2 del portátil: Volumen − (`XF86Mail`) |
| `Fn+F3 en Logitech` | Mismo que F3 del portátil: Volumen + (`XF86Search`) |
| `Fn+F4 en Logitech` | Mismo que F4 del portátil: Brillo − (`XF86Calculator`) |
| `Fn+F5 en Logitech` | Mismo que F5 del portátil: Brillo + (`XF86Tools`) |

> En el teclado del portátil, **Fn+F1/F2/F3** emiten Mute/Bajar/Subir
> (`XF86AudioMute`/`LowerVolume`/`RaiseVolume`) y actúan sobre el sink por
> defecto. El volumen está limitado a **100 %** (`wpctl set-volume -l 1.0`,
> sin sobre-amplificación). La salida cambia automáticamente entre **altavoces
> internos y auriculares** al conectar/desconectar el jack, y la salida interna
> es la predeterminada (servicio `audio-jack-switch.service`, ver
> `~/.config/hypr/scripts/audio-jack-switch.py`): lleva antirrebote (~1 s) y,
> si el default quedara en una salida HDMI/DP sin conexión, la restaura.
> En Ajustes > Audio, las salidas HDMI/DisplayPort sin conexión aparecen
> atenuadas con "SIN CONEXIÓN" y no se pueden seleccionar.
>
> **Fn+F4/Fn+F5** no pasan por el teclado interno: llegan como
> `XF86MonBrightnessDown`/`XF86MonBrightnessUp` desde el dispositivo ACPI
> **Video Bus**. Hyprland las gestiona con `brightnessctl` sobre el panel
> `intel_backlight` (5 % por pulsación, repetible al mantener). Cada cambio de
> brillo muestra el mismo OSD superior que el volumen (componente
> `~/.config/quickshell/BrightnessOsd.qml`, que observa sysfs y se dispara con
> cualquier cambio, venga de las teclas o del slider del panel).
>
> **Teclado Logitech K235** (receptor Nano `046d:4023`): su fila Fn venía con
> otro orden (Fn+F1=Internet, F2=Email, F3=Buscar, F4=Calculadora,
> F5=Reproductor, F6/F7/F8=Prev/Play/Next, F9/F10/F11=Mute/Vol−/Vol+,
> F12=ImprPant). Desde `keybinds.lua`, Fn+F1..F5 del Logitech ejecutan lo
> mismo que F1..F5 del portátil (misma posición, misma acción). Fn+F9/F10/F11
> del Logitech ya coincidían con F1/F2/F3 del portátil (Mute/Vol−/Vol+) y
> Fn+F6/F7/F8 ya eran Prev/Play/Next, así que esos no se tocan. Fn+F12
> (ImprPant) se deja como está.

## Capturas y grabación

| Atajo | Acción |
| --- | --- |
| `Delete` (sin modificadores) | Captura del **monitor con el foco** (`grim -o`) → `~/Imágenes/Capturas de pantalla/<fecha-hora>.png`; copia al portapapeles (`wl-copy`) y notificación OSD (`qs ipc call screenshot notify`); guardado y copia se controlan con `~/.config/quickshell/state/screenshot.conf` |
| `SUPER + Supr (Delete)` o `SHIFT + Supr` | Captura de **área**: `slurp` + `grim -g` → mismo flujo (archivo, portapapeles, notificación); `Esc` cancela sin guardar; wrapper `~/.config/hypr/scripts/screenshot-area.sh` |
| `SUPER + CTRL + Supr (Delete)` | Captura de área + anotación: `slurp` + `grim` a un temporal y editor **swappy** (flechas, texto, difuminado); `Ctrl+S` guarda en `~/Imágenes/Capturas de pantalla/` y `Ctrl+C` copia al portapapeles; wrapper `screenshot.sh annotate` |
| `Fn + F11` (ASUS) | Captura de **área**: la tecla de captura del portátil emite `KEY_SELECTIVE_SCREENSHOT` (`Asus WMI hotkeys`) → `XF86SelectiveScreenshot`; funciona aunque queden Super/Shift pulsados (`ignore_mods`). El firmware también envía `Super+Shift+S`, que se ignora para no mover la ventana al scratchpad; wrapper `~/.config/hypr/scripts/screenshot.sh area` |
| `SHIFT + F12` | OCR de un área: `slurp` + `grim` + `tesseract`, copia el texto al portapapeles y muestra el resultado en el OSD; idiomas en `~/.config/quickshell/state/ocr.conf` (`OCR_LANG` los fuerza); wrapper `~/.config/hypr/scripts/ocr-area.sh` |
| `SUPER + R` | Grabar/parar con wf-recorder (monitor con el foco, audio por defecto) → `~/Vídeos/Grabaciones de la pantalla/rec-<fecha-hora>.mp4` (carpeta XDG de vídeos, la misma que usaba GNOME); wrapper `~/.local/bin/screen-record.sh` con PID en `/tmp/osu-rec.pid`; al parar espera a finalizar el MP4 antes de notificar. Mientras grabas se muestra un indicador REC arriba a la derecha (`RecorderOSD.qml`) |

> El bind de monitor completo usa `shot_key` sin `mainMod`: por eso es `Delete`
> a secas. `SUPER+Delete` y `SHIFT+Delete` están duplicados en `keybinds.lua`
> y ambos hacen la captura de área.

## Cámara (webcam)

| Atajo | Acción |
| --- | --- |
| `SUPER + C` | Vista previa flotante de la webcam — `mpv` (toggle: repetir el atajo cierra la ventana) |

> Con la ventana abierta se controla todo desde dentro (script `camera-mpv.lua`):
> **`s`** = foto → `~/Imágenes/Camera/<fecha-hora>.jpg`;
> **`r`** = grabar/parar → `~/Vídeos/Camera/<fecha-hora>.mp4` (H.264).
> Wrapper `~/.config/hypr/scripts/camera.sh`: captura V4L2 directa con `mpv`
> (sin paquetes extra). La webcam solo admite un lector a la vez, así que `mpv`
> es el único que accede al dispositivo: graba a un FIFO y un `ffmpeg` de fondo
> reencoda a H.264. Autodetecta `/dev/video0`; se puede forzar con `CAMERA_DEVICE`
> y ajustar `CAMERA_SIZE` (1280x720).

## Utilidades

| Atajo | Acción |
| --- | --- |
| `SUPER + V` | Historial del portapapeles — launcher de Quickshell en modo clipboard (`qs ipc call launcher clipboard`), con el historial de cliphist |
| `SUPER + X` | Cambiar al siguiente layout de teclado |
| `SUPER + SHIFT + D` | Alternar tema claro/oscuro (`theme.py toggle`) |
| `SUPER + SHIFT + C` | Selector de color — ColorPicker de Quickshell (`qs ipc call colorpicker toggle`) |
| `SUPER + P` | Selector de color — el mismo ColorPicker de Quickshell (alias) |
| `SUPER + SHIFT + P` | Luz nocturna on/off — `~/.config/hypr/scripts/nightlight-toggle.sh` (hyprsunset 0.4.0; 4000 K por defecto, temperatura compartida con Ajustes → Display y guardada; `NIGHTLIGHT_TEMP` la fuerza al activar) |
| `SUPER + O` | Menú de opacidad (wofi): la primera entrada cambia el ámbito (**ventana activa**, por defecto, o **todas las ventanas**) y las demás aplican un preset. La ventana activa se ajusta al instante (sin recargar); el ámbito global se guarda en `~/.local/state/hypr/opacity.lua` y recarga Hyprland. Toggle: repetir el atajo cierra el menú |
| `SUPER + ALT + O` | Launcher de Quickshell en modo opacidad (`qs ipc call launcher opacity`) |
| `SUPER + SHIFT + O` | Ciclo de opacidad de la **ventana activa**: 100 → 90 → 80 → 70 → 60 → 50 → 40 → 100 % (`opacity.sh window-cycle`), sin abrir menú |
| `SUPER + W` | Fondos de pantalla — selector de Quickshell (`modules/wallpapers`, vía `~/.local/bin/wallpaper-picker.sh`) |
| `SUPER + I` | Ajustes de Quickshell (`qs ipc call settings toggle`): panel upstream con System, Audio, Display, Keybinds, Themes, Bar, Appearance, Side Panel, Launcher, Widgets, Input, Network, Bluetooth, Storage y Updates. Sin Power, Monitors, Configs ni CPU MODE |
| `SUPER + ALT + C` | Tareas y recordatorios — widget Todo de Quickshell (toggle) |
| `SUPER + SHIFT + T` | Tareas y recordatorios — el mismo widget Todo (atajo fijo): tareas con recordatorio (`30s`, `45m`, `2h`, `1d`, `14:30`, `tomr 9am`…), avisa con `notify-send` |
| `SUPER + SHIFT + M` | Panel de medios — MediaOSD de Quickshell (carátula, controles, cava; cualquier reproductor MPRIS) |
| `SUPER + SHIFT + N` | Panel de notificaciones — Quickshell: toasts, historial persistente, No Molestar y sonido |
| `SUPER + M` | Silenciar/desilenciar el micrófono por defecto y actualizar el indicador del OSD |
| `SUPER + ALT + W` | Fondo aleatorio — elige una imagen de `~/Imágenes/Wallpapers`; actualiza la imagen y el fondo de bloqueo/login, pero no recolorea el tema; `random-wallpaper.sh` |
| `SUPER + SHIFT + E` | Menú de energía — PowerMenu de Quickshell (apagar, reiniciar, suspender, cerrar sesión, hibernar) con estado propio; el icono de encendido de la barra abre el mismo menú |
| `SUPER + SHIFT + Tab` | Bloquear la pantalla — lock de Quickshell (`qs ipc call lock lock`) |
| `SUPER + Tab` | Alternar entre el escritorio actual y el anterior utilizado |
| `SUPER + ALT + Tab` | Alternar entre la ventana actual y la anterior (equivale a `focuscurrentorlast`) |
| `SUPER + SHIFT + W` | Mostrar/ocultar la barra de Quickshell (`qs ipc call bar toggle`) |
| `SUPER + teclado numérico −` | Zoom del cursor −0.3 (repetible; bind por keycode, funciona en cualquier layout) |
| `SUPER + teclado numérico +` | Zoom del cursor +0.3 (repetible; bind por keycode, funciona en cualquier layout) |

## Barra de Quickshell

La barra activa es la de Quickshell (arriba por defecto; posición, estilo y
módulos se cambian en Ajustes → Bar). Sus iconos abren:

| Acción | Resultado |
| --- | --- |
| Clic en el icono de notificaciones | Panel de notificaciones; el badge muestra el número de notificaciones |
| Clic derecho en notificaciones | Activar/desactivar No Molestar |
| Clic en el icono de Ajustes | Abrir Ajustes (`qs ipc call settings toggle`) |
| Clic en el icono de encendido | Menú de energía; clic derecho abre Ajustes → Apariencia |
| Tooltip de la batería | Porcentaje, estado de carga y tiempo restante (UPower) |

## Fallback legacy

El shell Quickshell upstream es el activo. Waybar, wofi y el shell QML legacy
solo se usan como emergencia; no se arrancan automáticamente.

| Atajo | Acción |
| --- | --- |
| `SUPER + ALT + SHIFT + F12` | `~/.local/bin/gui-switch.sh legacy`: para el shell Quickshell, arranca el shell QML legacy y Waybar (a través de `waybar-start.sh`) |
| `SUPER + ALT + SHIFT + F11` | `~/.local/bin/gui-switch.sh new`: vuelve al shell Quickshell upstream y para Waybar |

- En el fallback, Waybar sustituye a la barra de Quickshell y wofi vuelve a
  actuar como lanzador/menús. El puente `waybar-ipc-shim.py` mantiene los clics
  de workspace de Waybar funcionando con Hyprland 0.55 (ver
  [`docs/waybar-hyprland-lua-shim.md`](../../docs/waybar-hyprland-lua-shim.md)).
- `hyprlock` sigue instalado solo para recuperación manual: ejecuta `hyprlock`
  desde una terminal o TTY si el lock de Quickshell fallara. No tiene atajo
  propio; `SUPER+SHIFT+Tab` siempre usa el lock de Quickshell.

## Notas y avisos

Estado tras la revisión de `keybinds.lua` con Hyprland 0.55.2 (config Lua):

1. **Binds por keycode y `hyprctl`**: los atajos por keycode (`code:82/86` del zoom del numpad) funcionan con cualquier layout, pero `hyprctl binds -j` los muestra con el campo `key` vacío; en `hyprctl binds` (salida normal) aparecen como `SUPER + code:82`, etc.
2. **Notificación de capturas (quickshell)**: si el shell está arrancando, `qs ipc call screenshot notify` puede responder `Not ready to accept queries yet.`; el bind lo tolera (`|| true`) y la captura + copiado no se ven afectados.
3. **Grabadora**: `gpu-screen-recorder` no está empaquetado en Debian; se usa `wf-recorder` extraído manualmente en `~/.local/opt/wf-recorder` y el wrapper `~/.local/bin/screen-record.sh` (sin sudo, con las libs ffmpeg/pulse del sistema). Los vídeos van a `$(xdg-user-dir VIDEOS)/Grabaciones de la pantalla` (`~/Vídeos/Grabaciones de la pantalla/`), no a `~/Videos`; si la grabación no arranca o no genera fichero, la notificación lo indica y el log está en `/tmp/wf-recorder.log`.
4. **Teclas de brillo**: Fn+F4/Fn+F5 llegan por el dispositivo ACPI **Video Bus** (no por el teclado interno); antes de añadir los binds no había nada escuchándolas y no hacían nada. El brillo se ajusta con `brightnessctl` (`intel_backlight`, 5 % por pulsación) y también funciona con la pantalla bloqueada (`locked`).
5. **Utilidades instaladas**: `hyprpicker` 0.4.7 y `hyprsunset` 0.4.0
   están instalados (binarios en `/usr/bin/hyprpicker` y `/usr/bin/hyprsunset`);
   el ColorPicker de Quickshell usa `hyprpicker` por debajo.
6. **Capturas de área y overlay de `slurp`**: la guía de selección usa blanco
   translúcido sobre un velo oscuro (sin tinte rojo). Tras soltar la selección,
   `screenshot.sh` espera 200 ms antes de lanzar `grim`; sin esa espera,
   Hyprland todavía conserva el último frame con el overlay de `slurp` y la
   captura sale con el borde de la selección incrustado.
7. **Opacidad por ventana**: `SUPER+O` aplica el preset elegido al ámbito que
   muestra la primera entrada del menú («ventana activa», por defecto, o «todas
   las ventanas»; seleccionarla cambia de ámbito). En la ventana activa se aplica
   en caliente con `hl.dsp.window.set_prop` (Hyprland 0.55 ya no acepta
   `hyprctl setprop` como petición directa). Se fijan `opacity` y
   `opacity_inactive` para que la transparencia se mantenga al perder el foco, y
   no se modifica la configuración; el ajuste dura hasta cerrar esa ventana. Una
   ventana a pantalla completa sigue opaca, igual que con la regla global. El
   ámbito global se guarda en `~/.local/state/hypr/opacity.lua` (lo lee
   `rules.lua` al cargar, así sobrevive a install/update), se aplica también a
   las ventanas que ya tenían una opacidad propia y recarga Hyprland. Sin
   ventana activa, el menú aplica directamente el ámbito global. El resto de
   comandos (`window`, `global`, `window-step`, `window-cycle`, `reset`,
   `status`) están en `opacity.sh --help`.
