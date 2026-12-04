## Una toma del trailer jugada de verdad: monta Principal con el mago y el piso de la
## toma, lleva al jugador a la sala que toca y lo juega con GuionMago. El jugador es
## invencible (no se ve en ningun sitio) y el texto de los atajos de prueba se quita.
##
## Los primeros `preparar` segundos van tapados de negro: montar el piso, mover al
## jugador y que la camara llegue tarda, y el montaje se los salta.
##
## Que hace cada clave de la toma (DirectorTrailer.TOMAS):
## - piso, mago (el archivo de resources/personajes sin .tres) y preparar.
## - sala: «pelea» (la sala de pelea numero `indice`, de las que tienen mas enemigos),
##   «jefe» (entra desde la antesala) o «secreta» (rompe la pared y abre el cofre).
## - especial: segundos (desde el principio de la toma) en que saca su especial.
## - companeros: otros magos que juegan a su lado, para la del cooperativo.
## - vision: lo que se ve alrededor del mago (DatosPiso.radio_vision). Jugando son 495
##   y se ve la sala entera, pero en un proyector el mago queda diminuto: en el
##   trailer la camara va mas cerca y le sigue.
class_name TomasPartida
extends Node

const ESCENA_PRINCIPAL := "res://scenes/Principal.tscn"
## Lo que se mantiene pulsado el especial: la carga dura 0,75 s y hay que soltarlo.
const PULSAR_ESPECIAL: float = 0.95
## Velocidad de los companeros: la de un mago normal.
const VELOCIDAD_COMPANERO: float = 200.0
const CADENCIA_COMPANERO: float = 0.5
const VISION: float = 300.0

var toma: Dictionary
var _principal: Node
var _jugador: Jugador
var _piso: Piso
var _cabeza: GuionMago
var _tiempo: float = 0.0
var _listo: bool = false
var _tapa: CanvasLayer
var _especiales: Array = []
var _soltar_en: float = -1.0
## La pared secreta: hacia donde disparar hasta romperla (ZERO: ya rota o no hay).
var _pared_secreta: Vector2 = Vector2.ZERO
var _sala_secreta: Sala
## Cada companero: {mago (MagoRemoto), cabeza, posicion, espera, personaje}.
var _companeros: Array[Dictionary] = []


func _init(datos: Dictionary) -> void:
	toma = datos
	# La ruleta del cofre pausa el juego: la toma tiene que seguir contando.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_especiales = toma.get("especial", []).duplicate()


func _ready() -> void:
	_tapa = CanvasLayer.new()
	_tapa.layer = 95
	var negro := ColorRect.new()
	negro.color = Color.BLACK
	negro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tapa.add_child(negro)
	add_child(_tapa)
	# Lo de los ajustes que podria cambiar la toma: el disparo lo decide el guion.
	Controles.disparo_automatico = false
	GestorProgreso.elegir_personaje(_personaje(toma.mago))
	_principal = load(ESCENA_PRINCIPAL).instantiate()
	add_child(_principal)
	await get_tree().process_frame
	for hijo in _principal.get_children():
		if hijo is AtajosPrueba:
			hijo.queue_free()
	_jugador = _principal.get_node("Jugador")
	_jugador.invencible = true
	if toma.piso != 1:
		GestorProgreso.ir_a_piso(toma.piso)
	for i in 3:
		await get_tree().physics_frame
	_piso = _principal._piso_actual
	# En memoria, no en el .tres: Principal la vuelve a aplicar en cada cambio de sala.
	_piso.datos.radio_vision = toma.get("vision", VISION)
	_cabeza = GuionMago.new(1.0)
	match toma.get("sala", "pelea"):
		"jefe":
			_ir_al_jefe()
		"secreta":
			_ir_a_la_secreta()
		_:
			_ir_a_pelea(toma.get("indice", 0))
	var lado := -1.0
	for nombre in toma.get("companeros", []):
		_anadir_companero(nombre, lado)
		lado = -lado
	_listo = true


func _personaje(nombre: String) -> PersonajeJugable:
	return load("res://resources/personajes/%s.tres" % nombre)


func _process(delta: float) -> void:
	_tiempo += delta
	if _tapa != null and _tiempo >= toma.preparar:
		_tapa.queue_free()
		_tapa = null


func _physics_process(delta: float) -> void:
	if not _listo or not is_instance_valid(_jugador):
		return
	var sala := _piso.sala_actual()
	var decision := _cabeza.pensar(_jugador.centro_colision(), sala)
	ControlesTactiles.movimiento = decision.mover
	ControlesTactiles.apuntado = decision.apuntar
	if _pared_secreta != Vector2.ZERO:
		_seguir_la_secreta()
	_usar_especial()
	for companero in _companeros:
		_mover_companero(companero, delta)


## El especial: pulsar el espacio hacia donde apunta (o hacia delante), y soltarlo.
func _usar_especial() -> void:
	if _soltar_en >= 0.0 and _tiempo >= _soltar_en:
		Input.action_release("cargar_ataque_teclado")
		ControlesTactiles.especial = Vector2.ZERO
		_soltar_en = -1.0
	if _especiales.is_empty() or _tiempo < _especiales[0]:
		return
	_especiales.pop_front()
	var hacia := ControlesTactiles.apuntado
	ControlesTactiles.especial = hacia if hacia != Vector2.ZERO else _jugador.direccion_mirada()
	Input.action_press("cargar_ataque_teclado")
	_soltar_en = _tiempo + PULSAR_ESPECIAL


## Las salas de pelea, de mas a menos enemigos, y el jugador en la que toca, a un lado
## para que la pelea quede delante.
func _ir_a_pelea(indice: int) -> void:
	var salas: Array[Sala] = []
	for sala in _piso.salas():
		if sala.tipo in [MapaSalas.Tipo.NORMAL, MapaSalas.Tipo.OBJETO, MapaSalas.Tipo.SALIDA] \
				and sala.enemigos().size() > 0:
			salas.append(sala)
	salas.sort_custom(func(a: Sala, b: Sala) -> bool: return a.enemigos().size() > b.enemigos().size())
	var sala := salas[clampi(indice, 0, salas.size() - 1)]
	var centro := sala.rect_suelo_global().get_center()
	_llevar(_sitio(centro + Vector2(-320.0, 60.0), sala))


func _ir_al_jefe() -> void:
	var antesala: Sala = null
	var jefe: Sala = null
	for sala in _piso.salas():
		if sala.tipo == MapaSalas.Tipo.ANTESALA:
			antesala = sala
		elif sala.tipo == MapaSalas.Tipo.JEFE:
			jefe = sala
	var desde := antesala.rect_suelo_global().get_center()
	var hasta := jefe.rect_suelo_global().get_center()
	_llevar(desde + (hasta - desde).normalized() * 260.0)
	_cabeza.destino = hasta


## Al lado de la pared que esconde la puerta, mirandola: dispara hasta romperla y
## luego va al cofre.
func _ir_a_la_secreta() -> void:
	var sala_de_al_lado: Sala = null
	for sala in _piso.salas():
		if sala.tiene_puerta_secreta():
			sala_de_al_lado = sala
		elif sala.tipo == MapaSalas.Tipo.SECRETA:
			_sala_secreta = sala
	for enemigo in sala_de_al_lado.enemigos():
		enemigo.matar()
	var direccion := Vector2(sala_de_al_lado.puerta_secreta)
	var suelo := sala_de_al_lado.rect_suelo_global()
	var hasta_pared := absf(direccion.x) * suelo.size.x * 0.5 + absf(direccion.y) * suelo.size.y * 0.5
	_llevar(_sitio(suelo.get_center() + direccion * (hasta_pared - 300.0), sala_de_al_lado))
	_pared_secreta = direccion
	_cabeza.dispara = false


func _seguir_la_secreta() -> void:
	if _sala_secreta.oculta:
		ControlesTactiles.movimiento = Vector2.ZERO
		ControlesTactiles.apuntado = _pared_secreta
		return
	# Rota: al cofre, que esta en el centro de la sala secreta.
	_pared_secreta = Vector2.ZERO
	_cabeza.destino = _sala_secreta.rect_suelo_global().get_center()


func _sitio(punto: Vector2, sala: Sala) -> Vector2:
	var libre: Variant = _piso.sitio_libre_cerca(punto, sala, 24.0)
	return libre if libre != null else punto


func _llevar(punto: Vector2) -> void:
	_jugador.global_position = punto
	_jugador.velocity = Vector2.ZERO


## Un mago mas, como los de los demas jugadores en cooperativo (MagoRemoto), movido
## por su propia cabeza. Sus disparos son bolas de verdad (lanzar_bola_remota): fuera
## del cooperativo, Red.es_espejo() es falso y dan a los enemigos.
func _anadir_companero(nombre: String, lado: float) -> void:
	var personaje := _personaje(nombre)
	var numero := _companeros.size() + 2
	var mago := MagoRemoto.new(personaje, numero)
	_principal.add_child(mago)
	var posicion := _jugador.global_position + Vector2(-90.0 * lado, 110.0 * (numero - 1.5))
	_companeros.append({"mago": mago, "cabeza": GuionMago.new(lado), "posicion": posicion,
		"espera": 0.2 * numero, "personaje": personaje, "lado": &"abajo"})


func _mover_companero(companero: Dictionary, delta: float) -> void:
	var sala := _piso.sala_en(companero.posicion)
	var decision: Dictionary = companero.cabeza.pensar(companero.posicion + Vector2(0.0, -16.0), sala)
	companero.posicion += decision.mover * VELOCIDAD_COMPANERO * delta
	var mira: Vector2 = decision.apuntar if decision.apuntar != Vector2.ZERO else decision.mover
	if mira != Vector2.ZERO:
		companero.lado = _jugador._lado(mira)
	var andando: bool = decision.mover != Vector2.ZERO
	companero.mago.recibir(companero.posicion, StringName(("caminar_" if andando else "quieto_") + companero.lado),
		Color.WHITE, false)
	companero.espera -= delta
	if decision.apuntar != Vector2.ZERO and companero.espera <= 0.0:
		companero.espera = CADENCIA_COMPANERO
		var personaje: PersonajeJugable = companero.personaje
		_principal.lanzar_bola_remota({"direccion": decision.apuntar, "velocidad": _jugador.velocidad_bola,
			"radio": _jugador.radio_bola, "color": personaje.color_disparo, "color_halo": personaje.halo_disparo,
			"dano": 10.0, "cargada": false, "atraviesa": false, "alcance": 1800.0, "agujero": false,
			"desde": companero.posicion + Vector2(0.0, -16.0)}, personaje)
