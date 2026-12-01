## Lo que pasa en la partida, para las misiones (Misiones). Lo crea Principal junto al
## RegistroPartida y se engancha a las mismas senales: asi el juego casi no sabe que
## hay misiones.
##
## En cooperativo cada ordenador cuenta lo que ve pasar, como el botin: los enemigos
## espejo tambien avisan al morir.
##
## Todo va a metodos de este nodo y no a funciones anonimas: una anonima conectada a
## un autoload sigue viva al liberarse la partida y da error al volver al menu.
class_name ContadorMisiones
extends Node

## El dorado del gacha, para el aviso de mision completada.
const COLOR_AVISO := Color(1.0, 0.74, 0.36)

## Si cuenta. No en una escena de prueba (Principal no cuelga de la raiz) que no haya
## cambiado el archivo de misiones: contaria en las de quien la lanza. Y deja de
## contar al usar los atajos de prueba en la partida.
var activo: bool = false

var _jugador: Jugador
var _hud: Hud
## Los avisos de mision completada que esperan su turno, y el reloj que los da.
var _avisos: Array[String] = []
var _reloj_avisos: Timer


func _init(jugador: Jugador, hud: Hud) -> void:
	_jugador = jugador
	_hud = hud
	name = "ContadorMisiones"


func _ready() -> void:
	_poner_activo()
	_reloj_avisos = Timer.new()
	_reloj_avisos.one_shot = true
	_reloj_avisos.timeout.connect(_siguiente_aviso)
	add_child(_reloj_avisos)
	# Reiniciar no vuelve a crear Principal (ni este nodo): los atajos de la partida
	# anterior no tienen que quitarle las misiones a la nueva.
	GestorProgreso.partida_reiniciada.connect(_poner_activo)
	_jugador.mejora_recogida.connect(_al_recoger)
	GestorProgreso.partida_ganada.connect(_al_ganar)
	GestorProgreso.partida_perdida.connect(_al_perder)
	Misiones.completada.connect(_al_completar)


## Cada piso nuevo: sus salas, su sala secreta y hasta donde se ha llegado.
func nuevo_piso(numero: int, piso: Piso) -> void:
	for sala in piso.salas():
		sala.enemigo_muerto.connect(_al_morir_enemigo)
		sala.despejada.connect(_al_despejar)
	piso.secreta_descubierta.connect(_al_descubrir)
	# Al final del fotograma: con F7/F8 el piso cambia antes de que el atajo avise
	# (marcar_trucos), y saltar de piso no tiene que contar.
	_llegar.call_deferred(numero)


func marcar_trucos() -> void:
	activo = false


func _poner_activo() -> void:
	activo = get_parent().get_parent() == get_tree().root or Misiones.archivo_cambiado()


func _llegar(numero: int) -> void:
	if activo:
		Misiones.llegar_a_piso(numero)


func _al_morir_enemigo(enemigo: Enemigo) -> void:
	if not activo or enemigo.tipo == null:
		return
	Misiones.contar(&"matar", 1, enemigo.tipo)
	# Lo mismo que da Enemigo._dar_botin: las monedas ganadas jugando.
	Misiones.contar(&"monedas", enemigo.tipo.monedas)


func _al_despejar(_sala: Sala) -> void:
	if activo:
		Misiones.contar(&"salas")


func _al_descubrir(_sala: Sala) -> void:
	if activo:
		Misiones.contar(&"secreta")


## El vendaje no es una ventaja: solo cura.
func _al_recoger(mejora: ObjetoMejora) -> void:
	if activo and not mejora.solo_cura():
		Misiones.contar(&"ventajas")


func _al_ganar() -> void:
	if activo:
		Misiones.contar(&"victoria")
		Misiones.contar(&"partidas")


func _al_perder() -> void:
	if activo:
		Misiones.contar(&"partidas")


## El HUD tiene una sola linea de aviso, y lo que completa la mision (la sala
## secreta, una ventaja) avisa en el mismo fotograma: el de la mision espera a que
## ese se lea (Hud.DURACION_AVISO), y si se completan varias, van una detras de otra.
func _al_completar(mision: Mision) -> void:
	if not activo:
		return
	_avisos.append("Misión completada: %s" % mision.texto)
	if _reloj_avisos.is_stopped():
		_reloj_avisos.start(Hud.DURACION_AVISO)


func _siguiente_aviso() -> void:
	if _avisos.is_empty():
		return
	_hud.avisar(_avisos.pop_front(), COLOR_AVISO)
	if not _avisos.is_empty():
		_reloj_avisos.start(Hud.DURACION_AVISO)
