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


func _init(jugador: Jugador, hud: Hud) -> void:
	_jugador = jugador
	_hud = hud
	name = "ContadorMisiones"


func _ready() -> void:
	activo = get_parent().get_parent() == get_tree().root or Misiones.archivo_cambiado()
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
	if activo:
		Misiones.llegar_a_piso(numero)


func marcar_trucos() -> void:
	activo = false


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


func _al_completar(mision: Mision) -> void:
	if activo:
		_hud.avisar("Misión completada: %s" % mision.texto, COLOR_AVISO)
