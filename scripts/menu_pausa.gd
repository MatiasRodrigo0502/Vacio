## Menu de pausa: Escape congela la partida y lo enseña; Escape otra vez, o
## "Continuar", la reanuda.
##
## POR QUE PAUSA EL ARBOL ENTERO (get_tree().paused) Y NO CADA COSA:
## con el arbol en pausa se paran solos el jugador, los enemigos, las bolas, la
## camara y los avisos del HUD, sin que ninguno tenga que saber que existe una
## pausa. Pausar cosa por cosa obligaria a tocar cada script y a acordarse de
## cada una que se anada despues.
##
## Este nodo es el unico que sigue vivo durante la pausa (process_mode =
## ALWAYS en su escena): si se pausara con el resto, no podria oir el Escape
## que la quita.
class_name MenuPausa
extends CanvasLayer

signal reinicio_solicitado
signal menu_solicitado

## En cooperativo: el menu sale, pero el juego sigue (ver modo_cooperativo).
var _sin_congelar: bool = false

@onready var _subtitulo: Label = $Centro/Caja/Subtitulo
@onready var _boton_continuar: Button = $Centro/Caja/BotonContinuar
## Las misiones tambien desde la partida (Matias, 2026-12-01: «al darle al ESC que
## aparezca un apartado para ver las misiones»): el mismo panel que en la portada,
## encima de la pausa. Sigue en la pausa porque cuelga de este nodo (ALWAYS).
var _boton_misiones: Button
var _misiones: PanelMisiones


func _ready() -> void:
	visible = false
	_boton_continuar.pressed.connect(continuar)
	$Centro/Caja/BotonReiniciar.pressed.connect(_al_reiniciar)
	$Centro/Caja/BotonMenu.pressed.connect(_al_ir_al_menu)
	$Centro/Caja/BotonPartidas.pressed.connect(func() -> void: RegistroPartida.abrir_carpeta())
	# En el navegador no hay carpeta que abrir.
	$Centro/Caja/BotonPartidas.visible = not OS.has_feature("web")
	# El disparo automatico tambien aqui, para cambiarlo sin salir de la
	# partida. Encima del volumen.
	var automatico := Controles.boton_disparo_automatico()
	$Centro/Caja.add_child(automatico)
	$Centro/Caja.move_child(automatico, $Centro/Caja/HuecoVolumen.get_index())
	# Y las estadisticas (F3), debajo.
	var estadisticas := Estadisticas.boton()
	$Centro/Caja.add_child(estadisticas)
	$Centro/Caja.move_child(estadisticas, $Centro/Caja/HuecoVolumen.get_index())
	_montar_misiones()


## Copiado de «Reiniciar partida», para que sea igual que los de la escena, y
## debajo de «Continuar».
func _montar_misiones() -> void:
	_boton_misiones = $Centro/Caja/BotonReiniciar.duplicate()
	_boton_misiones.name = "BotonMisiones"
	$Centro/Caja.add_child(_boton_misiones)
	$Centro/Caja.move_child(_boton_misiones, _boton_continuar.get_index() + 1)
	_boton_misiones.pressed.connect(_mostrar_misiones.bind(true))
	_misiones = PanelMisiones.new()
	_misiones.cerrado.connect(_mostrar_misiones.bind(false))
	add_child(_misiones)
	Misiones.cambiado.connect(_poner_boton_misiones)
	_poner_boton_misiones()


## «Misiones · 2» si hay para reclamar, como en la portada.
func _poner_boton_misiones() -> void:
	var cuantas := Misiones.por_reclamar()
	_boton_misiones.text = "Misiones · %d" % cuantas if cuantas > 0 else "Misiones"


func _mostrar_misiones(visible_ahora: bool) -> void:
	if visible_ahora:
		_misiones.abrir()
		return
	_misiones.visible = false
	_boton_misiones.grab_focus()


func _unhandled_input(evento: InputEvent) -> void:
	if not evento.is_action_pressed("pausar"):
		return
	if _misiones.visible:
		# Escape cierra las misiones y vuelve a la pausa, sin quitarla.
		_mostrar_misiones(false)
	elif visible:
		continuar()
	elif not GestorProgreso.partida_terminada:
		pausar()
	else:
		# Con la partida acabada ya esta la pantalla final, que tiene sus
		# propios botones: una pausa encima no pintaria nada. Y Escape se deja
		# pasar: alli vuelve atras desde la eleccion de mago.
		return
	get_viewport().set_input_as_handled()


## En cooperativo la pausa no congela el juego (los demas siguen jugando) y
## no se puede reiniciar, que seria solo para uno. Lo pone Principal.
func modo_cooperativo() -> void:
	_sin_congelar = true
	$Centro/Caja/BotonReiniciar.visible = false
	$Centro/Caja/BotonMenu.text = "Salir de la sala"


func pausar() -> void:
	var datos := GestorProgreso.obtener_datos_piso(GestorProgreso.piso_actual)
	var capa := datos.nombre_capa.to_upper() if datos != null else ""
	_subtitulo.text = "Piso %d de %d  ·  %s" % [
		GestorProgreso.piso_actual, GestorProgreso.total_pisos(), capa]
	visible = true
	if not _sin_congelar:
		get_tree().paused = true
	# El foco en "Continuar", para que con el teclado baste con Enter.
	_boton_continuar.grab_focus()


func continuar() -> void:
	visible = false
	_misiones.visible = false
	get_tree().paused = false
	# Sin esto el boton se quedaria con el foco, escondido, y un Enter o un
	# Espacio en mitad de la partida lo pulsaria.
	get_viewport().gui_release_focus()


## La pausa se quita ANTES de avisar: reiniciar construye un piso nuevo, y
## volver al menu cambia de escena; con el arbol en pausa, lo nuevo naceria
## congelado.
func _al_reiniciar() -> void:
	continuar()
	reinicio_solicitado.emit()


func _al_ir_al_menu() -> void:
	continuar()
	menu_solicitado.emit()
