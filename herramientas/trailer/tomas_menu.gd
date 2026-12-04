## Una toma del trailer en el menu: la portada, el ranking, las misiones o una
## cinematica del gacha. Antes de montar la portada se rellena una base de cuentas de
## mentira (la de verdad no se toca: Cuentas.usar_base a un archivo propio, y user://
## ya esta en la carpeta de la grabacion), para que el ranking tenga a quien ensenar y
## no salga el panel de entrar.
##
## Claves de la toma (DirectorTrailer.TOMAS): `pantalla` = «portada», «ranking»,
## «misiones» o «gacha».
class_name TomasMenu
extends Node

const ESCENA_MENU := "res://scenes/MenuPrincipal.tscn"
const BASE := "user://trailer.db"
const CONTRASENA := "trailer"
## Quien entra al final (su fila sale en dorado) y las partidas de cada uno: nick, mago,
## piso, si gano y cuanto tardo. Inventadas para ensenar el ranking.
const QUIEN_JUEGA := "Matías"
const PARTIDAS := [
	["Daniel", "Mago rojo", 12, true, 2851.0],
	["Matías", "Mago oscuro", 12, true, 2474.0],
	["Yaser", "Mago blanco", 11, false, 2630.0],
	["Yaser", "Mago blanco", 12, true, 3120.0],
	["Lucía", "Mago verde", 9, false, 1904.0],
	["Hugo", "Mago rojo", 7, false, 1255.0],
	["Matías", "Mago verde", 10, false, 2210.0],
	["Daniel", "Mago oscuro", 8, false, 1460.0],
]

var toma: Dictionary
var _menu: Node
var _cinematica: CinematicaGacha


func _init(datos: Dictionary) -> void:
	toma = datos
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_preparar_cuentas()
	if toma.pantalla == "gacha":
		_cinematica_gacha()
		return
	_menu = load(ESCENA_MENU).instantiate()
	add_child(_menu)
	await get_tree().process_frame
	await get_tree().process_frame
	# Sin la version de abajo a la derecha (Matias: «quita lo de la version en el
	# trailer»); grabando desde Godot diria ademas «versión en desarrollo».
	var version := _menu.get_node_or_null("Version")
	if version != null:
		version.visible = false
	match toma.pantalla:
		"ranking":
			_menu._mostrar_ranking(true)
		"misiones":
			_dar_progreso()
			_menu._mostrar_misiones(true)


## Una base nueva en cada grabacion, con las cuentas y sus partidas, y dentro la de
## QUIEN_JUEGA (con la sesion guardada, como si ya hubiera entrado antes).
func _preparar_cuentas() -> void:
	if FileAccess.file_exists(BASE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BASE))
	Cuentas.usar_base(BASE)
	var hechas := {}
	for p in PARTIDAS:
		var nick: String = p[0]
		if not hechas.has(nick):
			Cuentas.crear(nick, CONTRASENA)
			hechas[nick] = true
		else:
			Cuentas.entrar(nick, CONTRASENA)
		Cuentas.apuntar_partida({"empezada": "2026-11-%dT18:00:00" % (20 + hechas.size() * 2), "version": "0.91",
			"mago": p[1], "resultado": "victoria" if p[3] else "derrota", "piso_alcanzado": p[2],
			"segundos": p[4], "jugadores": 1, "trucos": false})
	Cuentas.entrar(QUIEN_JUEGA, CONTRASENA)
	Coleccion.monedas = 2450
	Coleccion.diamantes = 85


## Algo hecho en cada mision, para que las barras no salgan vacias: con
## contar() de lo que cuenta cada una (matar, salas, monedas...), como en una partida.
func _dar_progreso() -> void:
	for tipo in ["diarias", "semanales"]:
		for mision in Misiones.activas(tipo):
			var falta := maxi(1, int(mision.objetivo * (0.45 if tipo == "semanales" else 0.8)))
			var tipo_enemigo: TipoEnemigo = mision.enemigos[0] if not mision.enemigos.is_empty() else null
			Misiones.contar(mision.evento, falta, tipo_enemigo)


## La cinematica de una S+ de skins, sola sobre la portada quieta, como sale al tirar.
func _cinematica_gacha() -> void:
	var fondo := TextureRect.new()
	fondo.texture = load("res://assets/portada/portada_quieta.jpg")
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(fondo)
	var tirada: TiradaGacha = Coleccion.gacha_skins
	var tier := tirada.tier_maximo()
	var skin: Resource = null
	for cosa in Coleccion.catalogo_de(tirada):
		if cosa.tier == tier and (skin == null or String(cosa.resource_path).contains(toma.get("skin", ""))):
			skin = cosa
	var cinematica := CinematicaGacha.new()
	_cinematica = cinematica
	add_child(cinematica)
	var resultados: Array[Dictionary] = [{"objeto": skin, "tier": tier, "nuevo": true, "devuelto": 0,
		"garantizada": false}]
	cinematica.empezar(tirada, resultados)


## Los botones de la cinematica (Saltar, Seguir, Otra vez) no los pulsa nadie en el
## trailer y estorban al rotulo: fuera. Se miran en cada fotograma porque la
## cinematica los ensena al acabar.
func _process(_delta: float) -> void:
	if _cinematica == null:
		return
	for boton in _cinematica.find_children("*", "Button", true, false):
		boton.visible = false
