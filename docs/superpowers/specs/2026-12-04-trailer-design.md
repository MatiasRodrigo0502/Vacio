# Tráiler de Vacío — diseño

**Fecha:** 2026-12-04. **Pedido por Matías:** «crea un tráiler del juego, descarga lo que
necesites y edítalo para que quede bien profesional». Es **para presentarlo en clase**.

## Para qué y para quién

Se proyecta en el aula delante de los compañeros y el profesor. Tiene que verse como el
tráiler de un juego de verdad y, a la vez, **dejar claro todo lo que hemos construido**
(Matías eligió esta opción frente a un tráiler que solo vende el juego).

- **Objetivo:** en unos 90 s, emocionar y contar las piezas del juego con rótulos.
- **No es:** un tutorial, una demo jugada ni un repaso técnico con código.
- **Sería un fracaso si:** los rótulos no se leen desde el fondo del aula, el sonido
  satura en los altavoces, se ven errores o la interfaz de depuración (F1, estadísticas),
  o parece una grabación de pantalla con cortes al azar.

## Enfoques considerados

- **A. Elegido: tomas y rótulos dentro de Godot, mezcla final con ffmpeg.** Una escena
  «director» monta cada toma con el juego de verdad y la juega con un guion. Encima
  van los rótulos animados con los colores de la portada. Se graba con el modo película
  de Godot (`--write-movie`), que da 60 FPS exactos y el mismo resultado cada vez. ffmpeg
  pone la música y los golpes de sonido y codifica a `.mp4`.
- B. Tomas en Godot y rótulos con ffmpeg: más rápido, pero los rótulos quedan planos.
- C. Jugar y grabar la pantalla: depende de que alguien juegue cada toma y va contra la
  regla del proyecto de capturar solo desde dentro del juego.

## Formato

- `.mp4`, H.264 + AAC, **1920 × 1080 a 60 FPS**: se abre en cualquier ordenador del
  instituto. Duración ~90 s.
- Rótulos grandes (el texto principal a ≥ 72 px en 1080p), cortos (≤ 5 palabras) y en
  pantalla ≥ 1,5 s.
- Sonido normalizado por volumen (unos −14 LUFS), sin picos por encima de −1 dB.
- Sin HUD de depuración ni estadísticas. El HUD normal del juego, sí: es parte del juego.

## Guion (orientativo: el ritmo final se ajusta al montar)

| Tiempo | Toma | Rótulo |
|---|---|---|
| 0:00–0:06 | Negro, retumbo; aparece el texto | «Un proyecto de 2.º de DAM» |
| 0:06–0:12 | Vídeo de la portada (el mago oscuro en el bosque) | — |
| 0:12–0:24 | Cuatro tomas rápidas, una por zona del castillo (calabozos, cloacas, cripta, trono) | «12 pisos. Un castillo maldito.» |
| 0:24–0:38 | Los cuatro magos, cada uno con su especial: meteoro, burbuja, veneno, agujero negro | «4 magos» y el nombre de cada uno |
| 0:38–0:46 | Peleas: gólems, vigías, murciélagos; puertas que se cierran | «Salas generadas, enemigos por capa» |
| 0:46–0:52 | Sala secreta: la pared que se rompe, el cofre y la ruleta | «Salas secretas» |
| 0:52–0:58 | Cinemática del gacha (una S+) y una mítica | «Gacha de skins y armas» |
| 0:58–1:03 | Misiones, cuentas y ranking (pantallas del menú) | «Misiones, cuentas y ranking» |
| 1:03–1:08 | Varios magos en la misma sala | «Cooperativo en red local» |
| 1:08–1:22 | El Corazón del Núcleo: nova, aliento de fuego, fases | «El jefe final te espera» |
| 1:22–1:26 | Tarjeta de sistemas | «Windows · Linux · Android · Web» |
| 1:26–1:32 | Título «VACÍO», curso y equipo (sin versión: Matías lo pidió al montar) | «Yaser · Daniel · Matías» |

Música: la del propio juego (portada → superficie/profundo → jefe → victoria), unida con
fundidos. Golpes de sonido en los cortes fuertes («whoosh», «boom»), sintetizados con
`herramientas/sintesis.py`.

## Lo decidido

- Todo el material visual sale del juego. Nada de grabar la pantalla.
- Música y efectos: los nuestros, sin problemas de licencia.
- Los scripts del tráiler van en `herramientas/trailer/`, con `.gdignore` donde haga
  falta para que no entren en el `.exe`. El vídeo final, en `build/trailer/`, fuera de git.
- **Descargas** (con permiso de Matías antes de bajarlas):
  - ffmpeg, que en este ordenador no está; con `pip install imageio-ffmpeg`, como en el
    ordenador de Matías.
  - Una tipografía de rótulos de licencia libre (OFL) que encaje con un castillo
    maldito, por ejemplo Cinzel, de Google Fonts. Va en el tráiler, no en el juego.
- El cooperativo se enseña con varios magos en la misma partida (por ejemplo, con
  `MagoRemoto` controlados por el guion), no con dos juegos en red: en el vídeo se ve igual.
- El jugador del guion es invencible donde haga falta, sin que se vea ninguna marca de
  depuración.
- No toca lo guardado de nadie: `Coleccion.usar_archivo`, `Misiones.usar_archivo`,
  `Cuentas.usar_base` y `APPDATA`/`LOCALAPPDATA` apuntando a una carpeta temporal.

## Lo que queda al constructor

- El orden exacto y el ritmo de los cortes, ajustados a la música.
- Qué sala concreta y qué semilla dan la mejor toma de cada cosa.
- Las animaciones de los rótulos (entrada, brillo, salida), dentro de la paleta de la
  portada.
- Cómo se dibujan las transiciones (fundido a negro, destello, corte seco).
