# Misiones y cambio de monedas — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Un cambio de 1000 monedas por 5 diamantes en el gacha, y 3 misiones diarias y 3 semanales que dan diamantes y se cobran con «Reclamar».

**Architecture:** Cada misión es un `.tres` (`Mision`) en `resources/misiones/{diarias,semanales}/`. El autoload `Misiones` elige 3 de cada carpeta con una semilla sacada de la fecha, lleva el progreso y lo guarda en `user://misiones.cfg`. Un nodo `ContadorMisiones`, que crea Principal junto a `RegistroPartida`, se engancha a las señales que ya existen y le avisa. El cambio es un recurso `CambioMoneda` y una pestaña del `PanelGacha`.

**Tech Stack:** Godot 4.7.2, GDScript, todo en español. Godot: `$GODOT_BIN` (`C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe`).

**Spec:** `docs/superpowers/specs/2026-12-01-misiones-y-cambio-design.md`

## Global Constraints

- Todo en español: archivos, clases, variables, funciones, nodos y comentarios. Los comentarios explican el porqué.
- Se trabaja en el worktree `C:\Users\maste\Proyectos\Vacio-misiones`, rama `misiones-y-cambio`. **No se toca `main` ni el directorio `C:\Users\maste\Proyectos\Vacio`.**
- Cambio: `monedas = 1000`, `diamantes = 5`, en `resources/gacha/cambio.tres`. Botones *Cambiar ×1* y *Cambiar ×10*.
- Misiones: 3 diarias y 3 semanales. Las diarias cambian a las 00:00 locales; las semanales, el lunes a las 00:00. Se cobran con «Reclamar». Lo no reclamado se pierde al cambiar.
- Las elegidas se guardan al empezar el periodo; solo se vuelve a elegir una cuyo `.tres` falte.
- Cada misión es un `.tres` y su id es el nombre del archivo. Una misión nueva no toca código.
- `Parches` sigue siendo el **primero** de `[autoload]` en `project.godot`; `Misiones` va el último.
- Al listar carpetas, quitar `.remap` del nombre (en el `.exe` exportado `DirAccess` ve `x.tres.remap`). Igual que `Coleccion._listar`.
- Las pruebas no tocan los archivos del usuario: `Coleccion.usar_archivo`, `Misiones.usar_archivo` y `Controles.usar_archivo` con rutas `user://prueba_*.cfg`. Las capturas, con `APPDATA` y `LOCALAPPDATA` en el scratchpad.
- **Cómo se prueba aquí** (no hay framework de tests): cada tarea escribe `prueba_temporal.gd` y `prueba_temporal.tscn` en la raíz del worktree. La escena es un `Node` con el script; el script tiene un vigía (`create_timer(60)` → `quit(1)`), una función `_comprueba(condicion: bool, texto: String)` que imprime `OK texto` o `FALLO texto` y apunta el fallo, y al final imprime `TODO OK` (o `HAY FALLOS`) y sale con `quit(0)` o `quit(1)`. Se ejecuta con `"$GODOT_BIN" --headless --path . res://prueba_temporal.tscn 2>&1`, capturando stdout **y stderr**. Al acabar la tarea se borran `prueba_temporal.gd`, `.tscn` y `.gd.uid` (están en `.gitignore`).
- Antes de cada prueba, `"$GODOT_BIN" --headless --path . --import` para registrar los `class_name` nuevos. El aviso «Detected another project.godot at res://lanzador» es normal.
- Commits: se añade cada archivo por su ruta (nunca `git add -A` ni `git add .`). Mensaje en español que termina con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No se sube nada hasta la tarea 5.

## Review Focus

1. **Juego abierto al pasar la medianoche.** Las misiones cambian a mitad de partida. Lo que se cuenta después va a las nuevas, y el aviso no sale para las viejas. Lo prueba la tarea 2 (`usar_fecha` y luego `contar`).
2. **Domingo a lunes.** El domingo es de la semana del lunes anterior: 2026-12-06 da el periodo semanal `2026-11-30`, y 2026-12-07 da `2026-12-07`. Lo prueba la tarea 2.
3. **Reclamar dos veces** (doble clic, o dos botones). Se cobra una vez. Lo prueban la tarea 2 (el autoload) y la tarea 4 (el panel).
4. **Un `misiones.cfg` viejo o roto,** con ids que ya no existen o con otro periodo. Se vuelve a elegir sin errores. Lo prueba la tarea 2.
5. **Una escena de prueba sin `usar_archivo`** (Principal no cuelga de la raíz) no cuenta nada. Lo prueba la tarea 3.

---

### Tarea 1: Cambio de monedas por diamantes

**Files:**
- Create: `scripts/cambio_moneda.gd`, `resources/gacha/cambio.tres`
- Modify: `scripts/coleccion.gd` (constante y carga junto a `RUTA_GACHA_*`; dos funciones nuevas después de `puede_tirar`)
- Modify: `scripts/panel_gacha.gd` (tercera pestaña en `_cabecera`, al lado de `_boton_armas`)

**Interfaces:**
- Produces:
  - `class_name CambioMoneda extends Resource` con `@export var monedas: int = 1000` y `@export var diamantes: int = 5`.
  - `Coleccion.cambio: CambioMoneda`, cargado de `const RUTA_CAMBIO := "res://resources/gacha/cambio.tres"`.
  - `Coleccion.puede_cambiar(cambio: CambioMoneda, veces: int = 1) -> bool`.
  - `Coleccion.cambiar(cambio: CambioMoneda, veces: int = 1) -> bool`. Quita `monedas * veces` y da `diamantes * veces`, llama a `guardar()` y emite `cambiado`. Devuelve false sin tocar nada si no llega.

- [ ] **Paso 1: Escribir la prueba.** Usa `Coleccion.usar_archivo("user://prueba_cambio.cfg")` y pone `Coleccion.monedas = 2500` y `Coleccion.diamantes = 0`. Comprueba:
  - `Coleccion.cambio.monedas == 1000` y `Coleccion.cambio.diamantes == 5`;
  - `cambiar(cambio, 1)` devuelve true y deja 1500 monedas y 5 diamantes;
  - `puede_cambiar(cambio, 10)` es false, `cambiar(cambio, 10)` devuelve false y todo sigue en 1500 y 5;
  - `cambiar(cambio, 1)` dos veces más: la primera devuelve true y la segunda false. Quedan 500 monedas y 10 diamantes;
  - tras `Coleccion.usar_archivo("user://prueba_cambio.cfg")` (vuelve a cargar), sigue en 500 y 10.
  Al final borra `user://prueba_cambio.cfg` (`DirAccess.remove_absolute(ProjectSettings.globalize_path(...))`).
- [ ] **Paso 2: Ejecutarla y ver que falla** (`Coleccion.cambio` no existe: error de script).
- [ ] **Paso 3: Implementar** `CambioMoneda`, el `.tres` (formato como `resources/gacha/armas.tres`: `[gd_resource type="Resource" script_class="CambioMoneda" load_steps=2 format=3]`) y las dos funciones de `Coleccion`.
- [ ] **Paso 4: Pestaña «Cambio»** en `PanelGacha`. Va en el mismo `ButtonGroup` que *Skins* y *Armas* y con el mismo tamaño (190 × 40). Al elegirla, en lugar de las dos columnas se ve una columna centrada con:
  - lo que hay (el `Monedero` de la cabecera ya lo enseña);
  - el texto «1000 monedas → 5 diamantes», sacado de `Coleccion.cambio`;
  - los botones *Cambiar ×1* y *Cambiar ×10*, con su precio, apagados si `puede_cambiar` es false;
  - una línea de estado («Has cambiado 1000 monedas por 5 diamantes»).

  Al pulsar se llama a `Coleccion.cambiar`, suena `&"gacha_carta"` y se vuelve a mirar si los botones se pueden pulsar (con `Coleccion.cambiado`). Volver a *Skins* o *Armas* deja el panel como estaba.
- [ ] **Paso 5: Ejecutar la prueba y ver `TODO OK`.** Importar de nuevo antes. Después, captura con ventana (`--resolution 1152x648`, APPDATA aislado) del gacha abierto en la pestaña *Cambio*, con 2500 monedas puestas a mano en la prueba. Mirar que cabe y que los botones se leen.
- [ ] **Paso 6: Borrar `prueba_temporal.*` y hacer el commit:**
  ```bash
  git add scripts/cambio_moneda.gd resources/gacha/cambio.tres scripts/coleccion.gd scripts/panel_gacha.gd
  git commit -m "Gacha: cambiar 1000 monedas por 5 diamantes"
  ```
  (más el `scripts/cambio_moneda.gd.uid` que crea Godot, también por su ruta)

### Tarea 2: Las misiones (recurso, autoload y los 14 `.tres`)

**Files:**
- Create: `scripts/mision.gd`, `scripts/misiones.gd`
- Create: `resources/misiones/diarias/*.tres` (8) y `resources/misiones/semanales/*.tres` (6), con la tabla de abajo
- Modify: `project.godot`, `[autoload]`: añadir `Misiones="*res://scripts/misiones.gd"` al final

**Interfaces:**
- Produces (`scripts/mision.gd`): `class_name Mision extends Resource` con:
  - `@export var texto: String`, `@export var evento: StringName`, `@export var enemigos: Array[TipoEnemigo] = []`;
  - `@export var objetivo: int = 1`, `@export var diamantes: int = 0`, `@export var monedas: int = 0`;
  - `func id() -> String`: el nombre del archivo sin extensión;
  - `func cuenta(tipo: TipoEnemigo) -> bool`: true si `enemigos` está vacío o tiene un tipo con el mismo `resource_path`.
- Produces (autoload `Misiones`, **sin** `class_name`):
  - Señales: `signal completada(mision: Mision)` y `signal cambiado`.
  - Constantes: `TIPOS := ["diarias", "semanales"]`, `POR_TIPO := 3`, `ARCHIVO := "user://misiones.cfg"`, `CARPETA := "res://resources/misiones"`.
  - `activas(tipo: String) -> Array[Mision]`.
  - `progreso(m: Mision) -> int`, `completa(m: Mision) -> bool`, `cobrada(m: Mision) -> bool`.
  - `contar(evento: StringName, cuanto: int = 1, tipo_enemigo: TipoEnemigo = null) -> void`. Suma a las activas de los dos tipos con ese `evento` (y, en `matar`, solo si `m.cuenta(tipo_enemigo)`).
  - `llegar_a_piso(numero: int) -> void`. En las de evento `piso`, el progreso pasa a `maxi(progreso, numero)`.
  - `reclamar(m: Mision) -> bool`. Si está completa y sin cobrar, `Coleccion.ganar(m.monedas, m.diamantes)`, la marca cobrada y guarda. Si no, false.
  - `por_reclamar() -> int`.
  - `periodo(tipo: String) -> String`. «YYYY-MM-DD»; en `semanales`, el lunes de esa semana.
  - `segundos_para_cambio(tipo: String) -> int`.
  - `usar_archivo(ruta: String) -> void`, igual que `Coleccion`. `archivo_cambiado() -> bool` dice si se llamó (lo usa la tarea 3).
  - `usar_fecha(fecha: Dictionary) -> void`, para las pruebas: un diccionario como el de `Time.get_datetime_dict_from_system()`; `{}` vuelve al reloj.
  - Ningún método emite `completada` dos veces para la misma misión del mismo periodo.

**Cómo elige** (el algoritmo, que los tests no determinan):
1. Los ids de la carpeta, ordenados alfabéticamente.
2. `RandomNumberGenerator` con `seed = hash("%s|%s" % [tipo, periodo])`. Fisher-Yates con `rng.randi_range`.
3. Se toman los `POR_TIPO` primeros.
4. Si al cargar el periodo guardado es el de hoy, se usan las guardadas. Una que ya no exista se cambia por la siguiente del mismo orden barajado que no esté elegida.
5. Si el periodo cambió, progreso y cobradas de ese tipo se vacían y se elige de nuevo.

Se comprueba el periodo en `activas()`, en `contar()` y con un `Timer` de 5 s (`process_mode = ALWAYS`). Guardado: `Timer` de 1 s, como `Coleccion._guardado`. `reclamar` guarda al momento. En `misiones.cfg` hay una sección por tipo con `periodo`, `elegidas` (ids), `progreso` ({id: n}) y `cobradas` (ids).

**Las 14 misiones.** Los murciélagos, gólems y vigías, en sus tres variantes de `resources/enemigos/*_{corteza,manto,nucleo}.tres`; el jefe, `res://resources/jefes/corazon_nucleo.tres`.

| Archivo | texto | evento | objetivo | enemigos | 💎 |
|---|---|---|---|---|---|
| diarias/murcielagos_100 | Mata 100 murciélagos | matar | 100 | murciélago ×3 | 5 |
| diarias/golems_60 | Mata 60 gólems | matar | 60 | gólem ×3 | 5 |
| diarias/vigias_60 | Mata 60 vigías | matar | 60 | vigía ×3 | 5 |
| diarias/salas_30 | Limpia 30 salas | salas | 30 | — | 5 |
| diarias/piso_6 | Llega al piso 6 | piso | 6 | — | 5 |
| diarias/monedas_500 | Gana 500 monedas jugando | monedas | 500 | — | 5 |
| diarias/secreta_1 | Descubre una sala secreta | secreta | 1 | — | 5 |
| diarias/ventajas_5 | Recoge 5 ventajas | ventajas | 5 | — | 5 |
| semanales/enemigos_1000 | Mata 1000 enemigos | matar | 1000 | (vacío) | 20 |
| semanales/jefe_1 | Vence al Corazón del Núcleo | matar | 1 | jefe | 25 |
| semanales/piso_12 | Llega al piso 12 | piso | 12 | — | 20 |
| semanales/secretas_5 | Descubre 5 salas secretas | secreta | 5 | — | 15 |
| semanales/partidas_10 | Termina 10 partidas | partidas | 10 | — | 15 |
| semanales/monedas_3000 | Gana 3000 monedas jugando | monedas | 3000 | — | 15 |

- [ ] **Paso 1: Escribir la prueba.** Con `Coleccion.usar_archivo("user://prueba_col.cfg")` y `Misiones.usar_archivo("user://prueba_mis.cfg")`, y los dos archivos borrados antes de empezar. Comprueba:
  - Con `usar_fecha({"year":2026,"month":12,"day":1,"hour":10,"minute":0,"second":0})`, `periodo("diarias") == "2026-12-01"` y `periodo("semanales") == "2026-11-30"`.
  - Con el 2026-12-06 (domingo), `"2026-11-30"`; con el 2026-12-07, `"2026-12-07"`.
  - `activas("diarias").size() == 3` y `activas("semanales").size() == 3`, sin repetidas. Otro `usar_archivo` (vuelve a cargar) da las mismas; con otra fecha y archivo nuevo, se eligen con la semilla de ese día.
  - A las 23:00 de un día, `segundos_para_cambio("diarias") == 3600`.
  - Con `contar(&"matar", 1, load("res://resources/enemigos/murcielago_manto.tres"))`, sube `murcielagos_100` si está activa y no sube `golems_60`. Con `enemigos_1000` activa, sube con cualquier tipo. Para no depender del azar, la prueba busca una fecha en la que salga cada misión que necesite, recorriendo días con `usar_fecha`.
  - Llegar a la meta emite `completada` una sola vez, aunque se siga contando.
  - `reclamar(m)` devuelve true una vez y da `m.diamantes` en `Coleccion.diamantes`; la segunda devuelve false y no da nada. `por_reclamar()` baja.
  - `llegar_a_piso(4)` y luego `llegar_a_piso(3)` dejan 4 en `piso_6`.
  - Cambiar `usar_fecha` al día siguiente: las diarias tienen progreso 0 y no están cobradas; las semanales siguen igual. Un `contar` después va a las nuevas.
  - Un cfg escrito a mano con `elegidas = ["no_existe", "salas_30", "piso_6"]` y el periodo de hoy: `activas` da 3 que existen, mantiene `salas_30` y `piso_6` con su progreso, y no da errores.
  - Las 14 se cargan: `load` de cada ruta da una `Mision` con `objetivo > 0` y `diamantes > 0`.

  Al final, borra los dos archivos de prueba y llama a `usar_fecha({})`.
- [ ] **Paso 2: Ejecutarla y ver que falla** (`Misiones` no existe).
- [ ] **Paso 3: Implementar** `mision.gd`, `misiones.gd` y la línea de `project.godot`. Los `.tres` siguen el formato de `resources/enemigos/murcielago_corteza.tres`, con un `ext_resource` por tipo de enemigo.
- [ ] **Paso 4: Importar, ejecutar la prueba y ver `TODO OK`,** sin `ERROR` en stderr. Comprobar que `Parches` sigue el primero en `[autoload]`.
- [ ] **Paso 5: Borrar `prueba_temporal.*` y hacer el commit.** Se añade cada archivo por su ruta: los dos scripts y sus `.uid`, `project.godot` y los 14 `.tres`. Mensaje: «Misiones diarias y semanales: recurso, autoload y las 14 de partida».

### Tarea 3: Contar en la partida y avisar

**Files:**
- Create: `scripts/contador_misiones.gd`
- Modify: `scripts/principal.gd`. Crear el nodo después de `_registro` (línea ~79); `atajos.usado` también a `marcar_trucos` (línea ~97); `nuevo_piso` junto a `_registro.nuevo_piso` (línea ~158).

**Interfaces:**
- Consumes: `Misiones.contar`, `Misiones.llegar_a_piso`, `Misiones.completada`, `Misiones.archivo_cambiado()`, `Hud.avisar(texto: String, color: Color)`.
- Produces: `class_name ContadorMisiones extends Node`:
  - `_init(jugador: Jugador, hud: Hud)`;
  - `nuevo_piso(numero: int, piso: Piso) -> void`;
  - `marcar_trucos() -> void`;
  - `var activo: bool`, solo para leerlo.

**Qué hace:**
- Al entrar en el árbol: `activo = get_parent().get_parent() == get_tree().root or Misiones.archivo_cambiado()`. Es la misma comprobación que `RegistroPartida._de_prueba`.
- Con `activo` falso no cuenta nada.
- Por cada sala del piso nuevo:
  - `enemigo_muerto` → `contar(&"matar", 1, enemigo.tipo)` y `contar(&"monedas", enemigo.tipo.monedas)`;
  - `despejada` → `contar(&"salas")`.
- `piso.secreta_descubierta` → `contar(&"secreta")`.
- `llegar_a_piso(numero)` en cada piso nuevo.
- `jugador.mejora_recogida` → `contar(&"ventajas")` si `not mejora.solo_cura()`.
- `GestorProgreso.partida_ganada` → `victoria` y `partidas`; `partida_perdida` → `partidas`.
- `Misiones.completada` → `hud.avisar("Misión completada: " + m.texto, <dorado del gacha>)`.

Todo conectado a métodos del nodo, **no a lambdas**: una lambda conectada a un autoload sigue viva al liberarse la partida y da error al volver al menú (trampa ya pisada con `Controles`).

- [ ] **Paso 1: Escribir la prueba.** Monta `Principal.tscn` dentro de la escena de prueba (así **no** cuelga de la raíz), con `Coleccion`, `Controles` y `Misiones` en archivos de prueba y una fecha fija (`usar_fecha`) en la que esté activa `murcielagos_100`.
  - Va a un piso con murciélagos (`GestorProgreso.ir_a_piso(2)`) y mata con `Enemigo.matar()` los enemigos de una sala tras `asomar()` o entrando en ella. Comprueba que el progreso de las misiones `matar`, `monedas` y `salas` sube lo que corresponde.
  - En la sala del jefe del piso 12, matar al jefe sube `jefe_1`. Si no sale ese día, se busca una fecha en la que salga. Si el jefe no pasa por `Sala.enemigo_muerto`, la prueba falla y hay que engancharlo a otra señal.
  - Que el aviso del HUD (`_aviso.text` del `Hud`) diga «Misión completada: …» al completarse una.
  - Segunda parte, en un archivo de prueba de misiones nuevo y **sin** llamar a `Misiones.usar_archivo` (ponerlo a mano en el estado inicial no vale: hay que comprobar que `archivo_cambiado()` es false). Se crea un `ContadorMisiones` dentro de un nodo que no cuelga de la raíz y su `activo` es false.
  - Con `marcar_trucos()`, matar más no suma.
- [ ] **Paso 2: Ejecutarla y ver que falla** (`ContadorMisiones` no existe).
- [ ] **Paso 3: Implementar** `contador_misiones.gd` y los tres cambios de `principal.gd`.
- [ ] **Paso 4: Importar, ejecutar y ver `TODO OK`,** sin `ERROR`. Además, `"$GODOT_BIN" --headless --path . --quit-after 300` con APPDATA aislado, sin `ERROR`.
- [ ] **Paso 5: Borrar `prueba_temporal.*` y hacer el commit:** `scripts/contador_misiones.gd` y su `.uid`, y `scripts/principal.gd`. Mensaje: «Misiones: contar en la partida y avisar al completarlas».

### Tarea 4: Panel de misiones y botón en la portada

**Files:**
- Create: `scripts/panel_misiones.gd`
- Modify: `scripts/menu_principal.gd`
  - `_montar_misiones()`, como `_montar_gacha` (líneas ~102-125): el botón es una copia de `$Botones/BotonControles`, con 130 de ancho y en el índice 2, detrás de *Gacha*;
  - `_mostrar_misiones(visible_ahora: bool)`, como `_mostrar_gacha`;
  - Escape lo cierra en `_unhandled_input` (~402), como el gacha.

**Interfaces:**
- Consumes: todo `Misiones` (tarea 2) y `Monedero`.
- Produces: `class_name PanelMisiones extends Control` con `signal cerrado`, montado por código como `PanelGacha`, con los colores de `PaletaPortada` y el fondo y los colores de `PanelGacha`.

**Qué hace:**
- Título «MISIONES», `Monedero` y *Volver* arriba, como la cabecera del gacha.
- Dos bloques, «Diarias · cambian en 5 h 12 min» y «Semanales · cambian en 3 d 4 h», sacados de `segundos_para_cambio`. Menos de una hora: «en 42 min».
- Una fila por misión, con:
  - `texto`;
  - una `ProgressBar` con «82/100» (en `piso`: «4/6»);
  - la recompensa (diamantes y, si tiene, monedas);
  - y a la derecha: el botón **Reclamar** si `completa` y no `cobrada`; «Cobrada ✓» si ya se cobró; nada si falta.
- *Reclamar* llama a `Misiones.reclamar`, suena `&"gacha_revelar"` y se apaga al momento. Pulsarlo dos veces no da dos veces.
- Se pone al día con `Misiones.cambiado` y con un `Timer` de 1 s para la cuenta atrás.
- El botón de la portada dice «Misiones», o «Misiones · N» si `por_reclamar() > 0`. Se pone al día con `Misiones.cambiado`.
- Tiene que caber en 1152 × 648. En el móvil en vertical, que no se salga de la pantalla: con desplazamiento si hace falta.

- [ ] **Paso 1: Escribir la prueba.** Con archivos de prueba, una fecha fija y una misión diaria completada a mano (`contar` hasta su objetivo):
  - instancia `MenuPrincipal.tscn` y comprueba que existe el botón `BotonMisiones` y que su texto acaba en «· 1»;
  - abre el panel y comprueba que hay 6 filas y un solo botón *Reclamar*;
  - lo pulsa dos veces con `emit_signal("pressed")` y comprueba que `Coleccion.diamantes` subió 5, no 10, y que el botón de la portada vuelve a «Misiones».
- [ ] **Paso 2: Ejecutarla y ver que falla.**
- [ ] **Paso 3: Implementar** `panel_misiones.gd` y los cambios del menú.
- [ ] **Paso 4: Importar, ejecutar y ver `TODO OK`.** Capturas con ventana, con APPDATA aislado:
  - portada a 1152 × 648, con el botón y su número;
  - panel con una misión por reclamar, una cobrada y el resto a medias;
  - lo mismo a 506 × 900 con `-- --tactil`.

  Mirar que nada se corta y que la fila de botones no pisa el volumen (`_apartar_botones_del_volumen`; con cinco botones mide más). `--quit-after 300` sin `ERROR`.
- [ ] **Paso 5: Borrar `prueba_temporal.*` y hacer el commit:** `scripts/panel_misiones.gd` y su `.uid`, y `scripts/menu_principal.gd`. Mensaje: «Misiones: panel con Reclamar y botón en la portada».

### Tarea 5: Documentación, comprobación final y subir la rama

**Files:**
- Modify: `CLAUDE.md`
  - fecha de la cabecera;
  - dos filas en «Cómo está montado»: misiones (`resources/misiones/{diarias,semanales}/*.tres`, una más es otro `.tres`) y el cambio (`resources/gacha/cambio.tres`);
  - un punto en «Estado actual» con lo que hace, cómo se probó y lo no probado: el cooperativo con dos juegos, el móvil de verdad, y que nadie lo ha jugado;
  - en «Trampas ya pisadas», nada salvo que salga algo nuevo.

- [ ] **Paso 1:** Escribir lo de `CLAUDE.md`. Las cifras salen del código y los `.tres`, no de memoria.
- [ ] **Paso 2:** Dos `--import` seguidos, sin `ERROR`. `--quit-after 300` con APPDATA aislado, sin `ERROR`. Una prueba corta que cargue las 14 misiones y el cambio. Borrar las pruebas y comprobar `git status`: solo lo de este plan.
- [ ] **Paso 3:** Commit de `CLAUDE.md` por su ruta, «Documentación: misiones y cambio de monedas». Después, `git push -u origin misiones-y-cambio`, **sin --force y sin tocar `main`**.
- [ ] **Paso 4:** Contar a Matías qué cambió, cómo se probó y qué no; las capturas, con `SendUserFile`; y el aviso del `.apk` entero y de los conflictos con `cuentas-clasificacion` al fusionar.
