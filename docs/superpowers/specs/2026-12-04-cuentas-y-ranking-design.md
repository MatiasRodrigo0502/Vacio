# Cuentas y ranking (SQLite, solo Windows) — diseño

Fecha: 2026-12-04. Pedido por Matías: «añadir el tema de crear cuenta y guardar las
partidas, quiero hacerlo en SQLite», «es para crear un ranking entre jugadores, hazlo
solo para Windows».

## Para qué

Un **ranking entre los jugadores que juegan en el mismo ordenador**. Para eso cada
jugador tiene su cuenta, y la cuenta lleva todo lo suyo: sus partidas, su dinero, sus
skins y armas, lo que lleva puesto y sus misiones. Si el dinero fuera de todos, lo que
gana uno lo gastaría otro, y el ranking se vería justo pero lo demás no.

## Objetivos

- Crear cuenta (nombre y contraseña) y entrar con ella.
- Cada partida terminada se apunta en la cuenta.
- Ranking: la mejor partida de cada cuenta.
- Historial: las partidas de la cuenta que ha entrado.
- Monedas, diamantes, skins, armas, lo puesto, la garantía del gacha y las misiones,
  por cuenta.
- Todo en una base **SQLite** con tablas de verdad, legible con cualquier visor.

## Fuera de esto

- Ranking entre ordenadores (por red o por internet): elegido «solo el mismo
  ordenador» (opción A). Si algún día se quiere, la tabla `partidas` es la que se
  subiría.
- Linux, Android, web y Mac: siguen exactamente como hoy, sin cuentas, con sus `.cfg`.
- Recuperar la contraseña, borrar cuentas desde el juego, avatares.

## Lo que lo haría un fracaso aunque funcione

- Perder lo que Matías tiene ya guardado (monedas, skins) al pasar a cuentas.
- Que una prueba de Claude escriba en la base de quien la lanza (como ya se evita con
  `Coleccion.usar_archivo`).
- Romper la exportación de Linux, Android o web por llevar un `.dll` de Windows.
- La contraseña guardada tal cual.

## Enfoques considerados

1. **Tablas de verdad** (elegido por Matías): una tabla por cosa, `Coleccion` y
   `Misiones` leen y escriben con SQL, y el ranking es una consulta.
2. Solo `cuentas` y `partidas` en tablas y el resto como el texto del `.cfg` en una
   columna: poco código, pero media base de datos (lo de dentro no se consulta).
3. Sin SQLite, una carpeta por cuenta: descartado, se pidió SQLite.

## Cómo

### Complemento

**godot-sqlite** (2shady4u, MIT, GDExtension) en `addons/godot-sqlite/`, **solo con
las bibliotecas de Windows** (x86_64). Su licencia va a `CREDITS.md`. Al subirlo se
comprueba (es lo primero del plan, antes de escribir nada más):

- que carga en Godot 4.7.2 (editor sin ventana y `.exe` exportado);
- que las exportaciones de Linux, Android y web siguen saliendo y arrancando. Si el
  `.gdextension` sin biblioteca para esos sistemas les da error, se excluye
  `addons/godot-sqlite/*` en sus presets (`exclude_filter`);
- que el juego no nombra la clase `SQLite` en ningún script que se cargue en esos
  sistemas: se crea con `ClassDB.instantiate("SQLite")`, para que un script no deje de
  compilar donde la clase no existe.

### Autoload `Cuentas` (`scripts/cuentas.gd`)

Dueño de la base y de quién ha entrado. Va **antes** de `Coleccion` y `Misiones` en
la lista de autoloads (y después de `Parches`, que sigue el primero).

- `disponible() -> bool`: Windows y la clase `SQLite` existe.
- `crear(nombre, contrasena) -> String` (vacío si va bien, si no el porqué: nombre
  vacío o repetido, contraseña corta), `entrar(nombre, contrasena) -> String`,
  `salir()`.
- `actual() -> int` (id de la cuenta, 0 si nadie) y `nombre_actual()`.
- `apuntar_partida(datos)`, `ranking() -> Array[Dictionary]`,
  `historial() -> Array[Dictionary]`.
- Señal `cuenta_cambiada`: `Coleccion` y `Misiones` la escuchan y se recargan.
- `usar_base(ruta)`: para las pruebas, como `usar_archivo`.
- La base: `user://vacio.db` (en `%APPDATA%\Godot\app_userdata\Vacio\`), la misma
  para todas las versiones del lanzador, como lo demás guardado.

### Tablas

```sql
cuentas   (id INTEGER PRIMARY KEY, nombre TEXT UNIQUE COLLATE NOCASE, sal TEXT,
           clave TEXT, sesion TEXT, creada TEXT)       -- sesion: el resumen del token
partidas  (id INTEGER PRIMARY KEY, cuenta INTEGER REFERENCES cuentas(id),
           fecha TEXT, version TEXT, mago TEXT, resultado TEXT, piso INTEGER,
           victoria INTEGER, segundos REAL, jugadores INTEGER, trucos INTEGER)
dinero    (cuenta INTEGER PRIMARY KEY, monedas INTEGER, diamantes INTEGER)
objetos   (cuenta INTEGER, id TEXT, PRIMARY KEY (cuenta, id))           -- lo que tiene
puestos   (cuenta INTEGER, mago TEXT, skin TEXT, PRIMARY KEY (cuenta, mago))
arma      (cuenta INTEGER PRIMARY KEY, id TEXT)                          -- arma puesta
garantias (cuenta INTEGER, gacha TEXT, sin_maximo INTEGER, PRIMARY KEY (cuenta, gacha))
periodos  (cuenta INTEGER, tipo TEXT, periodo TEXT, PRIMARY KEY (cuenta, tipo))
misiones  (cuenta INTEGER, tipo TEXT, id TEXT, progreso INTEGER, cobrada INTEGER,
           PRIMARY KEY (cuenta, tipo, id))                               -- las elegidas
version_base (numero INTEGER)                                           -- para cambiar las tablas luego
```

Los nombres exactos los puede ajustar quien lo construya; lo que importa es que cada
cosa tenga su tabla y se pueda leer sin el juego.

### Contraseña

Nunca tal cual: sal aleatoria de 16 bytes (`Crypto.generate_random_bytes`) y SHA-256
repetido 10 000 veces sobre sal + contraseña (`HashingContext`). Godot no trae bcrypt;
para una base que vive en el propio ordenador basta. Mínimo 4 caracteres.

### `Coleccion` y `Misiones`

Siguen igual por fuera. Por dentro, `guardar()` y `_cargar()` tienen dos caminos:

- **Con una cuenta dentro** (`Cuentas.actual() != 0`): leen y escriben sus tablas.
  Guardar es una transacción que reescribe lo de esa cuenta.
- **Sin cuenta** (otros sistemas, o una prueba que no entra): el `.cfg` de siempre.
  Así `usar_archivo` y todas las pruebas de hoy siguen valiendo.

Al cambiar de cuenta (`cuenta_cambiada`), guardan lo pendiente de la anterior y cargan
la nueva.

### Lo que ya hay guardado

**La primera cuenta que se crea en el ordenador se queda con lo de los `.cfg`**
(`coleccion.cfg` y `misiones.cfg`), y los archivos se renombran a `*.cfg.importado`
para que no se importen dos veces. Las demás cuentas empiezan de cero.

Las partidas viejas (`user://partidas/*.json`) no entran en el ranking: no se sabe de
quién son.

### Apuntar la partida

`RegistroPartida.terminar` ya sabe el resultado, el piso, el tiempo sin pausas, el
mago, si se usaron trucos y cuántos jugaban. Al guardar su `.json`, si hay cuenta,
llama a `Cuentas.apuntar_partida`. Se apuntan las mismas que hoy se guardan (las de
menos de 10 s reiniciadas o abandonadas, no). Los `.json` siguen como están.

### Ranking

Por cuenta, su mejor partida, ordenadas por: **victoria primero, luego piso más
hondo, luego menos tiempo**. Fuera del ranking (pero en el historial) las partidas con
**trucos** y las **cooperativas**: con compañeros es más fácil y no se compara.

Columnas: puesto, jugador, mago, «Victoria» o «Piso N», tiempo (mm:ss) y fecha. La
cuenta que ha entrado, resaltada.

### Pantallas

- **Entrar** (`PanelCuenta`, `scripts/panel_cuenta.gd`, por código, con
  `PaletaPortada`): encima de la portada, solo si no hay sesión guardada. Dos
  pestañas, *Entrar* y *Crear cuenta*; **crear pide solo el nick y la contraseña**
  (Matías, 2026-12-04). El error, debajo, en una línea. No hay modo invitado: en
  Windows se juega con cuenta.
- **La sesión se guarda sola** (Matías: «que se guarde automáticamente para no tener
  que poner la contraseña siempre»): al crear o entrar, `Cuentas` genera un token
  aleatorio, guarda su SHA-256 en `cuentas.sesion` y el token y el id en
  `user://ajustes.cfg` (`[cuenta] id`, `token`). Al abrir el juego, si casan, entra
  directamente sin enseñar el panel. *Cambiar de cuenta* cierra la sesión (borra el
  token de los dos sitios) y enseña el panel. Así la contraseña no se guarda en ningún
  archivo, y copiar el `.cfg` a otro ordenador no sirve de nada.
- **Portada**: arriba a la izquierda, el nombre de quien juega y *Cambiar de cuenta*.
  Botón **Ranking** junto a *Misiones*.
- **Ranking** (`PanelRanking`, `scripts/panel_ranking.gd`): pestañas *Ranking* y *Mis
  partidas* (las últimas 50, con resultado, piso, tiempo, mago y fecha).

### Cooperativo

Cada ordenador apunta su partida en la cuenta de quien juega en él. No se manda nada
de cuentas por la red.

## Pruebas

- `Cuentas.usar_base("user://prueba.db")` (y borrarla al acabar), con `APPDATA` y
  `LOCALAPPDATA` en una carpeta temporal.
- Sin ventana: la sesión (entrar, cerrar el juego, abrir y estar dentro; token
  cambiado a mano no entra; cambiar de cuenta la borra); crear, nombre repetido (también con mayúsculas), contraseña mala,
  entrar, salir; guardar y recargar monedas, skins, lo puesto, garantía y misiones por
  cuenta, y que dos cuentas no se mezclan; la importación de los `.cfg` solo en la
  primera; el orden del ranking con casos hechos a mano (victoria lenta delante de
  piso 11 rápido; trucos y cooperativo fuera).
- Una partida corta en Principal colgando de la raíz que se apunta.
- Exportar el `.exe` y abrirlo: la base se crea y se entra.
- Exportar Linux (y que arranque sin ventana) y web: que no se rompen.
- Capturas desde el juego de la pantalla de entrar, la portada y el ranking.

## Lo que decide quien lo construya

Los nombres exactos de columnas y funciones, el tamaño y la colocación de las
pantallas, y cómo se reparte el código entre `Cuentas` y algún ayudante
(`BaseDatos`) si `cuentas.gd` crece demasiado.
