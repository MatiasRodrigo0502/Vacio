# Misiones diarias y semanales, y cambio de monedas por diamantes

Diseño del 2026-12-01. Rama `misiones-y-cambio` (worktree `../Vacio-misiones`),
desde `origin/main` 96f384f. No pasa a `main` hasta que Matías lo pruebe.

## Para qué

Matías quiere más formas de conseguir diamantes. Hoy solo los da el jefe del piso
12 (10 por partida), y una tirada del gacha de armas cuesta 5. Pidió dos cosas:

1. En el gacha, un apartado para **cambiar 1000 monedas por 5 diamantes**.
2. **Misiones**, «por ejemplo que al matar a 100 murciélagos te dé 5 diamantes»:
   unas **diarias** que cambien cada 24 horas y unas **semanales** que cambien cada
   7 días.

Lo que eligió Matías (2026-12-01):

- Las diarias cambian a las **00:00 del ordenador** y las semanales el **lunes a
  las 00:00**.
- **3 diarias y 3 semanales** a la vez.
- Se cobran con un botón **«Reclamar»** en el panel de misiones, no solas.
- **Rama aparte** para probarlo antes de publicarlo.
- **Enfoque A** (abajo): cada misión es un `.tres`.

## Objetivos

- Se puede ganar diamantes sin llegar al jefe: con las misiones y con el cambio.
- Ampliar las misiones (una nueva, otra recompensa, otro objetivo) es editar o
  añadir un `.tres`, sin tocar código (regla 3 del proyecto).
- Lo que se ve es claro: qué pide cada misión, cuánto llevas, qué da, cuándo cambian.

## Lo que no es (no-objetivos)

- **Sin servidor ni cuentas.** Todo se guarda en el ordenador (`user://`), como la
  colección. La rama `cuentas-clasificacion` podrá subirlo más adelante.
- **Sin protección contra cambiar el reloj del ordenador.** Es un juego sin
  conexión; quien adelante la fecha tendrá misiones nuevas antes.
- No se cambian los precios del gacha ni el botín de los enemigos.

## Lo que lo haría fallar aunque funcione (anti-objetivos)

- Que una **escena de prueba** cuente para las misiones de quien la lanza, o le
  gaste o le dé monedas (ya pasó con el registro y con el tutorial).
- Que se pierda el progreso al cerrar el juego de golpe a mitad de partida.
- Que el aviso de misión completada **pare el juego** o tape la pelea.
- Que una misión no se pueda completar con lo que hay (por ejemplo, contar un enemigo
  que ya no sale).

## Enfoques que se valoraron

- **A. Cada misión en su `.tres` (elegido).** Un recurso `Mision` dice qué cuenta,
  con qué filtro, cuántas veces, qué da y si es diaria o semanal. Un autoload elige 3
  de cada carpeta según la fecha. El juego le avisa de lo que pasa. Cumple la regla 3;
  cuesta enganchar unos cuantos avisos.
- **B. Lista dentro de un script.** Más rápido, pero cada misión nueva es tocar código.
  Descartado por la regla 3.
- **C. Sacarlas del registro de partidas** al acabar cada una. No se vería el progreso
  jugando, el registro no apunta el tipo de enemigo y las partidas de menos de 10 s no
  se guardan. Descartado.

## Cómo funciona

### Las misiones (`Mision`, `scripts/mision.gd`)

Un `Resource` con:

| Campo | Qué es |
|---|---|
| `texto` | lo que se lee: «Mata 100 murciélagos» |
| `evento` | qué la hace avanzar (lista abajo) |
| `enemigos` | `Array[TipoEnemigo]`: solo para `matar`; vacío = cualquiera |
| `objetivo` | cuántas veces (o qué piso, en `piso`) |
| `diamantes`, `monedas` | la recompensa |

Diaria o semanal lo dice la carpeta: `resources/misiones/diarias/` y
`resources/misiones/semanales/`. El id de cada misión es el nombre de su archivo.

**Eventos** (qué cuenta el juego):

| `evento` | Avanza... |
|---|---|
| `matar` | 1 por enemigo muerto que esté en `enemigos` (o cualquiera si está vacío). Cuenta también las crías y el jefe. |
| `salas` | 1 por sala limpiada (`Sala.despejada`). |
| `piso` | se pone al piso más hondo al que se ha llegado en una partida; está completa cuando llega a `objetivo`. No se suma entre partidas. |
| `partidas` | 1 por partida terminada (victoria o derrota, no reiniciada ni abandonada). |
| `victoria` | 1 por partida ganada. |
| `secreta` | 1 por sala secreta descubierta. |
| `ventajas` | 1 por ventaja recogida (objetos y ruleta; el vendaje no). |
| `monedas` | lo que se gana en monedas jugando (el botín), no el cambio ni las devoluciones del gacha. |

Un evento nuevo sí es código (un aviso más), pero una misión nueva con un evento que
ya existe no.

**Misiones de partida** (en el repositorio; los números son a ojo y se cambian en el
`.tres`). Una partida entera son unos 650 enemigos, de 17 en el piso 2 a 130 en el 12,
de los que alrededor de un tercio son murciélagos (van de tres en tres).

Diarias (salen 3 de estas 8, 5 diamantes cada una):
matar 100 murciélagos · matar 60 gólems · matar 60 vigías · limpiar 30 salas ·
llegar al piso 6 · ganar 500 monedas · descubrir 1 sala secreta · recoger 5 ventajas.

Semanales (salen 3 de estas 6):
matar 1000 enemigos (20) · vencer al Corazón del Núcleo (25) · llegar al piso 12 (20)
· descubrir 5 salas secretas (15) · terminar 10 partidas (15) · ganar 3000 monedas (15).

Con eso, al día salen 15 diamantes (3 tiradas de armas) y a la semana unos 55.

### Cuáles tocan (`Misiones`, autoload, `scripts/misiones.gd`)

- La fecha es la del ordenador (`Time.get_date_dict_from_system()`). El **periodo**
  diario es la fecha («2026-12-01»); el semanal, la fecha del lunes de esa semana.
- De cada carpeta salen 3 misiones **elegidas con una semilla sacada del periodo**
  (`hash("diaria|2026-12-01")`), sin repetir. Así **todo el equipo tiene las mismas** el
  mismo día, como los pisos, que también son fijos.
- Si una carpeta tiene menos de 3, salen las que haya.
- **Las elegidas se guardan al empezar el periodo** (decisión de Claude, tras la
  revisión): con el lanzador se puede cambiar de versión a mitad de día, y una versión
  con otras misiones cambiaría las del día y tiraría el progreso. Solo se vuelve a
  elegir la que falte (su `.tres` ya no existe), con la misma semilla.
- Al cambiar el periodo (al abrir el juego o mientras está abierto, mirado cada pocos
  segundos y al abrir el panel), el progreso de ese tipo se pone a cero y salen las
  nuevas. **Lo no reclamado se pierde**, como en casi todos los juegos.
- `Misiones.contar(evento, cuanto, enemigo)` suma a las misiones activas que
  coincidan; `Misiones.llegar_a_piso(n)` para `piso`. Al completarse una, emite
  `completada(mision)`.
- `Misiones.reclamar(mision)`: si está completa y sin cobrar, `Coleccion.ganar(monedas,
  diamantes)` y la marca cobrada. `Misiones.por_reclamar()` dice cuántas hay (para el
  aviso del botón).
- Se guarda en **su propio archivo**, `user://misiones.cfg` (regla 4: un archivo por
  unidad de trabajo): periodo, progreso y cobradas de cada tipo. Se guarda poco después
  de cada cambio (como `Coleccion`, con un temporizador), así que un cierre de golpe
  pierde como mucho un segundo.
- **Pruebas**: `Misiones.usar_archivo("user://otro.cfg")`, como `Coleccion` y
  `Controles`. Y una escena de prueba (Principal no cuelga de la raíz) no cuenta nada
  salvo que haya llamado a `usar_archivo`, igual que `RegistroPartida._de_prueba`.
- Con los atajos de prueba usados en la partida (`AtajosPrueba.usado`, solo en el
  editor) deja de contar hasta la siguiente.

### Quién avisa (`ContadorMisiones`, `scripts/contador_misiones.gd`)

Un nodo que crea Principal junto al `RegistroPartida` y que se engancha a las mismas
señales: `Sala.enemigo_muerto` y `Sala.despejada` de cada sala en cada piso nuevo,
`Jugador.mejora_recogida`, `GestorProgreso.partida_ganada/perdida`, el cambio de piso, y
el descubrimiento de la secreta. Las monedas, desde donde se da el botín
(`Enemigo._dar_botin`, que ya llama a `Coleccion.ganar`). Así casi nada del juego
cambia: solo lo que aún no tenga señal.

**Cooperativo**: cada ordenador cuenta lo que ve pasar, como el botín. Los enemigos
espejo también avisan al morir (`morir_espejo` emite `muerto`).

### El panel de misiones (`PanelMisiones`, `scripts/panel_misiones.gd`)

Botón **«Misiones»** en la fila de la portada, junto a *Jugar* y *Gacha*, con un punto
o un número cuando hay algo para reclamar. Abre un panel por código, con los colores de
`PaletaPortada` como el gacha:

```
            MISIONES
  Diarias · cambian en 5 h 12 min
  ┌──────────────────────────────────────────────┐
  │ Mata 100 murciélagos      ████████░░ 82/100  │ 💎5  [ ... ]
  │ Limpia 30 salas           ██████████ 30/30   │ 💎5  [Reclamar]
  │ Llega al piso 6           ██████████ 6/6     │ 💎5   Cobrada ✓
  └──────────────────────────────────────────────┘
  Semanales · cambian en 3 d 4 h
  │ ...                                          │
                                         [Volver]
```

Escape o *Volver* lo cierra. Al reclamar, el `Monedero` se pone al día (ya lo hace con
`Coleccion.cambiado`) y suena algo del gacha.

### El aviso en la partida

Al completarse una misión jugando sale con `Hud.avisar` (el mismo aviso de los
objetos): «Misión completada: Mata 100 murciélagos». No para el juego ni tapa la sala.

### El cambio (`CambioMoneda`, pestaña del gacha)

- Recurso `CambioMoneda` (`scripts/cambio_moneda.gd`) en `resources/gacha/cambio.tres`:
  `monedas = 1000`, `diamantes = 5`.
- `Coleccion.cambiar(cambio, veces)`: si hay monedas, las quita, da los diamantes y
  guarda. `Coleccion.puede_cambiar(cambio, veces)`.
- En `PanelGacha`, una tercera pestaña **«Cambio»** junto a *Skins* y *Armas*: lo que
  tienes, «1000 monedas → 5 diamantes» y los botones *Cambiar ×1* y *Cambiar ×10*
  (apagados si no llega).

## Pruebas

- Escena de prueba (con `usar_archivo` en `Coleccion` y `Misiones`): elegir misiones
  para dos fechas distintas (fijas e iguales a sí mismas), el cambio de día y de semana
  (fecha falsa inyectable en `Misiones`), contar por evento y por tipo de enemigo,
  completar, reclamar una vez y no dos, guardar y volver a cargar, el cambio de monedas
  (con y sin bastantes), y que una escena de prueba sin `usar_archivo` no cuente.
- Una partida simulada: matar enemigos de verdad con `Enemigo.matar()` y ver que avanza.
- Capturas del panel de misiones, la pestaña de cambio y el aviso en la partida.
- `--headless --import` sin errores y `--headless --quit-after 300` sin `ERROR`.

## Al pasarlo a `main`

- El autoload nuevo cambia `project.godot`: esa versión de Android **no tendrá
  parche** y el juego mandará a bajar el `.apk` entero (`publicar.yml` ya lo hace
  solo). `Parches` tiene que seguir el primero de la lista de autoloads.
- La rama `cuentas-clasificacion` toca los mismos archivos (`menu_principal.gd`,
  `principal.gd`, `pantalla_final.gd`): la que se fusione la segunda tendrá conflictos.

## Lo que queda a quien lo construya

- El aspecto exacto del panel, del botón y del punto de aviso (con la paleta y las
  medidas del gacha), y que quepa en 1152 × 648 y en el móvil en vertical.
- Cómo engancharse a la sala secreta y al botín si no hay señal (la más pequeña que
  sirva).
- Los textos de las misiones y los iconos.
