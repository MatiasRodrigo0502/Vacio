## Entrar o crear una cuenta (Cuentas), encima de la portada. Solo en Windows y solo
## si no hay sesion guardada: despues el juego entra solo (Matias, 2026-12-04: «que
## se guarde automaticamente para no tener que poner la contrasena siempre»).
##
## Crear pide solo el nick y la contrasena (Matias, el mismo dia). Un solo formulario
## para las dos pestanas: lo unico que cambia es el boton y lo que hace.
##
## Sin cuenta no se cierra: en Windows se juega con cuenta, porque lo ganado tiene que
## ser de alguien (si no, el ranking se veria justo y el dinero no).
class_name PanelCuenta
extends Control

## Al entrar en una cuenta (creandola o no).
signal dentro

const ANCHO_CAJA: float = 420.0
const COLOR_ERROR := Color(1.0, 0.55, 0.55)

var campo_nick: LineEdit
var campo_contrasena: LineEdit
var boton_aceptar: Button
var etiqueta_error: Label
var _pestana_entrar: Button
var _pestana_crear: Button
var _crear: bool = false


func _init() -> void:
	name = "PanelCuenta"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = PaletaPortada.tema()
	# Para el raton de lo de debajo: sin esto se podria pulsar «Jugar» detras.
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	var fondo := ColorRect.new()
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.color = Color(PaletaPortada.FONDO, 0.88)
	add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var marco := PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = PaletaPortada.CAJA
	estilo.border_color = PaletaPortada.BORDE_ENCIMA
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(8)
	estilo.set_content_margin_all(24)
	marco.add_theme_stylebox_override("panel", estilo)
	centro.add_child(marco)
	var caja := VBoxContainer.new()
	caja.custom_minimum_size.x = ANCHO_CAJA
	caja.add_theme_constant_override("separation", 12)
	marco.add_child(caja)

	var titulo := Label.new()
	titulo.text = "TU CUENTA"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 30)
	titulo.add_theme_color_override("font_color", PaletaPortada.TITULO)
	caja.add_child(titulo)

	var pestanas := HBoxContainer.new()
	pestanas.add_theme_constant_override("separation", 8)
	var grupo := ButtonGroup.new()
	_pestana_entrar = _boton_pestana("Entrar", grupo)
	_pestana_crear = _boton_pestana("Crear cuenta", grupo)
	_pestana_entrar.pressed.connect(ver_pestana.bind(false))
	_pestana_crear.pressed.connect(ver_pestana.bind(true))
	pestanas.add_child(_pestana_entrar)
	pestanas.add_child(_pestana_crear)
	caja.add_child(pestanas)

	campo_nick = _campo("Nick", false)
	campo_nick.max_length = Cuentas.LARGO_NICK
	caja.add_child(campo_nick)
	campo_contrasena = _campo("Contraseña", true)
	caja.add_child(campo_contrasena)
	# Intro en el nick pasa a la contrasena, y en la contrasena acepta.
	campo_nick.text_submitted.connect(func(_t: String) -> void: campo_contrasena.grab_focus())
	campo_contrasena.text_submitted.connect(func(_t: String) -> void: _aceptar())

	etiqueta_error = Label.new()
	etiqueta_error.add_theme_color_override("font_color", COLOR_ERROR)
	etiqueta_error.add_theme_font_size_override("font_size", 15)
	etiqueta_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(etiqueta_error)

	boton_aceptar = Button.new()
	boton_aceptar.custom_minimum_size.y = 44
	boton_aceptar.add_theme_font_size_override("font_size", 20)
	boton_aceptar.pressed.connect(_aceptar)
	caja.add_child(boton_aceptar)

	# La primera vez en el ordenador no hay cuentas: se empieza por crear una.
	ver_pestana(Cuentas.cuantas_cuentas() == 0)
	get_viewport().gui_focus_changed.connect(_al_cambiar_foco)


func abrir() -> void:
	visible = true
	campo_contrasena.text = ""
	etiqueta_error.text = ""
	ver_pestana(Cuentas.cuantas_cuentas() == 0)
	campo_nick.grab_focus()


func ver_pestana(crear: bool) -> void:
	_crear = crear
	_pestana_crear.set_pressed_no_signal(crear)
	_pestana_entrar.set_pressed_no_signal(not crear)
	boton_aceptar.text = "Crear cuenta" if crear else "Entrar"
	etiqueta_error.text = ""


func _unhandled_input(evento: InputEvent) -> void:
	# Que Escape no llegue a la portada (cerraria un panel de debajo) ni lo cierre.
	if visible and evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()


## Con el teclado (Tab, flechas) el foco podia irse a los botones de la portada, que
## estan debajo, e Intro empezaba a jugar sin cuenta. Mientras se ve, se queda dentro.
func _al_cambiar_foco(control: Control) -> void:
	if visible and control != null and not is_ancestor_of(control):
		campo_nick.grab_focus.call_deferred()


func _aceptar() -> void:
	var nick := campo_nick.text
	var contrasena := campo_contrasena.text
	var error := Cuentas.crear(nick, contrasena) if _crear else Cuentas.entrar(nick, contrasena)
	if not error.is_empty():
		etiqueta_error.text = error
		return
	campo_contrasena.text = ""
	visible = false
	dentro.emit()


func _campo(pista: String, secreto: bool) -> LineEdit:
	var campo := LineEdit.new()
	campo.placeholder_text = pista
	campo.secret = secreto
	campo.custom_minimum_size.y = 40
	campo.add_theme_font_size_override("font_size", 18)
	# Los morados de la portada: el tema (PaletaPortada.tema) solo pinta botones.
	for estado: String in ["normal", "focus"]:
		var caja := StyleBoxFlat.new()
		caja.bg_color = PaletaPortada.FONDO
		caja.border_color = PaletaPortada.BORDE_PULSADO if estado == "focus" else PaletaPortada.BORDE
		caja.set_border_width_all(2 if estado == "focus" else 1)
		caja.set_corner_radius_all(4)
		caja.content_margin_left = 10
		caja.content_margin_right = 10
		campo.add_theme_stylebox_override(estado, caja)
	campo.add_theme_color_override("font_color", PaletaPortada.TEXTO)
	campo.add_theme_color_override("font_placeholder_color", PaletaPortada.FLOJO)
	return campo


func _boton_pestana(texto: String, grupo: ButtonGroup) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.toggle_mode = true
	boton.button_group = grupo
	boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boton.custom_minimum_size.y = 36
	boton.add_theme_font_size_override("font_size", 17)
	return boton
