# Tráiler

El tráiler para presentar Vacío en clase (pedido por Matías el 2026-12-04). Diseño y plan
en `docs/superpowers/`.

1. `py herramientas/trailer/grabar_trailer.py [toma ...]`: graba cada toma con el modo
   película de Godot en `build/trailer/tomas/<toma>.avi` (sin nombres, todas las del
   montaje). No toca lo guardado: `user://` va a `build/trailer/datos/`.
2. `py herramientas/trailer/montar_trailer.py`: une las tomas con la música y los golpes en
   `build/trailer/vacio_trailer.mp4`.

Las tomas están en `DirectorTrailer.TOMAS` (`director_trailer.gd`); el orden, las
transiciones y la música, en `MONTAJE` (`montar_trailer.py`). Nada de esta carpeta entra
en los ejecutables (`exclude_filter` de los presets).

Necesita ffmpeg (`winget install Gyan.FFmpeg.Essentials`, o `FFMPEG` en el entorno) y
`GODOT_BIN` si Godot no está en `C:/Tools/Godot/`. La letra de los rótulos es Cinzel
(`fuentes/`, licencia OFL).
