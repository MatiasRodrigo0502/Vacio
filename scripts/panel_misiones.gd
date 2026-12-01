## Las misiones diarias y semanales (Misiones), en la portada: cuanto se lleva de cada
## una, que da, cuanto falta para que cambien y «Reclamar» en las completas. Pedido
## por Matias el 2026-12-01.
##
## Montado por codigo, como el gacha, y con su fondo y sus colores: una mision nueva
## es un .tres mas y sale aqui sola.
class_name PanelMisiones
extends Control

signal cerrado

const COLOR_TITULO := PanelGacha.COLOR_TITULO
const COLOR_TEXTO := PanelGacha.COLOR_TEXTO
const COLOR_APAGADO := PanelGacha.COLOR_APAGADO
const COLOR_HECHA := Color(0.55, 0.9, 0.55)
const FONDO := PanelGacha.FONDO
const ALTO_FILA: float = 58.0
## La barra y Reclamar, que destaquen sobre el fondo oscuro (Matias, 2026-12-01: «se
## ve muy parecido al color del fondo y no se distingue muy bien»): carril negro con
## borde, relleno dorado mientras avanza y verde al completarla; Reclamar en dorado
## con la letra oscura y un brillo que late, y su fila con borde dorado.
const COLOR_DORADO := Color(1.0, 0.74, 0.36)
const COLOR_RELLENO := Color(0.95, 0.66, 0.22)
const COLOR_RELLENO_HECHO := Color(0.42, 0.86, 0.42)
const COLOR_CARRIL := Color(0.0, 0.0, 0.0, 0.6)
const COLOR_BORDE_CARRIL := Color(1.0, 1.0, 1.0, 0.22)
const COLOR_LETRA_RECLAMAR := Color(0.16, 0.08, 0.02)

var _lista: VBoxContainer
var _volver: Button
## Mirar las misiones puede cambiarlas (si acaba de pasar la medianoche), y eso avisa
## con Misiones.cambiado, que vuelve a rellenar: sin esto, la lista salia dos veces.
var _rellenando: bool = false
## Tipo -> la etiqueta de su cabecera, para la cuenta atras.
var _cabeceras: Dictionary = {}


func _init() -> void:
	name = "PanelMisiones"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func _ready() -> void:
	var margen := MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		margen.add_theme_constant_override("margin_" + lado, 26)
	for lado in ["top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 14)
	add_child(margen)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 12)
	margen.add_child(caja)
	caja.add_child(_cabecera())
	# Con desplazamiento: en el movil en vertical no caben las seis filas.
	var desliza := ScrollContainer.new()
	desliza.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desliza.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	caja.add_child(desliza)
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 8)
	desliza.add_child(_lista)
	var reloj := Timer.new()
	reloj.wait_time = 1.0
	reloj.timeout.connect(_poner_cuentas_atras)
	add_child(reloj)
	reloj.start()
	Misiones.cambiado.connect(_al_cambiar)


func abrir() -> void:
	visible = true
	_rellenar()
	# El foco dentro: si no, se queda en el boton de la portada, tapado por el panel,
	# y con las flechas se pulsan a ciegas los de debajo.
	_volver.grab_focus()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), FONDO)


func _al_cambiar() -> void:
	if visible:
		_rellenar()


func _rellenar() -> void:
	if _rellenando:
		return
	_rellenando = true
	for hijo in _lista.get_children():
		_lista.remove_child(hijo)
		hijo.queue_free()
	_cabeceras.clear()
	for tipo in Misiones.TIPOS:
		var cabecera := _etiqueta("", 22, COLOR_TITULO)
		_cabeceras[tipo] = cabecera
		_lista.add_child(cabecera)
		for mision in Misiones.activas(tipo):
			_lista.add_child(_fila(mision))
	_rellenando = false
	_poner_cuentas_atras()


func _poner_cuentas_atras() -> void:
	if not visible:
		return
	for tipo: String in _cabeceras:
		var nombre := "Diarias" if tipo == "diarias" else "Semanales"
		_cabeceras[tipo].text = "%s · cambian en %s" % [nombre, tiempo_que_falta(Misiones.segundos_para_cambio(tipo))]


## «3 d 4 h», «5 h 12 min» o «42 min».
static func tiempo_que_falta(segundos: int) -> String:
	var minutos := maxi(segundos, 0) / 60
	var horas := minutos / 60
	if horas >= 24:
		return "%d d %d h" % [horas / 24, horas % 24]
	if horas >= 1:
		return "%d h %d min" % [horas, minutos % 60]
	return "%d min" % maxi(minutos, 1)


# --- Montaje -----------------------------------------------------------------

func _cabecera() -> Control:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	var titulo := _etiqueta("MISIONES", 32, COLOR_TITULO)
	titulo.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.0))
	titulo.add_theme_constant_override("outline_size", 6)
	fila.add_child(titulo)
	var ayuda := _etiqueta("Las diarias cambian a medianoche; las semanales, el lunes.", 15, COLOR_APAGADO)
	ayuda.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(ayuda)
	var hueco := Control.new()
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(hueco)
	var monedero := Monedero.new()
	monedero.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(monedero)
	_volver = Button.new()
	_volver.text = "Volver"
	_volver.custom_minimum_size = Vector2(130.0, 40.0)
	_volver.add_theme_font_size_override("font_size", 17)
	_volver.pressed.connect(_cerrar)
	fila.add_child(_volver)
	return fila


func _cerrar() -> void:
	cerrado.emit()


## Una mision: lo que pide con su barra, lo que da y, a la derecha, Reclamar (o
## «Cobrada»).
func _fila(mision: Mision) -> Control:
	var fondo := PanelContainer.new()
	var caja := StyleBoxFlat.new()
	caja.bg_color = Color(1.0, 1.0, 1.0, 0.05)
	caja.set_corner_radius_all(6)
	caja.content_margin_left = 14.0
	caja.content_margin_right = 14.0
	caja.content_margin_top = 6.0
	caja.content_margin_bottom = 6.0
	fondo.add_theme_stylebox_override("panel", caja)
	fondo.custom_minimum_size.y = ALTO_FILA
	if Misiones.completa(mision) and not Misiones.cobrada(mision):
		caja.bg_color = Color(COLOR_DORADO, 0.1)
		caja.border_color = COLOR_DORADO
		caja.set_border_width_all(2)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 16)
	fondo.add_child(fila)

	var izquierda := VBoxContainer.new()
	izquierda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	izquierda.add_theme_constant_override("separation", 4)
	fila.add_child(izquierda)
	var cobrada := Misiones.cobrada(mision)
	var completa := Misiones.completa(mision)
	izquierda.add_child(_etiqueta(mision.texto, 18, COLOR_APAGADO if cobrada else COLOR_TEXTO))
	var avance := HBoxContainer.new()
	avance.add_theme_constant_override("separation", 10)
	izquierda.add_child(avance)
	var barra := ProgressBar.new()
	barra.show_percentage = false
	barra.max_value = mision.objetivo
	barra.value = Misiones.progreso(mision)
	barra.custom_minimum_size = Vector2(0.0, 14.0)
	barra.add_theme_stylebox_override("background", _caja_barra(COLOR_CARRIL, COLOR_BORDE_CARRIL))
	barra.add_theme_stylebox_override("fill", _caja_barra(COLOR_RELLENO_HECHO if completa else COLOR_RELLENO, Color.TRANSPARENT))
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avance.add_child(barra)
	var cuenta := _etiqueta("%d/%d" % [Misiones.progreso(mision), mision.objetivo], 15, COLOR_HECHA if completa else COLOR_APAGADO)
	cuenta.custom_minimum_size.x = 90.0
	avance.add_child(cuenta)

	fila.add_child(_recompensa(mision))

	var derecha := CenterContainer.new()
	derecha.custom_minimum_size.x = 150.0
	fila.add_child(derecha)
	if cobrada:
		derecha.add_child(_etiqueta("Cobrada ✓", 16, COLOR_HECHA))
	elif completa:
		var reclamar := Button.new()
		reclamar.name = "Reclamar"
		reclamar.text = "Reclamar"
		reclamar.custom_minimum_size = Vector2(140.0, 40.0)
		reclamar.add_theme_font_size_override("font_size", 18)
		_estilo_reclamar(reclamar)
		reclamar.pressed.connect(_reclamar.bind(mision, reclamar))
		derecha.add_child(reclamar)
	return fondo


func _caja_barra(color: Color, borde: Color) -> StyleBoxFlat:
	var caja := StyleBoxFlat.new()
	caja.bg_color = color
	caja.set_corner_radius_all(5)
	if borde.a > 0.0:
		caja.border_color = borde
		caja.set_border_width_all(1)
	return caja


func _estilo_reclamar(boton: Button) -> void:
	var estados := {"normal": COLOR_DORADO, "hover": COLOR_DORADO.lightened(0.2),
		"pressed": COLOR_DORADO.darkened(0.2), "focus": COLOR_DORADO.lightened(0.2),
		"disabled": COLOR_DORADO.darkened(0.5)}
	for estado: String in estados:
		var caja := StyleBoxFlat.new()
		caja.bg_color = estados[estado]
		caja.set_corner_radius_all(6)
		if estado == "focus":
			# Solo el borde: el foco se pinta encima de los otros estados, y opaco
			# tapaba el apagado.
			caja.draw_center = false
			caja.border_color = Color.WHITE
			caja.set_border_width_all(2)
		boton.add_theme_stylebox_override(estado, caja)
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		boton.add_theme_color_override(color, COLOR_LETRA_RECLAMAR)
	# Late despacio: lo que se puede cobrar se ve de un vistazo.
	var latido := boton.create_tween().set_loops()
	latido.tween_property(boton, "self_modulate", Color(1.25, 1.25, 1.25), 0.6).set_trans(Tween.TRANS_SINE)
	latido.tween_property(boton, "self_modulate", Color.WHITE, 0.6).set_trans(Tween.TRANS_SINE)


## Lo que da: un diamante dibujado como el del monedero y el numero (y las monedas,
## si da).
func _recompensa(mision: Mision) -> Control:
	var caja := HBoxContainer.new()
	caja.custom_minimum_size.x = 120.0
	caja.add_theme_constant_override("separation", 6)
	for que in [["diamante", mision.diamantes], ["moneda", mision.monedas]]:
		if que[1] <= 0:
			continue
		var icono := Control.new()
		icono.custom_minimum_size = Vector2(24.0, 24.0)
		icono.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var es_diamante: bool = que[0] == "diamante"
		icono.draw.connect(_pintar_icono.bind(icono, es_diamante))
		caja.add_child(icono)
		var numero := _etiqueta(str(que[1]), 19, Monedero.COLOR_DIAMANTE if es_diamante else Monedero.COLOR_MONEDA)
		numero.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		caja.add_child(numero)
	return caja


func _pintar_icono(icono: Control, es_diamante: bool) -> void:
	if es_diamante:
		Monedero.pintar_diamante(icono, icono.size * 0.5, 9.0)
	else:
		Monedero.pintar_moneda(icono, icono.size * 0.5, 9.0)


## Se apaga al momento: un doble clic no cobra dos veces (Misiones.reclamar tampoco
## lo dejaria, pero asi ni se intenta).
func _reclamar(mision: Mision, boton: Button) -> void:
	boton.disabled = true
	if Misiones.reclamar(mision):
		Sonido.tocar(&"gacha_revelar")
	# La fila se vuelve a montar y el boton que tenia el foco ya no esta.
	_volver.grab_focus.call_deferred()


func _etiqueta(texto: String, tamano: int, color: Color) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.add_theme_color_override("font_color", color)
	etiqueta.autowrap_mode = TextServer.AUTOWRAP_OFF
	return etiqueta
