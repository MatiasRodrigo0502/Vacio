# Cuentas y ranking (SQLite, solo Windows) — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** En Windows, cuentas locales (nick y contraseña, con la sesión guardada) en una base SQLite. Cada cuenta tiene su dinero, sus skins y armas, sus misiones y sus partidas, y hay un ranking de las cuentas del ordenador.

**Architecture:** Se añade el complemento godot-sqlite (solo la `.dll` de Windows). Un autoload nuevo, `Cuentas`, es dueño de `user://vacio.db`, de la sesión y del ranking. `Coleccion` y `Misiones` guardan en sus tablas si hay una cuenta dentro, y si no, en sus `.cfg` de siempre. `RegistroPartida.terminar` apunta la partida. Hay dos paneles nuevos, hechos por código: entrar o crear cuenta, y el ranking.

**Tech Stack:** Godot 4.7.2, GDScript y godot-sqlite (2shady4u, MIT, GDExtension). Godot: `$GODOT_BIN` (`C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe`).

**Spec:** `docs/superpowers/specs/2026-12-04-cuentas-y-ranking-design.md`

## Global Constraints

- **Todo en español**: archivos, clases, variables, funciones, nodos, comentarios y tablas. Los comentarios explican el porqué.
- **Dónde se trabaja**: en el worktree `C:\Users\maste\Proyectos\Vacio-cuentas`, rama `cuentas-y-ranking`. No se toca `C:\Users\maste\Proyectos\Vacio` hasta la tarea 6.
- **Solo Windows**: `Cuentas.disponible()` es `OS.has_feature("windows") and ClassDB.class_exists("SQLite")`. La clase `SQLite` no se nombra como tipo en ningún script: se crea con `ClassDB.instantiate("SQLite")` y se guarda en una variable `Object`. Así los scripts compilan donde no existe.
- **La base**: `user://vacio.db`. **Autoloads**: `Parches` sigue el **primero**, y `Cuentas` va justo antes de `Coleccion`.
- **La contraseña** se guarda como sal de 16 bytes aleatorios (`Crypto.new().generate_random_bytes(16)`, en hex) y SHA-256 repetido 10 000 veces (`HashingContext`) sobre sal + contraseña. Mínimo 4 caracteres. El nick no puede estar vacío (tras `strip_edges`), mide como mucho 16 y es único sin distinguir mayúsculas.
- **La sesión**: un token de 32 bytes aleatorios en hex. Su SHA-256 va a `cuentas.sesion`, y el id y el token a `user://ajustes.cfg` (`[cuenta] id`, `token`). El panel de entrar no sale si casan. La contraseña no se escribe en ningún archivo.
- **El ranking** se ordena por `victoria DESC, piso DESC, segundos ASC`, con la mejor partida de cada cuenta. Quedan fuera las que tienen `trucos = 1` o `jugadores > 1`; esas sí salen en el historial (las 50 últimas).
- **Lo que ya hay guardado**: la primera cuenta creada importa `coleccion.cfg` y `misiones.cfg` y los renombra a `*.cfg.importado`.
- **Pruebas**: no hay framework. Se ejecuta `prueba_temporal.gd/.tscn` en la raíz del worktree, que tiene:
  - un vigía `create_timer(60)` → `quit(1)`;
  - `_comprueba(cond, texto)`, que imprime `OK texto` o `FALLO texto`;
  - al final `TODO OK` o `HAY FALLOS`, y `quit(0/1)`.
- **Cómo se lanza**: `"$GODOT_BIN" --headless --path . res://prueba_temporal.tscn 2>&1`, con `timeout 120` delante y `APPDATA` y `LOCALAPPDATA` apuntando al scratchpad. Antes, `--import`.
- **Datos de las pruebas**: `Cuentas.usar_base("user://prueba_cuentas.db")`, `Coleccion.usar_archivo` y `Misiones.usar_archivo` con `user://prueba_*`. Al acabar se borran, y también `prueba_temporal.*` con su `.gd.uid`.
- **Commits**: cada archivo por su ruta, nunca `git add -A`. El mensaje, en español, termina con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Nada se sube hasta la tarea 6.

## Review Focus

1. **Linux, Android y web con un `.gdextension` que solo tiene la biblioteca de Windows.** Su exportación y su arranque no pueden dar errores. La release se para si la prueba de arranque de Linux ve un `ERROR`. Lo prueba la tarea 1: exportar Linux y web y arrancar Linux sin ventana, buscando `ERROR`.
2. **El juego se cierra con monedas sin guardar** (el guardado espera 1 s), **o se cambia de cuenta justo después de ganar algo.** Lo ganado tiene que acabar en la cuenta que lo ganó. Lo prueba la tarea 3: ganar y cambiar de cuenta en el mismo fotograma.
3. **`ajustes.cfg` con una sesión de una cuenta que ya no está, o de otra base.** No entra, sale el panel y no hay error. Lo prueba la tarea 2.
4. **Nick con comillas o caracteres raros** (`O'Brien`, `"; DROP TABLE`). Todo va con consultas parametrizadas (`query_with_bindings`). Lo prueba la tarea 2.
5. **La primera cuenta sin `.cfg` previos, o un `.cfg` roto.** Empieza a cero, sin errores. Lo prueba la tarea 3.

---

### Tarea 1: El complemento godot-sqlite, solo para Windows

**Files:**
- Create: `addons/godot-sqlite/` (el `.gdextension`, la `.dll` de Windows x86_64, debug y release, y su `LICENSE`)
- Modify: `export_presets.cfg` (el `exclude_filter` de Linux, Android y Web, solo si hace falta), `CREDITS.md`, `.gitignore` (si el complemento trae algo que no se debe subir)

**Interfaces:**
- Produces: la clase `SQLite`, que existe solo en Windows. Sus métodos se usan con `path`, `open_db()`, `close_db()`, `query(sql) -> bool`, `query_with_bindings(sql, valores: Array) -> bool`, `query_result: Array`, `last_insert_rowid` y `foreign_keys`. **Lo primero es comprobarlo en la versión bajada**, y ajustar la tarea 2 si cambia algún nombre.

- [ ] **Paso 1: Bajar la última release de godot-sqlite** que admita Godot 4.5 o más (GitHub `2shady4u/godot-sqlite`, *releases*), en un directorio nuevo del scratchpad. Copiar a `addons/godot-sqlite/` solo el `.gdextension`, las bibliotecas de Windows y la licencia. En el `.gdextension`, dejar solo las entradas de `windows`.
- [ ] **Paso 2: Prueba.** Una sin ventana que comprueba:
  - que `ClassDB.class_exists("SQLite")`;
  - que se crea con `ClassDB.instantiate("SQLite")`;
  - que abre `user://prueba_sqlite.db`, crea una tabla, inserta con `query_with_bindings` un texto con comillas y lo lee igual.

  Antes, `--import`. Esperado: `TODO OK` y ninguna línea `ERROR` en la salida.
- [ ] **Paso 3: Exportar Linux** a una carpeta del scratchpad (`--export-release "Linux"`) y arrancarlo con `--headless --quit-after 300`. **Exportar Web** (`--export-release "Web"`). Esperado: las dos exportaciones salen y el arranque de Linux no tiene ninguna línea `ERROR`. Si no es así, añadir `addons/godot-sqlite/*` al `exclude_filter` de los presets Linux, Android, Web y macOS (separado por comas de lo que ya hay) y repetir.
- [ ] **Paso 4: Exportar Windows** (`--export-release "Windows Desktop"`) a otra carpeta, con un `override.cfg` que lance una escena de prueba (que no se llame `prueba_temporal.*`) que abra la base. Esperado: funciona en el `.exe` (la `.dll` va al lado o dentro, según el complemento; apuntar cuál). Borrar la escena después.
- [ ] **Paso 5: `CREDITS.md`**: una entrada de godot-sqlite, con autor, URL, licencia MIT y versión.
- [ ] **Paso 6: Commit** «Complemento godot-sqlite, solo Windows».

### Tarea 2: Autoload `Cuentas`: la base, las cuentas y la sesión

**Files:**
- Create: `scripts/cuentas.gd`
- Modify: `project.godot` (`Cuentas="*res://scripts/cuentas.gd"` justo antes de `Coleccion`)

**Interfaces:**
- Consumes: la clase `SQLite` (tarea 1).
- Produces (`class_name` no; es un autoload):
  - `const BASE := "user://vacio.db"`
  - `signal cuenta_cambiada`
  - `disponible() -> bool`
  - `crear(nick: String, contrasena: String) -> String`: devuelve `""` si va bien (y deja la cuenta dentro, con la sesión guardada). Si no, el porqué en español: `"Escribe un nick."`, `"El nick es demasiado largo (16 como mucho)."`, `"Ese nick ya existe."`, `"La contraseña necesita al menos 4 caracteres."`, o `"No se puede usar la base de datos."` si `disponible()` es falso.
  - `entrar(nick: String, contrasena: String) -> String`: `""` o `"Nick o contraseña incorrectos."`, el mismo texto en los dos casos.
  - `salir() -> void`: borra la sesión en la base y en `ajustes.cfg`, deja `actual() == 0` y emite `cuenta_cambiada`.
  - `entrar_con_sesion() -> bool`: la llama `_ready`, y las pruebas a mano.
  - `actual() -> int` y `nick_actual() -> String`
  - `base() -> Object`: la conexión abierta (o `null`), para `Coleccion` y `Misiones`.
  - `cuantas_cuentas() -> int`
  - `usar_base(ruta: String) -> void`: cierra, abre otra y sale de la cuenta, y no lee ni escribe `ajustes.cfg` desde entonces (`_ajustes` pasa a `user://prueba_ajustes_cuentas.cfg`).
- Tablas, creadas con `CREATE TABLE IF NOT EXISTS` al abrir, exactamente como en el spec (`cuentas` con `sesion`, `partidas`, `dinero`, `objetos`, `puestos`, `arma`, `garantias`, `periodos`, `misiones`, `version_base`), con `foreign_keys` a true y `version_base` en 1.

- [ ] **Paso 1: Escribir la prueba**, con `usar_base`. Comprueba:
  - `crear("Matias", "abcd") == ""`, y `actual() > 0` y `nick_actual() == "Matias"`;
  - `crear("matias", "zzzz")` da `"Ese nick ya existe."`;
  - `crear("", "abcd")` da `"Escribe un nick."`, y `crear("Otro", "abc")` el error de la contraseña;
  - `crear("O'Brien\"; DROP TABLE cuentas;--", "abcd") == ""`, y `cuantas_cuentas() == 2`;
  - la tabla `cuentas` no contiene `"abcd"` en ninguna columna (se lee con `query`);
  - `salir()`: `actual() == 0`, y `entrar("Matias", "mala")` da el error;
  - `entrar("MATIAS", "abcd") == ""`;
  - sesión: con `actual()` dentro, guardar el id y el token (`_ajustes`), poner a mano `_cuenta = 0` y llamar a `entrar_con_sesion()`: devuelve true y la misma cuenta. Con el token cambiado a mano en el cfg, false. Tras `salir()`, false.
- [ ] **Paso 2: Ejecutarla y ver que falla** (no existe `Cuentas`).
- [ ] **Paso 3: Implementar `scripts/cuentas.gd`.** Todo SQL con `query_with_bindings` salvo los `CREATE`. El resumen, una función `_resumen(sal: String, contrasena: String) -> String` (10 000 vueltas de SHA-256, en hex). En otros sistemas `_ready` no hace nada.
- [ ] **Paso 4: Ejecutar.** Esperado: `TODO OK` y sin `ERROR`.
- [ ] **Paso 5: Commit** «Cuentas: base SQLite, crear, entrar y sesión».

### Tarea 3: `Coleccion` y `Misiones`, por cuenta

**Files:**
- Modify: `scripts/coleccion.gd` (`guardar`, `_cargar`, `_ready` y `usar_archivo`)
- Modify: `scripts/misiones.gd` (`guardar`, `_cargar`, `_ready` y `usar_archivo`)
- Modify: `scripts/cuentas.gd` (la importación)

**Interfaces:**
- Consumes: `Cuentas.actual()`, `Cuentas.base()` y `Cuentas.cuenta_cambiada` (tarea 2).
- Produces:
  - **Con `Cuentas.actual() != 0`**, `guardar()` reescribe en una transacción (`BEGIN`/`COMMIT`) las filas de esa cuenta en `dinero`, `objetos`, `puestos`, `arma` y `garantias` (`Coleccion`) y en `periodos` y `misiones` (`Misiones`). `_cargar()` las lee. **Con 0**, el `.cfg` como hoy.
  - Las dos se conectan a `cuenta_cambiada`. Al llegar la señal, si el reloj de guardar está en marcha, lo paran y guardan **en la cuenta anterior** (cada una apunta en `_cuenta_cargada` la cuenta de lo que tiene en memoria y guarda siempre en esa). Después cargan la nueva.
  - `usar_archivo(ruta)` también hace que dejen de usar la base (`_solo_archivo = true`), para que las pruebas de siempre sigan sin tocarla.
  - En `Cuentas.crear`, si `cuantas_cuentas()` era 0 antes de crear, `_importar_cfg()` lee `user://coleccion.cfg` y `user://misiones.cfg` (si existen) con las mismas claves que los `_cargar` de hoy, los escribe en las tablas de la cuenta nueva y los renombra a `*.cfg.importado`. Esto pasa antes de emitir `cuenta_cambiada`.

- [ ] **Paso 1: Escribir la prueba**, con `usar_base` y las rutas de `.cfg` de `Coleccion` y `Misiones` apuntando a `user://prueba_*`. Sin llamar a su `usar_archivo` (que las saca de la base): la prueba pone `Coleccion._archivo` y `Misiones._archivo` a mano, y la importación de `Cuentas` lee esas mismas variables, no las constantes. Comprueba:
  - un `prueba_coleccion.cfg` hecho a mano (1234 monedas, 7 diamantes, una skin en `tengo`) y uno de misiones con progreso 5 en una diaria elegida;
  - `crear("Uno","abcd")`: monedas 1234, la skin, el progreso 5, y el `.cfg` ahora es `.cfg.importado`;
  - `crear("Dos","abcd")`: monedas 0, sin skin;
  - en «Dos», `ganar(50, 2)` y en el mismo fotograma `salir()` + `entrar("Uno","abcd")`: «Uno» sigue con 1234;
  - `salir()` y `entrar("Dos","abcd")`: 50 monedas y 2 diamantes;
  - `poner_skin`, `poner_arma` y un `contar` de misión en «Dos», `guardar()`, cambiar a «Uno» y volver: todo sigue;
  - una tercera base vacía con un `coleccion.cfg` con basura: `crear` va bien y empieza a 0.
- [ ] **Paso 2: Ejecutarla y ver que falla.**
- [ ] **Paso 3: Implementar.**
- [ ] **Paso 4: Ejecutar** también las pruebas de la tarea 2 (siguen en el worktree hasta el final de esta tarea). Esperado: `TODO OK` y sin `ERROR`.
- [ ] **Paso 5: Commit** «Colección y misiones por cuenta, e importación de lo guardado».

### Tarea 4: Partidas, ranking e historial

**Files:**
- Modify: `scripts/cuentas.gd`, `scripts/registro_partida.gd` (`terminar`, después de `_guardar()`)

**Interfaces:**
- Consumes: el diccionario `_partida` de `RegistroPartida`, con `empezada`, `version`, `mago`, `resultado`, `piso_alcanzado`, `segundos`, `trucos` y `jugadores`.
- Produces:
  - `Cuentas.apuntar_partida(partida: Dictionary) -> void`: sin cuenta no hace nada. Escribe `fecha = empezada`, `piso = piso_alcanzado`, `victoria = resultado == "victoria"`, etc.
  - `Cuentas.ranking() -> Array[Dictionary]`: cada uno con `puesto`, `nick`, `mago`, `piso`, `victoria: bool`, `segundos: float`, `fecha` y `es_yo: bool`. Una fila por cuenta (su mejor partida), en el orden de las restricciones globales.
  - `Cuentas.historial(limite: int = 50) -> Array[Dictionary]`: las de la cuenta actual, de la más nueva a la más vieja, con `fecha`, `mago`, `resultado`, `piso`, `segundos`, `trucos: bool` y `jugadores`.
  - `RegistroPartida` llama a `Cuentas.apuntar_partida(_partida)` en el mismo sitio en que guarda el `.json`: no en las cortas ni en las de una escena de prueba (`_de_prueba`).

- [ ] **Paso 1: Escribir la prueba** (`usar_base`, tres cuentas). Apunta a mano:
  - A: piso 11 en 300 s, y piso 6;
  - B: victoria en 2000 s, y una victoria en 100 s con `trucos`;
  - C: victoria en 900 s con `jugadores: 2`, y piso 11 en 250 s.

  Comprueba que `ranking()` da B (victoria, 2000), C (piso 11, 250) y A (piso 11, 300), con `puesto` 1, 2 y 3, y `es_yo` solo en la actual. `historial()` de B da 2 filas, la más nueva primero. Sin cuenta, `apuntar_partida` no escribe nada.
- [ ] **Paso 2: Ejecutarla y ver que falla.**
- [ ] **Paso 3: Implementar.** El ranking con una consulta. Por ejemplo, con `ROW_NUMBER() OVER (PARTITION BY cuenta ORDER BY victoria DESC, piso DESC, segundos ASC)` sobre las válidas, quedándose con la fila 1 y ordenando igual.
- [ ] **Paso 4: Prueba de partida**: en otro `prueba_temporal`, Principal colgado de la raíz (como dice CLAUDE.md para que se guarde el registro), con `usar_base` y una cuenta. Se juega el piso 1 unos segundos, `GestorProgreso.ir_a_piso(3)` y luego `terminar("derrota")` a través de `GestorProgreso.partida_perdida` (o como lo cierre la pantalla final). `historial()` tiene 1 fila con piso 3. Esperado: `TODO OK`.
- [ ] **Paso 5: Commit** «Partidas en la cuenta, ranking e historial».

### Tarea 5: Pantallas: entrar, la portada y el ranking

**Files:**
- Create: `scripts/panel_cuenta.gd` (`class_name PanelCuenta extends Control`), `scripts/panel_ranking.gd` (`class_name PanelRanking extends Control`)
- Modify: `scripts/menu_principal.gd` (montarlos, como `_montar_misiones`)

**Interfaces:**
- Consumes: `Cuentas.crear`, `entrar`, `salir`, `nick_actual`, `disponible`, `ranking`, `historial` y `cuenta_cambiada`.
- Produces:
  - **`PanelCuenta`**, con el `Theme` de `PaletaPortada`:
    - pestañas *Entrar* y *Crear cuenta*, cada una con un campo «Nick», otro «Contraseña» (`secret = true`) y un botón;
    - Intro en la contraseña pulsa el botón;
    - el error, en una línea debajo, en rojo claro;
    - `signal dentro`. Se cierra solo al entrar.
    - No se puede cerrar con Escape mientras `Cuentas.actual() == 0`: en Windows se juega con cuenta.
  - **Portada** (`MenuPrincipal`), solo si `Cuentas.disponible()`:
    - el panel, encima de todo (`move_child(-1)`), si `Cuentas.actual() == 0` al montar;
    - arriba a la izquierda, una etiqueta con el nick y un botón *Cambiar de cuenta* (llama a `salir()` y enseña el panel);
    - un botón **Ranking** en `$Botones`, detrás de *Misiones* (el mismo `duplicate()` que `_montar_misiones`, y `_apartar_botones_del_volumen` sigue funcionando con un botón más; comprobarlo).
  - **`PanelRanking`**:
    - pestañas *Ranking* y *Mis partidas*;
    - en *Ranking*, una tabla con desplazamiento: puesto, jugador, mago, «Victoria» o «Piso N», tiempo `mm:ss` y fecha (`AAAA-MM-DD`). La fila `es_yo`, resaltada en el dorado del gacha (`Color(1.0, 0.74, 0.36)`);
    - en *Mis partidas*, lo mismo sin jugador y con el resultado en palabras: «Victoria», «Derrota», «Reiniciada», «Abandonada», y «(trucos)» o «(cooperativo)» si toca;
    - sin filas, «Todavía no hay partidas.»;
    - Escape o *Volver* lo cierran.

- [ ] **Paso 1: Prueba sin ventana**, con `usar_base`. Monta `MenuPrincipal.tscn`. Comprueba:
  - sin cuenta está el `PanelCuenta` visible y es el último hijo;
  - al rellenar los campos y pulsar crear (`pressed.emit()`), el panel se va y la etiqueta dice el nick;
  - *Cambiar de cuenta* lo vuelve a enseñar;
  - `PanelRanking` con 3 partidas apuntadas tiene 3 filas, y la de `es_yo` lleva el color.
- [ ] **Paso 2: Ejecutarla y ver que falla.**
- [ ] **Paso 3: Implementar.**
- [ ] **Paso 4: Ejecutar.** Esperado: `TODO OK` y sin `ERROR`.
- [ ] **Paso 5: Capturas con ventana**, desde el juego (`get_viewport().get_texture().get_image().save_png`), con `APPDATA` en el scratchpad: el panel de crear cuenta, la portada con el nick y los botones, y el ranking con 4 cuentas inventadas. Mirarlas y medir lo que haga falta: nada se pisa (el nick con el engranaje, la fila de botones con el volumen).
- [ ] **Paso 6: Commit** «Pantallas de cuenta y ranking».

### Tarea 6: El `.exe`, la documentación y subirlo

**Files:**
- Modify: `CLAUDE.md` (fila de la tabla «Cómo está montado» y apartado en «Estado actual»: qué hay, dónde, cómo se prueba (`Cuentas.usar_base`), que solo es Windows, la importación, y «nadie lo ha jugado»)

- [ ] **Paso 1: Exportar el `.exe`** a una carpeta del scratchpad y abrirlo con `APPDATA` y `LOCALAPPDATA` en el scratchpad y una escena de prueba por `override.cfg`. La escena crea una cuenta, gana monedas, cierra, vuelve a abrir (segundo arranque) y comprueba que está dentro sin contraseña y con las monedas. Esperado: OK.
- [ ] **Paso 2: Arranque sin ventana**: `--headless --quit-after 300` del proyecto. Esperado: ninguna línea `ERROR`.
- [ ] **Paso 3: `CLAUDE.md`**, y un commit «Cuentas y ranking: documentación».
- [ ] **Paso 4: Pasar a `main`**: en `C:\Users\maste\Proyectos\Vacio`, `git status` limpio, `git merge --ff-only cuentas-y-ranking` (si no puede, `rebase` de la rama sobre `main` primero) y `git push origin main`. Esperar a la etiqueta nueva con `git ls-remote --tags origin 'v0.*'`.
