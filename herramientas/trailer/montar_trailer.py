"""Monta el tráiler: une las tomas grabadas, pone la música del juego, los golpes y el
sonido de las tomas, iguala el volumen y lo deja en build/trailer/vacio_trailer.mp4.

    py herramientas/trailer/montar_trailer.py

Antes: grabar_trailer.py (las tomas) y golpes_trailer.py (los golpes).

Todo el ritmo está en MONTAJE: cada plano es un trozo de una toma (`desde`, en segundos
de la toma, y `dura`), cómo entra (corte seco, fundido desde negro o destello) y qué
golpe lleva. La música va por tramos en MUSICA, con el segundo del tráiler en que entra
cada canción. Cambiar el ritmo es tocar estas dos listas y volver a montar, sin grabar.

El sonido de las tomas (los disparos, los golpes del juego) va por debajo de la música:
en un tráiler la música manda. Al final, loudnorm lo deja a −14 LUFS y −1 dBTP, que se
oye fuerte y sin saturar en los altavoces de un aula.
"""

import os
import shutil
import subprocess
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
PROYECTO = os.path.dirname(os.path.dirname(AQUI))
TRAILER = os.path.join(PROYECTO, "build", "trailer")
TOMAS = os.path.join(TRAILER, "tomas")
SONIDO = os.path.join(TRAILER, "sonido")
MUSICA_JUEGO = os.path.join(PROYECTO, "assets", "sonido", "musica")
SALIDA = os.path.join(TRAILER, "vacio_trailer.mp4")
FFMPEG_WINGET = ("C:/Users/maste/AppData/Local/Microsoft/WinGet/Packages/"
                 "Gyan.FFmpeg.Essentials_Microsoft.Winget.Source_8wekyb3d8bbwe/"
                 "ffmpeg-9.0.2-essentials_build/bin/ffmpeg.exe")

# entrada: «corte», «fundido» (desde negro) o «destello» (desde blanco).
# golpe: «boom» al empezar el plano; «whoosh» y «subida» acaban justo al empezarlo.
MONTAJE = [
    {"toma": "negro_intro", "desde": 0.0, "dura": 4.6},
    {"toma": "portada", "desde": 0.5, "dura": 5.0, "entrada": "fundido"},
    {"toma": "cartel_pisos", "desde": 0.0, "dura": 2.4, "entrada": "destello", "golpe": "boom"},
    {"toma": "zona_calabozos", "desde": 1.5, "dura": 3.0},
    {"toma": "zona_cloacas", "desde": 1.5, "dura": 3.0},
    {"toma": "zona_cripta", "desde": 1.5, "dura": 3.0},
    {"toma": "zona_trono", "desde": 1.5, "dura": 3.0},
    {"toma": "cartel_magos", "desde": 0.0, "dura": 2.4, "entrada": "destello", "golpe": "boom"},
    {"toma": "mago_oscuro", "desde": 2.2, "dura": 3.6, "golpe": "whoosh"},
    {"toma": "mago_rojo", "desde": 2.2, "dura": 3.6, "golpe": "whoosh"},
    {"toma": "mago_blanco", "desde": 2.0, "dura": 3.6, "golpe": "whoosh"},
    {"toma": "mago_verde", "desde": 2.2, "dura": 3.6, "golpe": "whoosh"},
    {"toma": "pelea", "desde": 1.5, "dura": 4.0, "entrada": "destello", "golpe": "boom"},
    {"toma": "secreta", "desde": 1.6, "dura": 3.0},
    {"toma": "secreta", "desde": 6.5, "dura": 3.0},
    {"toma": "gacha", "desde": 0.5, "dura": 3.5, "golpe": "whoosh"},
    {"toma": "gacha", "desde": 8.5, "dura": 4.0},
    {"toma": "ranking", "desde": 0.5, "dura": 3.5, "golpe": "whoosh"},
    {"toma": "misiones", "desde": 0.5, "dura": 2.5},
    {"toma": "cooperativo", "desde": 1.5, "dura": 4.5, "golpe": "whoosh"},
    {"toma": "jefe", "desde": 2.5, "dura": 10.0, "entrada": "fundido", "golpe": "boom"},
    {"toma": "sistemas", "desde": 0.0, "dura": 3.6, "entrada": "fundido", "golpe": "subida"},
    {"toma": "titulo", "desde": 0.0, "dura": 7.0, "golpe": "boom"},
]

# (canción, desde qué plano suena, hasta qué plano (excluido), volumen en dB).
# El primer plano (la tarjeta en negro) lleva solo el retumbo.
MUSICA = [
    ("portada", 1, 2, -3.0),
    ("profundo", 2, 20, -2.0),
    ("jefe", 20, 21, -1.0),
    ("victoria", 22, 23, -1.0),
]

VOLUMEN_TOMAS_DB = -12.0
VOLUMEN_GOLPES_DB = {"boom": -2.0, "whoosh": -8.0, "subida": -6.0}
FUNDIDO = 0.5
DESTELLO = 0.3
LARGO_GOLPE = {"whoosh": 0.9, "subida": 3.0}


def ffmpeg() -> str:
    return os.environ.get("FFMPEG") or shutil.which("ffmpeg") or FFMPEG_WINGET


def inicios() -> list:
    """Segundo del tráiler en que empieza cada plano."""
    t = 0.0
    lista = []
    for plano in MONTAJE:
        lista.append(t)
        t += plano["dura"]
    return lista + [t]


def orden() -> list:
    empiezan = inicios()
    total = empiezan[-1]
    entradas = []
    filtros = []

    def entrada(*args) -> int:
        entradas.extend(args)
        return sum(1 for a in entradas if a == "-i") - 1

    # Imagen y sonido de cada plano, ya del mismo formato para unirlos con concat.
    pares = []
    for k, plano in enumerate(MONTAJE):
        i = entrada("-i", os.path.join(TOMAS, plano["toma"] + ".avi"))
        recorte = f"trim=start={plano['desde']}:duration={plano['dura']},setpts=PTS-STARTPTS"
        video = f"[{i}:v]{recorte},fps=60,scale=1920:1080,setsar=1,format=yuv420p"
        tipo = plano.get("entrada", "corte")
        if tipo == "fundido":
            video += f",fade=t=in:st=0:d={FUNDIDO}"
        elif tipo == "destello":
            video += f",fade=t=in:st=0:d={DESTELLO}:color=white"
        filtros.append(video + f"[v{k}]")
        filtros.append(f"[{i}:a]atrim=start={plano['desde']}:duration={plano['dura']},asetpts=PTS-STARTPTS,aresample=48000,aformat=channel_layouts=stereo,"
                       f"volume={VOLUMEN_TOMAS_DB}dB[a{k}]")
        pares.append(f"[v{k}][a{k}]")
    filtros.append("".join(pares) + f"concat=n={len(MONTAJE)}:v=1:a=1[imagen][tomas]")

    # La música, por tramos que se funden entre sí.
    capas = ["[tomas]"]
    for n, (cancion, primero, ultimo, db) in enumerate(MUSICA):
        i = entrada("-stream_loop", "-1", "-i", os.path.join(MUSICA_JUEGO, cancion + ".wav"))
        empieza = empiezan[primero]
        largo = empiezan[ultimo] - empieza + FUNDIDO
        filtros.append(f"[{i}:a]atrim=duration={largo},asetpts=PTS-STARTPTS,aresample=48000,"
                       f"aformat=channel_layouts=stereo,volume={db}dB,"
                       f"afade=t=in:d=0.3,afade=t=out:st={largo - FUNDIDO}:d={FUNDIDO},"
                       f"adelay={int(empieza * 1000)}:all=1[m{n}]")
        capas.append(f"[m{n}]")

    # Los golpes y el retumbo del principio.
    sueltos = [("retumbo", 0.0, -4.0)]
    for k, plano in enumerate(MONTAJE):
        golpe = plano.get("golpe")
        if golpe:
            cuando = empiezan[k] - LARGO_GOLPE.get(golpe, 0.0)
            sueltos.append((golpe, max(0.0, cuando), VOLUMEN_GOLPES_DB[golpe]))
    for n, (nombre, cuando, db) in enumerate(sueltos):
        i = entrada("-i", os.path.join(SONIDO, nombre + ".wav"))
        filtros.append(f"[{i}:a]aresample=48000,aformat=channel_layouts=stereo,volume={db}dB,"
                       f"adelay={int(cuando * 1000)}:all=1[g{n}]")
        capas.append(f"[g{n}]")

    # normalize=0: amix no baja cada capa por cuántas hay; el volumen lo pone loudnorm.
    filtros.append("".join(capas) + f"amix=inputs={len(capas)}:duration=first:normalize=0,"
                   f"atrim=duration={total},afade=t=out:st={total - 1.5}:d=1.5,"
                   "loudnorm=I=-14:TP=-1.5:LRA=11,aresample=48000[sonido]")
    filtros.append(f"[imagen]fade=t=out:st={total - 1.0}:d=1.0[final]")

    return [ffmpeg(), "-y", "-v", "error", "-stats", *entradas,
            "-filter_complex", ";".join(filtros), "-map", "[final]", "-map", "[sonido]",
            "-c:v", "libx264", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p",
            "-r", "60", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", SALIDA]


def main() -> int:
    faltan = sorted({p["toma"] for p in MONTAJE if not os.path.exists(os.path.join(TOMAS, p["toma"] + ".avi"))})
    if faltan:
        print("Faltan tomas (grabar_trailer.py):", ", ".join(faltan))
        return 1
    print(f"Montando {len(MONTAJE)} planos, {inicios()[-1]:.1f} s...")
    return subprocess.run(orden()).returncode


if __name__ == "__main__":
    sys.exit(main())
