## La pestana «Cambio» del gacha: monedas por diamantes (CambioMoneda, en
## resources/gacha/cambio.tres). Pedida por Matias el 2026-12-01 y rehecha el mismo
## dia («es muy basica»): un mostrador con el cambio dibujado (las monedas, una
## flecha que corre y el diamante brillando), cuantos cambios se hacen de golpe,
## lo que se paga, lo que se recibe y con cuanto se queda uno, y al cambiar las
## monedas vuelan al diamante.
##
## Aparte del PanelGacha (un archivo por unidad de trabajo): el panel solo la pone en
## el sitio de sus dos columnas.
class_name VistaCambio
extends CenterContainer

const COLOR_DORADO := PanelMisiones.COLOR_DORADO
const COLOR_TEXTO := PanelGacha.COLOR_TEXTO
const COLOR_APAGADO := PanelGacha.COLOR_APAGADO
const COLOR_FALTA := Color(1.0, 0.45, 0.4)
const COLOR_MOSTRADOR := Color(0.11, 0.07, 0.13, 0.92)
const MAXIMO: int = 99
## Las atajos de cantidad; 0 es «Max», lo que llegue.
const ATAJOS: Array[int] = [1, 5, 10, 0]
## Cuanto tardan las monedas en llegar al diamante.
const VUELO: float = 0.7

var boton_cambiar: Button
var _cantidad: int = 1
var _escena: Control
var _etiqueta_cantidad: Label
var _menos: Button
var _mas: Button
var _resumen: Label
var _despues: Label
var _consejo: Label
## Lo que se esta animando: monedas en vuelo [desde, hasta, inicio, retraso] y el
## destello del diamante.
var _vuelos: Array = []
var _destello: float = 0.0
var _ganado: int = 0
var _tiempo: float = 0.0


func _init() -> void:
	name = "VistaCambio"
	size_flags_vertical = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	var mostrador := PanelContainer.new()
	var caja := StyleBoxFlat.new()
	caja.bg_color = COLOR_MOSTRADOR
	caja.border_color = Color(COLOR_DORADO, 0.55)
	caja.set_border_width_all(2)
	caja.set_corner_radius_all(14)
	caja.content_margin_left = 30.0
	caja.content_margin_right = 30.0
	caja.content_margin_top = 18.0
	caja.content_margin_bottom = 18.0
	caja.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	caja.shadow_size = 12
	mostrador.add_theme_stylebox_override("panel", caja)
	add_child(mostrador)
	var columna := VBoxContainer.new()
	columna.custom_minimum_size = Vector2(600.0, 0.0)
	columna.add_theme_constant_override("separation", 10)
	mostrador.add_child(columna)

	var titulo := _etiqueta("Cambiar monedas por diamantes", 26, COLOR_DORADO)
	titulo.add_theme_color_override("font_outline_color", Color(0.25, 0.1, 0.0))
	titulo.add_theme_constant_override("outline_size", 5)
	columna.add_child(titulo)
	_consejo = _etiqueta("", 15, COLOR_APAGADO)
	columna.add_child(_consejo)

	_escena = Control.new()
	_escena.custom_minimum_size = Vector2(600.0, 150.0)
	_escena.draw.connect(_pintar_escena)
	columna.add_child(_escena)

	columna.add_child(_fila_cantidad())
	columna.add_child(_fila_atajos())

	_resumen = _etiqueta("", 19, COLOR_TEXTO)
	columna.add_child(_resumen)
	_despues = _etiqueta("", 15, COLOR_APAGADO)
	columna.add_child(_despues)

	var centro := CenterContainer.new()
	columna.add_child(centro)
	boton_cambiar = Button.new()
	boton_cambiar.name = "Cambiar"
	boton_cambiar.custom_minimum_size = Vector2(300.0, 56.0)
	boton_cambiar.add_theme_font_size_override("font_size", 22)
	_estilo_dorado(boton_cambiar)
	boton_cambiar.pressed.connect(_cambiar)
	centro.add_child(boton_cambiar)
	actualizar()


## Al abrir la pestana: empieza en un cambio y sin animaciones a medias.
func abrir() -> void:
	_cantidad = 1
	_vuelos.clear()
	_destello = 0.0
	actualizar()
	boton_cambiar.grab_focus()


func actualizar() -> void:
	if _resumen == null:
		return
	var c := Coleccion.cambio
	var paga := c.monedas * _cantidad
	var recibe := c.diamantes * _cantidad
	_etiqueta_cantidad.text = "×%d" % _cantidad
	_menos.disabled = _cantidad <= 1
	_mas.disabled = _cantidad >= MAXIMO
	_resumen.text = "Pagas %d monedas y recibes %d diamantes" % [paga, recibe]
	if Coleccion.puede_cambiar(c, _cantidad):
		_despues.text = "Te quedarán %d monedas y tendrás %d diamantes." % [Coleccion.monedas - paga, Coleccion.diamantes + recibe]
		_despues.add_theme_color_override("font_color", COLOR_APAGADO)
	else:
		_despues.text = "Te faltan %d monedas: las dan los enemigos." % (paga - Coleccion.monedas)
		_despues.add_theme_color_override("font_color", COLOR_FALTA)
	boton_cambiar.text = "Cambiar ×%d" % _cantidad
	boton_cambiar.disabled = not Coleccion.puede_cambiar(c, _cantidad)
	var armas := Coleccion.gacha_armas
	_consejo.text = "%d diamantes son una tirada de armas; %d, diez." % [armas.coste, armas.coste_de(10)]
	_escena.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_tiempo += delta
	_destello = maxf(_destello - delta * 1.6, 0.0)
	var quedan: Array = []
	for vuelo: Array in _vuelos:
		if _tiempo - vuelo[2] < VUELO + vuelo[3]:
			quedan.append(vuelo)
	_vuelos = quedan
	_escena.queue_redraw()


# --- La escena: monedas → diamante ------------------------------------------

func _sitio_monedas() -> Vector2:
	return Vector2(_escena.size.x * 0.2, _escena.size.y * 0.52)


func _sitio_diamante() -> Vector2:
	return Vector2(_escena.size.x * 0.8, _escena.size.y * 0.48)


func _pintar_escena() -> void:
	var c := Coleccion.cambio
	var fuente := get_theme_default_font()
	var monedas := _sitio_monedas()
	var diamante := _sitio_diamante()
	# El monton de monedas: mas monedas cuantos mas cambios, hasta seis.
	var pilas := clampi(_cantidad, 1, 6)
	for p in pilas:
		var x := monedas.x + (p - (pilas - 1) * 0.5) * 25.0
		for k in 4:
			Monedero.pintar_moneda(_escena, Vector2(x, monedas.y + 22.0 - k * 8.0 - (p % 2) * 6.0), 17.0)
	_texto(fuente, monedas + Vector2(0.0, 56.0), str(c.monedas * _cantidad), 22, Monedero.COLOR_MONEDA)
	# La flecha: tres puntas que se encienden una detras de otra.
	for i in 3:
		var x := _escena.size.x * 0.5 + (i - 1) * 34.0
		var fase := fposmod(_tiempo * 1.6 - i * 0.33, 1.0)
		var alfa := 0.25 + 0.75 * (1.0 - fase)
		var y := _escena.size.y * 0.5
		var punta := PackedVector2Array([Vector2(x - 10.0, y - 16.0), Vector2(x + 10.0, y), Vector2(x - 10.0, y + 16.0)])
		_escena.draw_polyline(punta, Color(COLOR_DORADO, alfa), 6.0, true)
	# El diamante, con un halo que late y un destello al recibir.
	var latido := 0.5 + 0.5 * sin(_tiempo * 2.4)
	for anillo in 5:
		var radio := 30.0 + anillo * 9.0 + latido * 4.0 + _destello * 30.0
		_escena.draw_circle(diamante, radio, Color(Monedero.COLOR_DIAMANTE, (0.07 + _destello * 0.12) * (1.0 - anillo / 5.0)))
	var escala := 1.0 + _destello * 0.25
	Monedero.pintar_diamante(_escena, diamante, 30.0 * escala)
	_texto(fuente, diamante + Vector2(0.0, 60.0), str(c.diamantes * _cantidad), 22, Monedero.COLOR_DIAMANTE)
	# Las monedas que vuelan, en arco.
	for vuelo: Array in _vuelos:
		var t := clampf((_tiempo - vuelo[2] - vuelo[3]) / VUELO, 0.0, 1.0)
		if t <= 0.0 or t >= 1.0:
			continue
		var suave := t * t * (3.0 - 2.0 * t)
		var punto: Vector2 = (vuelo[0] as Vector2).lerp(vuelo[1], suave) + Vector2(0.0, -sin(t * PI) * 60.0)
		Monedero.pintar_moneda(_escena, punto, 10.0 * (1.0 - t * 0.4))
	# Lo ganado, subiendo.
	if _destello > 0.0 and _ganado > 0:
		var sube := (1.0 - _destello) * 30.0
		_texto(fuente, diamante + Vector2(0.0, -62.0 - sube), "+%d" % _ganado, 26, Color(Monedero.COLOR_DIAMANTE, minf(_destello * 2.0, 1.0)))


func _texto(fuente: Font, centro: Vector2, texto: String, tamano: int, color: Color) -> void:
	var ancho := fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamano).x
	_escena.draw_string_outline(fuente, centro - Vector2(ancho * 0.5, 0.0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, 5, Color(0.0, 0.0, 0.0, color.a * 0.8))
	_escena.draw_string(fuente, centro - Vector2(ancho * 0.5, 0.0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamano, color)


# --- Cantidad y cambiar ------------------------------------------------------

func _fila_cantidad() -> Control:
	var centro := CenterContainer.new()
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 14)
	centro.add_child(fila)
	_menos = _boton_redondo("−")
	_menos.pressed.connect(_poner_cantidad.bind(-1, true))
	fila.add_child(_menos)
	_etiqueta_cantidad = _etiqueta("×1", 26, COLOR_TEXTO)
	_etiqueta_cantidad.custom_minimum_size.x = 90.0
	_etiqueta_cantidad.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fila.add_child(_etiqueta_cantidad)
	_mas = _boton_redondo("+")
	_mas.pressed.connect(_poner_cantidad.bind(1, true))
	fila.add_child(_mas)
	return centro


func _fila_atajos() -> Control:
	var centro := CenterContainer.new()
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	centro.add_child(fila)
	for atajo in ATAJOS:
		var boton := Button.new()
		boton.text = "Máx" if atajo == 0 else "×%d" % atajo
		boton.custom_minimum_size = Vector2(72.0, 34.0)
		boton.add_theme_font_size_override("font_size", 16)
		boton.pressed.connect(_poner_cantidad.bind(atajo, false))
		fila.add_child(boton)
	return centro


## Con 'sumar', cuanto mas o menos; si no, la cantidad tal cual (0: lo que llegue,
## o uno si no llega ni para uno).
func _poner_cantidad(valor: int, sumar: bool) -> void:
	if sumar:
		_cantidad += valor
	elif valor == 0:
		_cantidad = Coleccion.monedas / maxi(Coleccion.cambio.monedas, 1)
	else:
		_cantidad = valor
	_cantidad = clampi(_cantidad, 1, MAXIMO)
	actualizar()


func _cambiar() -> void:
	var c := Coleccion.cambio
	var veces := _cantidad
	if not Coleccion.cambiar(c, veces):
		return
	Sonido.tocar(&"gacha_carta")
	# Unas monedas por cambio (hasta 14), saliendo una detras de otra.
	for i in mini(4 + veces * 2, 14):
		var desde := _sitio_monedas() + Vector2(randf_range(-30.0, 30.0), randf_range(-14.0, 10.0))
		_vuelos.append([desde, _sitio_diamante(), _tiempo, i * 0.04])
	_ganado = c.diamantes * veces
	get_tree().create_timer(VUELO, false).timeout.connect(_al_llegar, CONNECT_ONE_SHOT)
	# Despues de cambiar, que no se quede pidiendo mas de lo que hay.
	if not Coleccion.puede_cambiar(c, _cantidad):
		_cantidad = maxi(Coleccion.monedas / maxi(c.monedas, 1), 1)
	actualizar()


func _al_llegar() -> void:
	if not is_inside_tree():
		return
	_destello = 1.0
	Sonido.tocar(&"gacha_revelar")


func _boton_redondo(texto: String) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(48.0, 48.0)
	boton.add_theme_font_size_override("font_size", 26)
	return boton


## Dorado y con la letra oscura, como Reclamar en las misiones.
func _estilo_dorado(boton: Button) -> void:
	var estados := {"normal": COLOR_DORADO, "hover": COLOR_DORADO.lightened(0.2),
		"pressed": COLOR_DORADO.darkened(0.2), "focus": COLOR_DORADO.lightened(0.2),
		"disabled": Color(0.3, 0.26, 0.24)}
	for estado: String in estados:
		var caja := StyleBoxFlat.new()
		caja.bg_color = estados[estado]
		caja.set_corner_radius_all(8)
		if estado == "focus":
			# Solo el borde: el foco se pinta encima de los otros estados, y opaco
			# tapaba el apagado.
			caja.draw_center = false
			caja.border_color = Color.WHITE
			caja.set_border_width_all(2)
		boton.add_theme_stylebox_override(estado, caja)
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		boton.add_theme_color_override(color, PanelMisiones.COLOR_LETRA_RECLAMAR)
	boton.add_theme_color_override("font_disabled_color", Color(0.6, 0.56, 0.52))


func _etiqueta(texto: String, tamano: int, color: Color) -> Label:
	var etiqueta := Label.new()
	etiqueta.text = texto
	etiqueta.add_theme_font_size_override("font_size", tamano)
	etiqueta.add_theme_color_override("font_color", color)
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return etiqueta
