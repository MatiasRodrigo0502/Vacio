"""Graba las tomas del tráiler con el modo película de Godot.

Uso:
    py herramientas/trailer/grabar_trailer.py            # todas las del montaje
    py herramientas/trailer/grabar_trailer.py jefe gacha # solo esas

Cada toma es una ejecución aparte de herramientas/trailer/trailer.tscn con
`-- --toma=<id>`: así una toma que falla no estropea las demás y se puede repetir sola.
Sale en build/trailer/tomas/<id>.avi (MJPEG + sonido del juego).

Por qué así:
- `--write-movie` con `--fixed-fps 60`: Godot avanza el juego 1/60 s por fotograma
  aunque el ordenador tarde más en pintarlo. Sale fluido y cada vez igual.
- APPDATA y LOCALAPPDATA apuntan a build/trailer/datos: user:// queda ahí, así que
  grabar no toca las monedas, cuentas, partidas ni ajustes de quien lo lanza.
- override.cfg solo mientras graba: la ventana a 1920 x 1080 y la calidad del MJPEG
  más alta (0,75 de serie deja bloques en los degradados morados). No se puede pasar
  por la línea de comandos, y en project.godot cambiaría el proyecto para todos.
"""

import os
import subprocess
import sys
import time

AQUI = os.path.dirname(os.path.abspath(__file__))
PROYECTO = os.path.dirname(os.path.dirname(AQUI))
SALIDA = os.path.join(PROYECTO, "build", "trailer")
TOMAS = os.path.join(SALIDA, "tomas")
DATOS = os.path.join(SALIDA, "datos")
GODOT = os.environ.get("GODOT_BIN", "C:/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe")
OVERRIDE = os.path.join(PROYECTO, "override.cfg")
# Más de lo que dura la toma más larga: si se cuelga, no se queda abierta para siempre.
LIMITE_SEGUNDOS = 240


def version() -> str:
    """La última versión publicada, para la tarjeta del título («0.91»)."""
    try:
        etiqueta = subprocess.run(["git", "describe", "--tags", "--abbrev=0"], cwd=PROYECTO,
                                  capture_output=True, text=True, check=True).stdout.strip()
        return etiqueta.lstrip("v")
    except (subprocess.CalledProcessError, FileNotFoundError):
        return ""


def grabar(toma: str) -> bool:
    os.makedirs(TOMAS, exist_ok=True)
    os.makedirs(DATOS, exist_ok=True)
    destino = os.path.join(TOMAS, toma + ".avi")
    if os.path.exists(destino):
        os.remove(destino)
    entorno = dict(os.environ, APPDATA=DATOS, LOCALAPPDATA=DATOS)
    orden = [GODOT, "--path", PROYECTO, "--write-movie", destino, "--fixed-fps", "60",
             "res://herramientas/trailer/trailer.tscn",
             "--", "--toma=" + toma, "--version=" + version()]
    inicio = time.time()
    try:
        hecho = subprocess.run(orden, env=entorno, capture_output=True, text=True,
                               encoding="utf-8", errors="replace", timeout=LIMITE_SEGUNDOS)
        salida = hecho.stdout + hecho.stderr
    except subprocess.TimeoutExpired as e:
        salida = (e.stdout or "") + (e.stderr or "") if isinstance(e.stdout, str) else ""
        print(f"[{toma}] se ha colgado: más de {LIMITE_SEGUNDOS} s")
        return False
    with open(os.path.join(TOMAS, toma + ".log"), "w", encoding="utf-8") as registro:
        registro.write(salida)
    errores = [linea for linea in salida.splitlines() if "ERROR" in linea]
    bien = os.path.exists(destino) and not errores
    estado = "bien" if bien else "MAL"
    print(f"[{toma}] {estado} en {time.time() - inicio:.0f} s")
    for linea in errores[:10]:
        print("   ", linea)
    return bien


def main() -> int:
    tomas = sys.argv[1:]
    if not tomas:
        sys.path.insert(0, AQUI)
        from montar_trailer import MONTAJE  # noqa: E402 (solo hace falta aquí)
        tomas = list(dict.fromkeys(plano["toma"] for plano in MONTAJE))
    with open(OVERRIDE, "w", encoding="utf-8") as ajuste:
        # 1920 x 1080 de verdad: el modo pelicula graba al tamano del viewport del
        # proyecto (con --resolution seguia en 1152 x 648). Para que el juego se vea
        # igual que siempre (mismo HUD, misma camara), la escala del estirado lo
        # compensa: 1920 / 1,6667 = 1152. Sin bordes, para que la ventana quepa
        # entera en una pantalla de 1080 (con la barra del titulo se recortaba).
        ajuste.write("[display]\n\nwindow/size/viewport_width=1920\n"
                     "window/size/viewport_height=1080\n"
                     "window/size/borderless=true\n"
                     "window/stretch/scale=1.6666667\n\n"
                     "[editor]\n\nmovie_writer/mjpeg_quality=0.95\n")
    try:
        fallos = [t for t in tomas if not grabar(t)]
    finally:
        os.remove(OVERRIDE)
    if fallos:
        print("Han fallado:", ", ".join(fallos))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
