"""Los golpes de sonido del tráiler, sintetizados con herramientas/sintesis.py como los
efectos del juego: así no hace falta bajar nada ni mirar licencias.

    py herramientas/trailer/golpes_trailer.py   → build/trailer/sonido/*.wav

- boom: el golpe grave de los cortes fuertes (un tono que cae a lo sub, ruido y sala).
- whoosh: el soplo que sube justo antes de un corte.
- subida: tres segundos que crecen hasta el título.
- retumbo: el fondo grave de la tarjeta del principio.

Van a −1 dB de pico: el montaje los baja a su sitio y loudnorm iguala el total.
"""

import os
import random
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(AQUI))

from sintesis import (adsr, banda, barrido, golpe, guardar_wav, medir, normalizar,  # noqa: E402
                      paso_bajo, reverberacion, ruido, saturar, sumar, vacio)

SR = 44100
SALIDA = os.path.join(os.path.dirname(os.path.dirname(AQUI)), "build", "trailer", "sonido")


def mezcla(*capas):
    largo = max(len(x) for x, _ in capas)
    total = vacio(largo)
    for x, ganancia in capas:
        sumar(total, x, 0, ganancia)
    return total


def boom(azar):
    n = int(2.6 * SR)
    caida = golpe(barrido(70, 26, 2.4, SR, curva=1.6), SR, 0.002, 1.6)
    pegada = golpe(paso_bajo(ruido(int(0.5 * SR), azar), SR, lambda t: 3800 * (1 - t) ** 3 + 120), SR, 0.001, 7.0)
    cola = golpe(paso_bajo(ruido(n, azar), SR, 180), SR, 0.01, 2.2)
    return reverberacion(saturar(mezcla((caida, 1.0), (pegada, 0.7), (cola, 0.5)), 1.8), SR, 0.3, 0.9)


def whoosh(azar):
    n = int(0.9 * SR)
    soplo = banda(ruido(n, azar), SR, lambda t: 300 + 4200 * t ** 1.7, 2.5)
    # Crece y se corta de golpe: el corte de imagen cae justo al final.
    return adsr(soplo, SR, 0.85, 0.0, 1.0, 0.04)


def subida(azar):
    n = int(3.0 * SR)
    soplo = banda(ruido(n, azar), SR, lambda t: 200 + 3000 * t ** 2, 3.0)
    tono = barrido(110, 440, 3.0, SR, "sierra", curva=2.0)
    tono = paso_bajo(tono, SR, lambda t: 400 + 2600 * t)
    return adsr(mezcla((soplo, 0.8), (tono, 0.35)), SR, 2.9, 0.0, 1.0, 0.03)


def retumbo(azar):
    n = int(5.0 * SR)
    grave = adsr(barrido(42, 36, 5.0, SR, "triangulo"), SR, 1.2, 0.0, 1.0, 1.5)
    aire = adsr(paso_bajo(ruido(n, azar), SR, 140), SR, 1.5, 0.0, 1.0, 1.5)
    return reverberacion(mezcla((grave, 1.0), (aire, 0.6)), SR, 0.35, 0.9)


def main():
    os.makedirs(SALIDA, exist_ok=True)
    for nombre, hacer in (("boom", boom), ("whoosh", whoosh), ("subida", subida), ("retumbo", retumbo)):
        x = normalizar(hacer(random.Random(nombre)), -1.0)
        guardar_wav(os.path.join(SALIDA, nombre + ".wav"), x, SR)
        print(nombre, medir(x, SR))


if __name__ == "__main__":
    main()
